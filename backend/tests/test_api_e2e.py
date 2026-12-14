"""End-to-end FastAPI integration tests covering every /api/v1 endpoint round-trip."""

from __future__ import annotations

import json
from pathlib import Path

import pytest
from fastapi.testclient import TestClient
from sqlmodel import Session

from app.db import create_db_engine, get_session, init_db
from app.main import create_app
from scripts.seed_db import seed_all


@pytest.fixture()
def client(tmp_path):
    db_path = tmp_path / "api_e2e.db"
    eng = create_db_engine(f"sqlite:///{db_path}")
    init_db(eng)
    with Session(eng) as session:
        seed_all(session)

    def _override_session():
        with Session(eng) as s:
            yield s

    app = create_app()
    app.dependency_overrides[get_session] = _override_session
    with TestClient(app) as c:
        yield c


def test_bootstrap_and_config_roundtrip(client: TestClient):
    res = client.get("/api/v1/bootstrap?target_date=2026-12-12")
    assert res.status_code == 200
    body = res.json()
    assert body["config"]["kcal_target"] == "2100"
    assert body["workout_plan"]["training_days_count"] == 5
    assert len(body["workout_plan"]["weekly_volume"]) == 10
    assert body["food_sync_version_hash"]

    cfg_res = client.put("/api/v1/config", json={"settings": {"kcal_target": "2250"}})
    assert cfg_res.status_code == 200
    assert cfg_res.json()["config"]["kcal_target"] == "2250"


def test_foods_search_sync_create_and_audit(client: TestClient):
    # Prefix-fuzzy search + category fallback
    s_res = client.get("/api/v1/foods/search?q=Briyan&category=Whey+%26+Supplements&limit=10")
    assert s_res.status_code == 200
    s_body = s_res.json()
    assert s_body["fallback_all_categories"] is True
    assert any("biryani" in item["food"]["food_name"].lower() for item in s_body["results"])

    # Sync catalog
    sync_res = client.get("/api/v1/foods/sync")
    assert sync_res.status_code == 200
    sync_body = sync_res.json()
    assert len(sync_body["foods"]) == 1301
    assert len(sync_body["food_units"]) == 174
    assert len(sync_body["split_templates"]) == 56

    # Reject bad custom food (Atwater / physical bounds)
    bad = client.post("/api/v1/foods", json={
        "food_name": "Invalid Shake",
        "carbs_g": 60,
        "fat_g": 30,
        "protein_g": 30,
        "calories_kcal": 600,
        "category_tag": "Custom",
    })
    assert bad.status_code == 422

    # Valid custom food
    good = client.post("/api/v1/foods", json={
        "food_name": "Homemade Oats Bowl",
        "carbs_g": 27,
        "fat_g": 3.5,
        "protein_g": 6.5,
        "calories_kcal": 166,
        "category_tag": "Staples & Grains",
        "prep_tag": "COOKED",
    })
    assert good.status_code == 201
    assert good.json()["food"]["food_name"] == "Homemade Oats Bowl"

    audit = client.get("/api/v1/foods/audit")
    assert audit.status_code == 200
    assert audit.json()["status"] == "ALL_PASSED"


def test_nutrition_logs_server_recomputation_and_delete(client: TestClient):
    # Log Tandoori Chicken (IND_CHK_001) using unit_key="quarter" (240g) and qty=0.5 (120g)
    post = client.post("/api/v1/nutrition/logs", json={
        "log_date": "2026-12-12",
        "slot": "Lunch",
        "food_id": "IND_CHK_001",
        "quantity": 0.5,
        "unit_key": "quarter",
    })
    assert post.status_code == 201
    entry = post.json()["entry"]
    assert entry["grams_resolved"] == 120.0
    assert entry["calories_kcal"] > 0
    log_id = entry["id"]

    # Unmapped volume unit fails cleanly
    bad_unit = client.post("/api/v1/nutrition/logs", json={
        "log_date": "2026-12-12",
        "slot": "Lunch",
        "food_id": "IND_CHK_001",
        "quantity": 1,
        "unit_key": "bucket",
    })
    assert bad_unit.status_code == 422

    # Get daily logs
    get_res = client.get("/api/v1/nutrition/logs?log_date=2026-12-12")
    assert get_res.status_code == 200
    assert len(get_res.json()["items"]) == 1

    # Delete log and verify totals reset
    del_res = client.delete(f"/api/v1/nutrition/logs/{log_id}")
    assert del_res.status_code == 200
    assert del_res.json()["daily_summary"]["totals"]["calories_kcal"] == 0.0


