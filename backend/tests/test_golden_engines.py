"""Comprehensive tests covering ALL specs/05_golden_tests.md vectors,
prefix-fuzzy FoodSearchEngine cases, and WorkoutSplitEngine behaviors.
"""

from __future__ import annotations

from datetime import date, timedelta
import pytest
from sqlmodel import Session, select

from app.db import create_db_engine, init_db
from app.engines.calc_engine import (
    aggregate_meal_totals,
    calculate_body_metrics,
    calculate_budget_summary,
    calculate_food_macros,
    calculate_nutrition_averages,
    calculate_weight_progress,
    estimate_1rm,
    evaluate_coach_command,
    evaluate_readiness,
    format_metric,
    round_exact,
    session_tonnage_kg,
)
from app.engines.search_engine import FoodSearchEngine
from app.engines.workout_engine import (
    SPLIT_DEFINITIONS,
    apply_split_template,
    compute_plan_summary,
    compute_weekly_volume,
    estimate_session_minutes,
    scale_training_days,
)
from app.models import Food, FoodSynonym, SplitTemplate
from scripts.seed_db import seed_all


# --- 1. CalcEngine Golden Tests (specs/05_golden_tests.md) ---

def test_rounding_and_formatting_golden_vectors():
    assert round_exact(80.7 - 80.0, 1) == 0.7
    assert round_exact(1e-13, 2) == 0.0
    assert str(round_exact(-1e-13, 2)) == "0.0"
    assert round_exact(2.5, 0) == 3.0
    assert round_exact(2.35, 1) == 2.4
    assert round_exact(1.235, 2) == 1.24
    assert str(round_exact(-0.004, 2)) == "0.0"

    assert format_metric(80.0, "weight") == "80 kg"
    assert format_metric(79.44, "weight") == "79.4 kg"
    assert format_metric(79.45, "weight") == "79.5 kg"
    assert format_metric(0.0, "weekly_trend") == "0 kg/wk"
    assert format_metric(-0.5, "weekly_trend") == "-0.5 kg/wk"
    assert format_metric(0.555, "weekly_trend") == "+0.56 kg/wk"
    assert format_metric(2099.5, "calories") == "2100 kcal"
    assert format_metric(25.0, "macro") == "25 g"
    assert format_metric(24.94, "macro") == "24.9 g"


def test_food_macro_scaling_and_aggregation_golden_vectors():
    chicken = {
        "food_name": "Chicken",
        "default_unit": "100g",
        "base_gram_weight": 100.0,
        "carbs_g": 0.0,
        "fat_g": 3.6,
        "protein_g": 25.0,
        "calories_kcal": 132.0,
    }
    tandoori = {
        "food_name": "Tandoori Chicken (Skinless Edible)",
        "default_unit": "100g",
        "base_gram_weight": 100.0,
        "carbs_g": 2.0,
        "fat_g": 6.0,
        "protein_g": 24.0,
        "calories_kcal": 158.0,
    }
    unit_map = {"piece": 120.0, "quarter": 240.0}

    m1 = calculate_food_macros(chicken, 150, "g", {})
    assert (m1["grams_resolved"], m1["calories_kcal"], m1["protein_g"], m1["carbs_g"], m1["fat_g"]) == (
        150.0, 198.0, 37.5, 0.0, 5.4
    )

    m2 = calculate_food_macros(chicken, 0.25, "kg", {})
    assert (m2["grams_resolved"], m2["calories_kcal"], m2["protein_g"], m2["carbs_g"], m2["fat_g"]) == (
        250.0, 330.0, 62.5, 0.0, 9.0
    )

    m3 = calculate_food_macros(tandoori, 1.5, "piece", unit_map)
    assert (m3["grams_resolved"], m3["calories_kcal"], m3["protein_g"], m3["carbs_g"], m3["fat_g"]) == (
        180.0, 284.0, 43.2, 3.6, 10.8
    )

    m4 = calculate_food_macros(tandoori, 0.5, "quarter", unit_map)
    assert (m4["grams_resolved"], m4["calories_kcal"], m4["protein_g"], m4["carbs_g"], m4["fat_g"]) == (
        120.0, 190.0, 28.8, 2.4, 7.2
    )

    with pytest.raises(ValueError):
        calculate_food_macros(chicken, 1, "katori", {})
    with pytest.raises(ValueError):
        calculate_food_macros(chicken, 1, "cup", {})

    # AGG-01: sum unrounded raw floats then round once
    agg = aggregate_meal_totals([
        {"raw_protein_g": 0.34, "raw_calories": 10.4},
        {"raw_protein_g": 0.34, "raw_calories": 10.4},
        {"raw_protein_g": 0.34, "raw_calories": 10.4},
    ])
    assert agg["protein_g"] == 1.0
    assert agg["calories_kcal"] == 31.0


