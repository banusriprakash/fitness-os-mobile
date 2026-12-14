"""Idempotent CLI seeder for Continuous Fitness OS.

Reads:
  - seed_data/02_seed_reference_data.json
  - seed_data/03_user_history_migration.json

Re-running produces identical row counts with 0 duplicates.
"""

from __future__ import annotations

import argparse
import json
import sys
from datetime import date, datetime, timezone
from pathlib import Path

BACKEND_DIR = Path(__file__).resolve().parents[1]
REPO_ROOT = BACKEND_DIR.parent
if str(BACKEND_DIR) not in sys.path:
    sys.path.insert(0, str(BACKEND_DIR))

from sqlmodel import Session, select

from app.db import create_db_engine, init_db
from app.models import (
    BodyMeasurement,
    BudgetEntry,
    DailyLog,
    DietMatrixItem,
    Food,
    FoodSynonym,
    FoodUnit,
    GlobalConfig,
    MealChecklistDay,
    NutritionLog,
    SplitTemplate,
    StrengthBenchmark,
    UserWorkoutDay,
    UserWorkoutExercise,
    WorkoutLog,
    WorkoutLogSet,
)
from app.models.reference import FoodBase
from app.models.validators import recover_rep_range

DEFAULT_SEED_DIR = REPO_ROOT / "seed_data"


def _parse_date(val: str | date | None) -> date | None:
    if val is None or isinstance(val, date):
        return val
    s = str(val).strip()
    if not s:
        return None
    for fmt in ("%Y-%m-%d", "%d-%b-%y", "%d-%b-%Y"):
        try:
            return datetime.strptime(s, fmt).date()
        except ValueError:
            continue
    return date.fromisoformat(s)


def _normalize_legacy_nutrition_row(raw: dict) -> dict | None:
    """Handle shifted legacy Nutrition History columns if present."""
    # Normal keys: Timestamp, Date, Slot, Food, Quantity, Protein (g), Calories
    food_name = (raw.get("food_name") or raw.get("Food") or "").strip()
    slot = (raw.get("slot") or raw.get("Slot") or "Breakfast").strip()
    qty = raw.get("quantity") if raw.get("quantity") is not None else raw.get("Quantity")
    log_date = raw.get("log_date") or raw.get("Date")
    # Handle shifted export where Timestamp is missing and Date shifted into Timestamp
    if not food_name and raw.get("Slot") and isinstance(raw.get("Quantity"), str):
        food_name = str(raw.get("Quantity")).strip()
        slot = str(raw.get("Date") or "Breakfast").strip()
        log_date = raw.get("Timestamp")
        qty = raw.get("Protein (g)")
    if not food_name or not log_date:
        return None
    return {
        "logged_at": raw.get("logged_at") or raw.get("Timestamp") or f"{log_date}T08:00:00",
        "log_date": _parse_date(str(log_date)[:10]),
        "slot": slot,
        "food_name": food_name,
        "quantity": float(qty or 1.0),
        "protein_g": float(raw.get("protein_g") or raw.get("Protein (g)") or 0.0),
        "calories_kcal": float(raw.get("calories_kcal") or raw.get("Calories") or 0.0),
    }