def test_workout_plan_split_switch_and_strength_logs(client: TestClient):
    plan_res = client.get("/api/v1/workout-plan")
    assert plan_res.status_code == 200
    plan = plan_res.json()
    assert len(plan["days"]) == 7

    # Apply UPPER_LOWER with 4 training days
    split_res = client.post("/api/v1/workout-plan/apply-split", json={
        "template_id": "UPPER_LOWER",
        "target_training_days": 4,
    })
    assert split_res.status_code == 200
    assert split_res.json()["training_days_count"] == 4

    # PUT workout-plan preserving string rep ranges
    days_payload = [
        {
            "day_id": d["day_id"],
            "day_order": d["day_order"],
            "day_label": d["day_label"],
            "day_type": d["day_type"],
            "template_id": d["template_id"],
            "muscle_groups_csv": d["muscle_groups_csv"],
        }
        for d in split_res.json()["days"]
    ]
    ex_payload = [
        {
            "exercise_id": "EX_CUSTOM_1",
            "day_id": "DAY_1",
            "exercise_order": 1,
            "exercise_name": "Flat DB Bench Press",
            "primary_muscle": "Chest",
            "secondary_muscle": "Triceps",
            "target_sets": 4,
            "target_reps": "6-8",
            "target_load_lbs": 130,
            "intensity_type": "RPE",
            "intensity_target": 8.5,
            "load_unit": "LBS",
        }
    ]
    put_res = client.put("/api/v1/workout-plan", json={"days": days_payload, "exercises": ex_payload})
    assert put_res.status_code == 200
    assert put_res.json()["exercises"][0]["target_reps"] == "6-8"

    # Log 2 workout sessions to test PR progression & coach command
    w1 = client.post("/api/v1/workouts/logs", json={
        "day_label": "Day 1",
        "log_date": "2026-12-12",
        "split_name": "Upper A",
        "exercise_name": "Flat DB Bench Press",
        "target_sets": 2,
        "target_reps": "6-8",
        "sets": [
            {"set_number": 1, "weight": 100, "reps": 8, "unit": "LBS"},
            {"set_number": 2, "weight": 100, "reps": 8, "unit": "LBS"},
        ],
    })
    assert w1.status_code == 201
    assert w1.json()["log"]["total_tonnage_kg"] == 725.75
    assert w1.json()["log"]["coach_command"] == "UP WEIGHT 🚀"

    w2 = client.post("/api/v1/workouts/logs", json={
        "day_label": "Day 5",
        "log_date": "2026-12-16",
        "split_name": "Upper A",
        "exercise_name": "Flat DB Bench Press",
        "target_sets": 2,
        "target_reps": "6-8",
        "sets": [
            {"set_number": 1, "weight": 110, "reps": 8, "unit": "LBS"},
        ],
    })
    assert w2.status_code == 201
    assert w2.json()["log"]["coach_command"] == "UP WEIGHT 🚀"

    logs_res = client.get("/api/v1/workouts/logs")
    assert logs_res.status_code == 200
    assert len(logs_res.json()["logs"]) == 2

    prs_res = client.get("/api/v1/strength/prs")
    assert prs_res.status_code == 200
    assert prs_res.json()["total_sessions"] == 2
    assert prs_res.json()["leaderboard"][0]["exercise_name"] == "Flat DB Bench Press"