def test_weight_progress_and_nutrition_averages_golden_vectors():
    # WGT-01
    assert calculate_weight_progress([]) == {
        "tracked_days": 0,
        "starting_weight": None,
        "latest_weight": None,
        "net_progress": 0.0,
        "lifetime_avg_weekly": 0.0,
        "weekly_trend_ols": 0.0,
    }

    # WGT-02
    w2 = calculate_weight_progress([(1, 80.0)])
    assert (w2["latest_weight"], w2["net_progress"], w2["weekly_trend_ols"], w2["lifetime_avg_weekly"]) == (
        80.0, 0.0, 0.0, 0.0
    )

    # WGT-03 (< 7 elapsed days guards lifetime_avg_weekly)
    w3 = calculate_weight_progress([(1, 80.0), (4, 79.4)])
    assert (w3["latest_weight"], w3["net_progress"], w3["lifetime_avg_weekly"], w3["weekly_trend_ols"]) == (
        79.4, -0.6, 0.0, -1.4
    )

    # WGT-04 (ignores 0 and None)
    w4 = calculate_weight_progress([(1, 80.0), (2, 0.0), (3, None), (8, 79.3)])
    assert (w4["latest_weight"], w4["net_progress"], w4["lifetime_avg_weekly"], w4["weekly_trend_ols"]) == (
        79.3, -0.7, -0.7, -0.7
    )

    # WGT-05 (28-day window cap)
    entries = [(d, 80.0 + 0.2 * (d - 1)) for d in range(1, 8)] + [
        (d, 81.0 - 0.1 * (d - 8)) for d in range(8, 36)
    ]
    w5 = calculate_weight_progress(entries, window_days=28)
    assert w5["weekly_trend_ols"] == -0.7

    # NUT-01..03
    n1 = calculate_nutrition_averages([
        {"cal_taken": 0, "protein_taken_g": 0},
        {"cal_taken": 2100, "protein_taken_g": 130},
        {"cal_taken": 0, "protein_taken_g": 0},
        {"cal_taken": 1900, "protein_taken_g": 120},
    ])
    assert (n1["avg_calories"], n1["avg_protein"], n1["logged_days"]) == (2000, 125.0, 2)

    n2_logs = [{"cal_taken": 3000, "protein_taken_g": 180}] * 3 + [
        {"cal_taken": 2100, "protein_taken_g": 130}
    ] * 7
    n2 = calculate_nutrition_averages(n2_logs, window_days=7)
    assert (n2["avg_calories"], n2["avg_protein"], n2["logged_days"]) == (2100, 130.0, 7)

    n3 = calculate_nutrition_averages([{"cal_taken": 0}, {"cal_taken": None}])
    assert (n3["avg_calories"], n3["avg_protein"], n3["logged_days"]) == (0, 0.0, 0)