def seed_all(session: Session, seed_dir: Path = DEFAULT_SEED_DIR) -> dict[str, int]:
    ref_path = seed_dir / "02_seed_reference_data.json"
    hist_path = seed_dir / "03_user_history_migration.json"

    ref_data = json.loads(ref_path.read_text(encoding="utf-8"))
    hist_data = json.loads(hist_path.read_text(encoding="utf-8"))

    # 1. Foods (upsert by canonical food_name)
    existing_foods = {f.food_name.lower(): f for f in session.exec(select(Food)).all()}
    food_by_id: dict[str, Food] = {f.food_id: f for f in existing_foods.values()}
    for item in ref_data.get("foods", []):
        validated = FoodBase.model_validate(item)
        key = validated.food_name.lower()
        if key in existing_foods:
            obj = existing_foods[key]
            for field, value in validated.model_dump().items():
                setattr(obj, field, value)
        else:
            obj = Food(**validated.model_dump())
            session.add(obj)
            existing_foods[key] = obj
        food_by_id[obj.food_id] = obj
    session.flush()

    # 2. Food Units (upsert by (food_id, unit_key))
    existing_units = {
        (u.food_id, u.unit_key): u for u in session.exec(select(FoodUnit)).all()
    }
    for item in ref_data.get("food_units", []):
        key = (item["food_id"], item["unit_key"].strip().lower())
        if key in existing_units:
            u = existing_units[key]
            u.canonical_name = item["canonical_name"]
            u.unit_label = item["unit_label"]
            u.grams_per_unit = float(item["grams_per_unit"])
            u.prep_method = item["prep_method"]
        else:
            u = FoodUnit(
                food_id=item["food_id"],
                canonical_name=item["canonical_name"],
                unit_key=item["unit_key"].strip().lower(),
                unit_label=item["unit_label"],
                grams_per_unit=float(item["grams_per_unit"]),
                prep_method=item.get("prep_method") or "Standard",
            )
            session.add(u)
            existing_units[key] = u

    # 3. Food Synonyms (upsert by (synonym_term, target_canonical))
    existing_syns = {
        (s.synonym_term.lower(), s.target_canonical): s
        for s in session.exec(select(FoodSynonym)).all()
    }
    for item in ref_data.get("food_synonyms", []):
        key = (item["synonym_term"].strip().lower(), item["target_canonical"].strip())
        if key not in existing_syns:
            s = FoodSynonym(
                synonym_term=item["synonym_term"].strip(),
                target_canonical=item["target_canonical"].strip(),
                scope=item.get("scope", "DISH_ID"),
                region=item.get("region", "Pan-India"),
            )
            session.add(s)
            existing_syns[key] = s

    # 4. Split Templates (upsert by (template_id, day_order))
    existing_splits = {
        (st.template_id, st.day_order): st for st in session.exec(select(SplitTemplate)).all()
    }
    for item in ref_data.get("split_templates", []):
        validated_st = SplitTemplate.model_validate(item)
        key = (validated_st.template_id, validated_st.day_order)
        if key in existing_splits:
            st = existing_splits[key]
            st.split_name = validated_st.split_name
            st.default_days = validated_st.default_days
            st.day_label = validated_st.day_label
            st.day_type = validated_st.day_type
            st.muscle_groups_csv = validated_st.muscle_groups_csv
        else:
            session.add(validated_st)
            existing_splits[key] = validated_st

    # 5. Global Config (upsert by setting_key)
    existing_cfg = {c.setting_key: c for c in session.exec(select(GlobalConfig)).all()}
    for item in ref_data.get("global_config", []):
        key = item["setting_key"]
        if key in existing_cfg:
            c = existing_cfg[key]
            c.setting_value = str(item["setting_value"])
            c.description = item.get("description", "")
            c.unit = item.get("unit", "")
        else:
            c = GlobalConfig(
                setting_key=key,
                setting_value=str(item["setting_value"]),
                description=item.get("description", ""),
                unit=item.get("unit", ""),
            )
            session.add(c)
            existing_cfg[key] = c

    # 6. User Workout Days (upsert by day_id)
    existing_days = {d.day_id: d for d in session.exec(select(UserWorkoutDay)).all()}
    for item in hist_data.get("user_workout_days", []):
        validated_day = UserWorkoutDay.model_validate(item)
        if validated_day.day_id in existing_days:
            d = existing_days[validated_day.day_id]
            d.plan_status = validated_day.plan_status
            d.template_id = validated_day.template_id
            d.day_order = validated_day.day_order
            d.day_label = validated_day.day_label
            d.day_type = validated_day.day_type
            d.muscle_groups_csv = validated_day.muscle_groups_csv
        else:
            session.add(validated_day)
            existing_days[validated_day.day_id] = validated_day
    session.flush()

    # 7. User Workout Exercises (upsert by exercise_id, auto-recover rep ranges)
    existing_exs = {e.exercise_id: e for e in session.exec(select(UserWorkoutExercise)).all()}
    for item in hist_data.get("user_workout_exercises", []):
        cleaned = dict(item)
        cleaned["target_reps"] = recover_rep_range(str(cleaned.get("target_reps", "8-12")))
        validated_ex = UserWorkoutExercise.model_validate(cleaned)
        if validated_ex.exercise_id in existing_exs:
            ex = existing_exs[validated_ex.exercise_id]
            ex.day_id = validated_ex.day_id
            ex.exercise_order = validated_ex.exercise_order
            ex.exercise_name = validated_ex.exercise_name
            ex.primary_muscle = validated_ex.primary_muscle
            ex.secondary_muscle = validated_ex.secondary_muscle
            ex.target_sets = validated_ex.target_sets
            ex.target_reps = validated_ex.target_reps
            ex.target_load_lbs = validated_ex.target_load_lbs
            ex.intensity_type = validated_ex.intensity_type
            ex.intensity_target = validated_ex.intensity_target
            ex.load_unit = validated_ex.load_unit
        else:
            session.add(validated_ex)
            existing_exs[validated_ex.exercise_id] = validated_ex

    # 8. Daily Logs (upsert by log_date)
    existing_dl = {dl.log_date: dl for dl in session.exec(select(DailyLog)).all()}
    for item in hist_data.get("daily_logs", []):
        cleaned = dict(item)
        cleaned["log_date"] = _parse_date(cleaned["log_date"])
        validated_dl = DailyLog.model_validate(cleaned)
        if validated_dl.log_date in existing_dl:
            dl = existing_dl[validated_dl.log_date]
            dl.day_number = validated_dl.day_number
        else:
            session.add(validated_dl)
            existing_dl[validated_dl.log_date] = validated_dl

    # 9. Body Measurements (upsert by measured_date)
    existing_bm = {bm.measured_date: bm for bm in session.exec(select(BodyMeasurement)).all()}
    for item in hist_data.get("body_measurements", []):
        dt = _parse_date(item["measured_date"])
        if dt and dt not in existing_bm:
            bm = BodyMeasurement(
                week_number=int(item["week_number"]),
                measured_date=dt,
                weight_kg=item.get("weight_kg"),
                navel_in=item.get("navel_in"),
                chest_in=item.get("chest_in"),
                right_bicep_in=item.get("right_bicep_in"),
                right_thigh_in=item.get("right_thigh_in"),
            )
            session.add(bm)
            existing_bm[dt] = bm

    # 10. Strength Benchmarks (upsert by milestone_label)
    existing_sb = {sb.milestone_label: sb for sb in session.exec(select(StrengthBenchmark)).all()}
    for item in hist_data.get("strength_benchmarks", []):
        lbl = item["milestone_label"]
        if lbl not in existing_sb:
            sb = StrengthBenchmark(
                milestone_label=lbl,
                milestone_date=_parse_date(item["milestone_date"]),
                goblet_squat_max_kg=item.get("goblet_squat_max_kg"),
                flat_bench_max_kg=item.get("flat_bench_max_kg"),
                one_arm_row_max_kg=item.get("one_arm_row_max_kg"),
            )
            session.add(sb)
            existing_sb[lbl] = sb

    # 11. Legacy Nutrition Logs (if any)
    existing_nl = {nl.client_entry_id: nl for nl in session.exec(select(NutritionLog)).all() if nl.client_entry_id}
    for idx, raw in enumerate(hist_data.get("nutrition_logs", [])):
        norm = _normalize_legacy_nutrition_row(raw)
        if not norm:
            continue
        food = existing_foods.get(norm["food_name"].lower())
        if not food:
            continue
        cid = f"legacy_nut_{idx}_{norm['log_date']}_{norm['slot']}"
        if cid not in existing_nl:
            dt_ts = datetime.fromisoformat(str(norm["logged_at"]))
            if dt_ts.tzinfo is None:
                dt_ts = dt_ts.replace(tzinfo=timezone.utc)
            nl = NutritionLog.model_validate({
                "client_entry_id": cid,
                "logged_at": dt_ts,
                "log_date": norm["log_date"],
                "slot": norm["slot"],
                "food_id": food.food_id,
                "food_name": food.food_name,
                "quantity": norm["quantity"],
                "unit_key": "g",
                "grams_resolved": norm["quantity"],
                "protein_g": norm["protein_g"],
                "carbs_g": 0.0,
                "fat_g": 0.0,
                "calories_kcal": norm["calories_kcal"],
            })
            session.add(nl)

    # 12. Legacy Workout Logs (if any)
    existing_wl = {
        (wl.log_date, wl.split_name, wl.exercise_name): wl
        for wl in session.exec(select(WorkoutLog)).all()
    }
    for item in hist_data.get("workout_logs", []):
        dt = _parse_date(item["log_date"])
        key = (dt, item["split_name"], item["exercise_name"])
        if dt and key not in existing_wl:
            wl = WorkoutLog(
                day_label=item["day_label"],
                log_date=dt,
                split_name=item["split_name"],
                exercise_name=item["exercise_name"],
                target_sets=item["target_sets"],
                target_reps=recover_rep_range(str(item["target_reps"])),
                coach_command=item.get("coach_command", "MAINTAIN 🛑"),
                notes=item.get("notes"),
                total_tonnage_kg=float(item.get("total_tonnage_kg") or 0.0),
                estimated_1rm_kg=float(item.get("estimated_1rm_kg") or 0.0),
            )
            session.add(wl)
            session.flush()
            for s in item.get("sets", []):
                session.add(WorkoutLogSet(
                    workout_log_id=wl.id,
                    set_number=s["set_number"],
                    weight_kg=s["weight_kg"],
                    reps=s["reps"],
                    input_unit="KG",
                ))

    # 13. Budget Entries (if any)
    existing_bdg = {b.client_entry_id: b for b in session.exec(select(BudgetEntry)).all() if b.client_entry_id}
    for idx, item in enumerate(hist_data.get("budget_entries", [])):
        cid = f"legacy_bdg_{item['week_number']}_{item['category']}_{idx}"
        if cid not in existing_bdg:
            session.add(BudgetEntry.model_validate({
                "client_entry_id": cid,
                "week_number": item["week_number"],
                "entry_date": _parse_date(item["entry_date"]),
                "month_key": item["month_key"],
                "category": item["category"],
                "amount_inr": item["amount_inr"],
                "note": item.get("note"),
            }))

    # 14. Meal Checklist (365 days)
    existing_mc = {m.day_number: m for m in session.exec(select(MealChecklistDay)).all()}
    for item in hist_data.get("meal_checklist", []):
        dnum = int(item["day_number"])
        if dnum not in existing_mc:
            session.add(MealChecklistDay(
                day_number=dnum,
                pre_workout=bool(item.get("pre_workout", False)),
                breakfast=bool(item.get("breakfast", False)),
                lunch=bool(item.get("lunch", False)),
                snack=bool(item.get("snack", False)),
                dinner=bool(item.get("dinner", False)),
            ))

    # 15. Diet Matrix (Today's Meals planned template)
    existing_dm = {
        (d.item_order, d.food_name): d for d in session.exec(select(DietMatrixItem)).all()
    }
    for item in hist_data.get("diet_matrix", []):
        key = (int(item.get("item_order", 1)), item["food_name"])
        if key not in existing_dm:
            session.add(DietMatrixItem(
                item_order=int(item.get("item_order", 1)),
                meal_slot=item["meal_slot"],
                food_name=item["food_name"],
                quantity_label=item["quantity_label"],
                prep_type=item.get("prep_type", "Raw"),
                protein_g=float(item.get("protein_g", 0.0)),
                calories_kcal=float(item.get("calories_kcal", 0.0)),
                swap_idea=item.get("swap_idea"),
            ))

    session.commit()

    return {
        "foods": len(session.exec(select(Food)).all()),
        "food_units": len(session.exec(select(FoodUnit)).all()),
        "food_synonyms": len(session.exec(select(FoodSynonym)).all()),
        "split_templates": len(session.exec(select(SplitTemplate)).all()),
        "global_config": len(session.exec(select(GlobalConfig)).all()),
        "user_workout_days": len(session.exec(select(UserWorkoutDay)).all()),
        "user_workout_exercises": len(session.exec(select(UserWorkoutExercise)).all()),
        "daily_logs": len(session.exec(select(DailyLog)).all()),
        "body_measurements": len(session.exec(select(BodyMeasurement)).all()),
        "strength_benchmarks": len(session.exec(select(StrengthBenchmark)).all()),
        "nutrition_logs": len(session.exec(select(NutritionLog)).all()),
        "workout_logs": len(session.exec(select(WorkoutLog)).all()),
        "budget_entries": len(session.exec(select(BudgetEntry)).all()),
        "meal_checklist": len(session.exec(select(MealChecklistDay)).all()),
        "diet_matrix": len(session.exec(select(DietMatrixItem)).all()),
    }


def main() -> None:
    parser = argparse.ArgumentParser(description="Idempotent Fitness OS database seeder")
    parser.add_argument("--db-url", default=None, help="Override database URL")
    parser.add_argument("--seed-dir", type=Path, default=DEFAULT_SEED_DIR)
    args = parser.parse_args()

    eng = create_db_engine(args.db_url)
    init_db(eng)
    with Session(eng) as session:
        counts = seed_all(session, args.seed_dir)
    print("Seed completed:", counts)


if __name__ == "__main__":
    main()