def test_daily_logs_analytics_body_and_budget_roundtrips(client: TestClient):
    # Morning check-ins across 8 days
    d1 = client.post("/api/v1/daily-logs", json={
        "log_date": "2026-12-12",
        "weight_kg": 80.0,
        "steps": 9000,
        "workout_status": "Completed",
        "sleep_hrs": 7.5,
        "water_l": 3.5,
        "soreness": 3,
        "digestion": "Good",
        "resting_hr": 58,
    })
    assert d1.status_code == 200
    assert d1.json()["readiness"]["status"] == "OPTIMAL"

    d2 = client.post("/api/v1/daily-logs", json={
        "log_date": "2026-12-19",
        "weight_kg": 79.3,
        "sleep_hrs": 4.5,
        "soreness": 9,
        "resting_hr": 78,
    })
    assert d2.status_code == 200
    assert d2.json()["readiness"]["deload_recommended"] is True

    dl_list = client.get("/api/v1/daily-logs?logged_only=true")
    assert dl_list.status_code == 200
    assert len(dl_list.json()["items"]) == 2

    ov = client.get("/api/v1/analytics/overview?ref_date=2026-12-19")
    assert ov.status_code == 200
    assert ov.json()["weight_progress"]["net_progress"] == -0.7
    assert ov.json()["weight_progress"]["weekly_trend_ols"] == -0.7

    trends = client.get("/api/v1/analytics/weekly-trends")
    assert trends.status_code == 200
    assert len(trends.json()["weekly_rollups"]) >= 2

    # Body measurements
    bm = client.post("/api/v1/body-measurements", json={
        "measured_date": "2026-12-12",
        "navel_in": 32.0,
        "chest_in": 42.0,
        "right_bicep_in": 15.0,
        "right_thigh_in": 24.0,
    })
    assert bm.status_code == 201
    m = bm.json()["measurement"]
    assert m["v_taper_ratio"] == 1.31
    assert m["body_fat_pct"] == 11.3

    bm_list = client.get("/api/v1/body-measurements")
    assert bm_list.status_code == 200
    bm_del = client.delete(f"/api/v1/body-measurements/{m['id']}")
    assert bm_del.status_code == 200

    # Budget entries (Whey excluded from non-supplement cap)
    b1 = client.post("/api/v1/budget/entries", json={
        "entry_date": "2026-12-12",
        "category": "Chicken (₹)",
        "amount_inr": 2000.0,
    })
    assert b1.status_code == 201
    b2 = client.post("/api/v1/budget/entries", json={
        "entry_date": "2026-12-13",
        "category": "Whey (₹)",
        "amount_inr": 1500.0,
    })
    assert b2.status_code == 201
    summary = b2.json()["summary"]
    assert summary["total_spent_inr"] == 3500.0
    assert summary["non_supplement_spent_inr"] == 2000.0
    assert summary["remaining_inr"] == 4000.0
    assert summary["status"] == "ON TRACK"

    b_get = client.get("/api/v1/budget/entries?month_key=2026-12")
    assert b_get.status_code == 200
    assert len(b_get.json()["entries"]) == 2
    b_del = client.delete(f"/api/v1/budget/entries/{b1.json()['entry']['id']}")
    assert b_del.status_code == 200
    assert b_del.json()["summary"]["non_supplement_spent_inr"] == 0.0

    # New endpoints: checklist, diet-matrix, skip-day, benchmarks, weekly-ledger, bmr_tdee
    boot = client.get("/api/v1/bootstrap?target_date=2026-12-12").json()
    assert boot["bmr_tdee"]["bmr_kcal"] > 1500
    assert len(boot["diet_matrix"]) >= 8

    chk = client.get("/api/v1/nutrition/checklist")
    assert chk.status_code == 200
    assert len(chk.json()["items"]) == 365
    chk_upd = client.put("/api/v1/nutrition/checklist/1", json={"breakfast": True})
    assert chk_upd.status_code == 200 and chk_upd.json()["item"]["breakfast"] is True

    dm_add = client.post("/api/v1/nutrition/diet-matrix", json={
        "meal_slot": "Snack",
        "food_name": "Whey Isolate",
        "quantity_label": "1 scoop",
        "prep_type": "Raw",
        "protein_g": 24,
        "calories_kcal": 110,
        "swap_idea": "Egg Whites",
    })
    assert dm_add.status_code == 201
    dm_id = dm_add.json()["item"]["id"]
    assert client.delete(f"/api/v1/nutrition/diet-matrix/{dm_id}").status_code == 200

    skip = client.post("/api/v1/workouts/skip-day?log_date=2026-12-12")
    assert skip.status_code == 200 and skip.json()["workout_status"] == "Rest"

    bm_res = client.get("/api/v1/strength/benchmarks")
    assert bm_res.status_code == 200 and len(bm_res.json()["milestones"]) == 13

    wl_res = client.get("/api/v1/budget/weekly-ledger")
    assert wl_res.status_code == 200 and len(wl_res.json()["weeks"]) == 52