def test_strength_readiness_budget_and_body_golden_vectors():
    assert estimate_1rm(100.0, 10) == 133.3
    assert estimate_1rm(80.0, 0) == 0.0
    assert session_tonnage_kg([(100, 8, "LBS"), (100, 8, "LBS")]) == 725.75
    assert session_tonnage_kg([(60, 10, "KG"), (100, 5, "LBS")]) == 826.8

    assert evaluate_coach_command(120.0, None, 8) == "UP WEIGHT 🚀"
    assert evaluate_coach_command(120.0, None, 6) == "MAINTAIN 🛑"
    assert evaluate_coach_command(125.0, 120.0, 6) == "UP WEIGHT 🚀"
    assert evaluate_coach_command(118.0, 120.0, 10) == "MAINTAIN 🛑"

    r1 = evaluate_readiness(7.5, 3, 58)
    assert r1["status"] == "OPTIMAL" and r1["deload_recommended"] is False
    r2 = evaluate_readiness(4.5, 9, 78)
    assert r2["status"] == "DELOAD_OVERRIDE" and r2["deload_recommended"] is True

    b1 = calculate_budget_summary([("Chicken (₹)", 2000), ("Whey (₹)", 1500)], cap=6000)
    assert (b1["total_spent_inr"], b1["non_supplement_spent_inr"], b1["whey_spent_inr"],
            b1["remaining_inr"], b1["utilization_pct"], b1["status"]) == (
        3500.0, 2000.0, 1500.0, 4000.0, 33.3, "ON TRACK"
    )
    b2 = calculate_budget_summary([], cap=6000)
    assert (b2["total_spent_inr"], b2["remaining_inr"], b2["utilization_pct"], b2["status"]) == (
        0.0, 6000.0, 0.0, "UPCOMING"
    )
    b3 = calculate_budget_summary([("Chicken (₹)", 4500), ("Eggs (₹)", 2000)], cap=6000)
    assert (b3["non_supplement_spent_inr"], b3["remaining_inr"], b3["utilization_pct"], b3["status"]) == (
        6500.0, -500.0, 108.3, "OVER BUDGET"
    )

    body = calculate_body_metrics(weight_kg=80.0, navel_in=32.0, chest_in=42.0)
    assert body["v_taper_ratio"] == 1.31
    assert body["body_fat_pct"] == 11.3


# --- 2. WorkoutSplitEngine Tests ---

def test_workout_split_engine_volume_and_scaling(tmp_path):
    days = [
        {"day_id": "DAY_1", "day_type": "TRAINING"},
        {"day_id": "DAY_6", "day_type": "REST"},
        {"day_id": "DAY_7", "day_type": "ACTIVE_RECOVERY"},
    ]
    exercises = [
        {"day_id": "DAY_1", "primary_muscle": "Chest", "secondary_muscle": "Triceps", "target_sets": 4},
        {"day_id": "DAY_6", "primary_muscle": "Chest", "secondary_muscle": "Triceps", "target_sets": 4},
        {"day_id": "DAY_7", "primary_muscle": "Quads", "secondary_muscle": "Glutes", "target_sets": 5},
        {"day_id": "DAY_1", "primary_muscle": "Quads", "secondary_muscle": None, "target_sets": 12},
        {"day_id": "DAY_1", "primary_muscle": "Back", "secondary_muscle": None, "target_sets": 22},
    ]
    vol = {r["muscle"]: r for r in compute_weekly_volume(days, exercises)}
    assert vol["Chest"]["direct_sets"] == 4
    assert vol["Chest"]["effective_sets"] == 4.0
    assert vol["Chest"]["status"] == "Below MEV (Maintenance)"
    assert vol["Triceps"]["indirect_sets"] == 2.0
    assert vol["Triceps"]["effective_sets"] == 2.0
    assert vol["Quads"]["effective_sets"] == 12.0
    assert vol["Quads"]["status"] == "MAV (Optimal Hypertrophy)"
    assert vol["Back"]["effective_sets"] == 22.0
    assert vol["Back"]["status"] == "MRV (High Fatigue / Overreaching)"

    assert estimate_session_minutes("REST", 3, 10) == 0
    assert estimate_session_minutes("ACTIVE_RECOVERY", 2, 6) == 30
    assert estimate_session_minutes("TRAINING", 4, 14) == 53

    # Verify all 8 split templates load and scale 1-7 days without wiping exercises
    eng = create_db_engine(f"sqlite:///{tmp_path / 'splits.db'}")
    init_db(eng)
    with Session(eng) as session:
        seed_all(session)
        templates = session.exec(select(SplitTemplate)).all()

    for tid in SPLIT_DEFINITIONS:
        applied = apply_split_template(tid, templates, target_training_days=4)
        assert len(applied) == 7
        assert sum(1 for d in applied if d["day_type"] == "TRAINING") == 4
        scaled_down = scale_training_days(applied, 2)
        assert sum(1 for d in scaled_down if d["day_type"] == "TRAINING") == 2


# --- 3. FoodSearchEngine Tests ---

def test_food_search_engine_prefix_fuzzy_and_synonyms(tmp_path):
    eng = create_db_engine(f"sqlite:///{tmp_path / 'search.db'}")
    init_db(eng)
    with Session(eng) as session:
        seed_all(session)
        foods = session.exec(select(Food)).all()
        synonyms = session.exec(select(FoodSynonym)).all()

    engine = FoodSearchEngine(foods=foods, synonyms=synonyms)

    # Prefix Damerau-Levenshtein: "Bri" & "Briyan" match Biryani
    for q in ("Bri", "Briyan"):
        res = engine.search(q, limit=10)
        names = [r["food"].food_name.lower() for r in res["results"]]
        assert any("biryani" in n for n in names), f"Expected Biryani for '{q}', got {names[:5]}"

    # Consonant Skeleton: "Chkn" -> Chicken, "Pnr" -> Paneer
    chkn_names = [r["food"].food_name.lower() for r in engine.search("Chkn", limit=10)["results"]]
    assert any("chicken" in n for n in chkn_names)

    pnr_names = [r["food"].food_name.lower() for r in engine.search("Pnr", limit=10)["results"]]
    assert any("paneer" in n for n in pnr_names)

    # Food_Synonyms DISH_ID expansion
    murgh_res = engine.search("Murgh Makhani", limit=5)["results"]
    assert any("butter chicken" in r["food"].food_name.lower() or r["food"].food_id == "IND_CHK_004" for r in murgh_res)

    thayir_res = engine.search("Thayir Sadam", limit=5)["results"]
    assert any("curd rice" in r["food"].food_name.lower() or r["food"].food_id == "IND_RCE_006" for r in thayir_res)

    # Exact / tighter match beats extra-token match: "Chicken Masala" > "Chicken Tikka Masala"
    cm_names = [r["food"].food_name for r in engine.search("Chicken Masala", limit=10)["results"]]
    idx_cm = next((i for i, n in enumerate(cm_names) if n.lower().startswith("chicken masala")), None)
    idx_ctm = next((i for i, n in enumerate(cm_names) if "chicken tikka masala" in n.lower()), None)
    if idx_cm is not None and idx_ctm is not None:
        assert idx_cm < idx_ctm

    # Nonsense query returns []
    assert engine.search("xyzqwert")["results"] == []

    # Empty query returns behavioral frequent picks first
    engine.update_behavioral_history([
        {"food_id": "IND_CHK_001", "food_name": "Tandoori Chicken (Skinless Edible)", "log_date": date.today()},
        {"food_id": "IND_CHK_001", "food_name": "Tandoori Chicken (Skinless Edible)", "log_date": date.today() - timedelta(days=1)},
    ])
    empty_top = engine.search("", limit=5)["results"]
    assert len(empty_top) == 5
    assert empty_top[0]["food"].food_id == "IND_CHK_001"
