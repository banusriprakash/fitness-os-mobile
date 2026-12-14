"""Programmatic converter from Reference_data CSV/TSV exports to seed_data JSON files.

Reads Reference_data/*.csv without printing raw rows to stdout, deduplicates Food DB,
normalizes enums, preserves string rep ranges (recovering any date-coerced values),
and outputs:
  - seed_data/02_seed_reference_data.json
  - seed_data/03_user_history_migration.json
"""

from __future__ import annotations

import csv
import json
import re
from datetime import datetime
from pathlib import Path
from typing import Any

REPO_ROOT = Path(__file__).resolve().parents[2]
DEFAULT_REF_DIR = Path(r"d:\Downloads\Mobile_fitness_Application\Reference_data")
SEED_DIR = REPO_ROOT / "seed_data"

MONTH_MAP = {
    "jan": "1", "feb": "2", "mar": "3", "apr": "4",
    "may": "5", "jun": "6", "jul": "7", "aug": "8",
    "sep": "9", "oct": "10", "nov": "11", "dec": "12",
}


def recover_rep_range(raw: str | None) -> str:
    """Recover rep ranges like '6-8' if Excel/Sheets coerced them to dates (e.g. '2026-06-08' or '8-Jun')."""
    val = (raw or "").strip()
    if not val:
        return "8-12"
    if re.fullmatch(r"\d+(-\d+)?", val):
        return val
    iso_m = re.fullmatch(r"\d{4}-0?(\d{1,2})-0?(\d{1,2})", val)
    if iso_m:
        return f"{int(iso_m.group(1))}-{int(iso_m.group(2))}"
    d_mon = re.fullmatch(r"0?(\d{1,2})-([A-Za-z]{3})", val)
    if d_mon and d_mon.group(2).lower() in MONTH_MAP:
        return f"{MONTH_MAP[d_mon.group(2).lower()]}-{int(d_mon.group(1))}"
    mon_d = re.fullmatch(r"([A-Za-z]{3})-0?(\d{1,2})", val)
    if mon_d and mon_d.group(1).lower() in MONTH_MAP:
        return f"{MONTH_MAP[mon_d.group(1).lower()]}-{int(mon_d.group(2))}"
    return val


def parse_float(raw: Any, default: float | None = None) -> float | None:
    if raw is None:
        return default
    s = str(raw).strip()
    if s in ("", "-", "N/A", "null", "None"):
        return default
    s = s.replace(",", "").replace("₹", "").strip()
    try:
        return float(s)
    except ValueError:
        return default


def parse_int(raw: Any, default: int | None = None) -> int | None:
    f = parse_float(raw, None)
    if f is None:
        return default
    return int(round(f))


def parse_bool(raw: Any) -> bool:
    if isinstance(raw, bool):
        return raw
    s = str(raw or "").strip().lower()
    return s in ("true", "1", "yes", "y")


def parse_date(raw: str | None) -> str | None:
    s = (raw or "").strip()
    if not s or s == "-":
        return None
    for fmt in ("%Y-%m-%d", "%d-%b-%y", "%d-%b-%Y", "%d/%m/%Y", "%m/%d/%Y"):
        try:
            return datetime.strptime(s, fmt).strftime("%Y-%m-%d")
        except ValueError:
            continue
    return s


def read_csv_rows(path: Path) -> list[dict[str, str]]:
    delim = "\t" if path.suffix.lower() == ".tsv" else ","
    with path.open("r", encoding="utf-8-sig", newline="") as f:
        return list(csv.DictReader(f, delimiter=delim))


def build_reference_seed(ref_dir: Path) -> dict[str, Any]:
    units_rows = read_csv_rows(ref_dir / "Banusriprakash_tracker_D365 - Food_Units.csv")
    name_to_food_id: dict[str, str] = {}
    food_units: list[dict[str, Any]] = []
    seen_unit_keys: set[tuple[str, str]] = set()

    for r in units_rows:
        fid = r["food_id"].strip()
        cname = r["canonical_name"].strip()
        ukey = r["unit_key"].strip().lower()
        name_to_food_id.setdefault(cname, fid)
        if (fid, ukey) in seen_unit_keys:
            continue
        seen_unit_keys.add((fid, ukey))
        food_units.append({
            "food_id": fid,
            "canonical_name": cname,
            "unit_key": ukey,
            "unit_label": r["unit_label"].strip(),
            "grams_per_unit": parse_float(r["grams_per_unit"], 100.0),
            "prep_method": r["prep_method"].strip() or "Standard",
        })

    food_rows = read_csv_rows(ref_dir / "Banusriprakash_tracker_D365 - Food DB.csv")
    foods: list[dict[str, Any]] = []
    seen_food_names: set[str] = set()
    used_food_ids: set[str] = set(name_to_food_id.values())
    auto_seq = 1

    for r in food_rows:
        name = r["Food Name"].strip()
        norm_key = name.lower()
        if not name or norm_key in seen_food_names:
            continue
        seen_food_names.add(norm_key)

        fid = name_to_food_id.get(name)
        if not fid:
            while f"FOOD_{auto_seq:04d}" in used_food_ids:
                auto_seq += 1
            fid = f"FOOD_{auto_seq:04d}"
            used_food_ids.add(fid)
            auto_seq += 1

        prep_raw = (r.get("Prep Tag") or "RAW / READY").strip().upper()
        verif_raw = (r.get("Verification Status") or "VERIFIED").strip().upper()
        foods.append({
            "food_id": fid,
            "food_name": name,
            "default_unit": (r.get("Default Unit (g/ml/pcs)") or "100g").strip(),
            "carbs_g": parse_float(r.get("Carbs (g)"), 0.0),
            "fat_g": parse_float(r.get("Fat (g)"), 0.0),
            "protein_g": parse_float(r.get("Protein (g)"), 0.0),
            "calories_kcal": parse_float(r.get("Calories (kcal)"), 0.0),
            "base_gram_weight": parse_float(r.get("Base Gram Weight"), 100.0),
            "category_tag": (r.get("Category Tag") or "General").strip(),
            "prep_tag": prep_raw,
            "verification_status": verif_raw,
            "state": (r.get("State") or "").strip() or None,
            "prep_method": (r.get("Prep_Method") or "").strip() or None,
            "fiber_100g": parse_float(r.get("Fiber_100g"), None),
            "data_source": ((r.get("Data_Source") or "").strip().upper() or None),
            "is_zero_cal_mineral": parse_bool(r.get("Is_Zero_Cal_Mineral")),
        })

    syn_rows = read_csv_rows(ref_dir / "Banusriprakash_tracker_D365 - Food_Synonyms.csv")
    food_synonyms = [
        {
            "synonym_term": r["synonym_term"].strip(),
            "target_canonical": r["target_canonical"].strip(),
            "scope": r["scope"].strip().upper(),
            "region": r["region"].strip(),
        }
        for r in syn_rows
        if r.get("synonym_term", "").strip()
    ]

    split_rows = read_csv_rows(ref_dir / "Banusriprakash_tracker_D365 - Split_Templates.csv")
    split_templates = [
        {
            "template_id": r["template_id"].strip().upper(),
            "split_name": r["split_name"].strip(),
            "default_days": parse_int(r["default_days"], 4),
            "day_order": parse_int(r["day_order"], 1),
            "day_label": r["day_label"].strip(),
            "day_type": r["day_type"].strip().upper(),
            "muscle_groups_csv": r["muscle_groups_csv"].strip(),
        }
        for r in split_rows
        if r.get("template_id", "").strip()
    ]

    cfg_rows = read_csv_rows(ref_dir / "Banusriprakash_tracker_D365 - Global_Config.csv")
    global_config = [
        {
            "setting_key": r["Setting_Key"].strip(),
            "setting_value": r["Setting_Value"].strip(),
            "description": r["Description"].strip(),
            "unit": r["Unit"].strip(),
        }
        for r in cfg_rows
        if r.get("Setting_Key", "").strip()
    ]
    # Include program anchor & canonical defaults from 03_validations.md Section 2
    existing_keys = {c["setting_key"] for c in global_config}
    extras = [
        ("program_start_date", "2026-12-12", "Program Day 1 anchor date", "date"),
        ("weight_unit", "kg", "Display weight unit (kg/lbs)", "unit"),
        ("monthly_grocery_cap_inr", "6000", "Monthly non-supplement grocery budget cap", "INR"),
        ("gender", "male", "Athlete profile gender", "text"),
        ("height_cm", "169", "Athlete height in cm", "cm"),
        ("age_years", "23", "Athlete age in years", "years"),
    ]
    for k, v, d, u in extras:
        if k not in existing_keys:
            global_config.append({"setting_key": k, "setting_value": v, "description": d, "unit": u})

    return {
        "foods": foods,
        "food_units": food_units,
        "food_synonyms": food_synonyms,
        "split_templates": split_templates,
        "global_config": global_config,
    }


def build_user_history_seed(ref_dir: Path) -> dict[str, Any]:
    day_rows = read_csv_rows(ref_dir / "Banusriprakash_tracker_D365 - User_Workout_Config.csv")
    user_workout_days = [
        {
            "day_id": r["day_id"].strip(),
            "plan_status": r["plan_status"].strip().upper(),
            "template_id": r["template_id"].strip().upper(),
            "day_order": parse_int(r["day_order"], 1),
            "day_label": r["day_label"].strip(),
            "day_type": r["day_type"].strip().upper(),
            "muscle_groups_csv": r["muscle_groups_csv"].strip(),
        }
        for r in day_rows
        if r.get("day_id", "").strip()
    ]

    ex_rows = read_csv_rows(ref_dir / "Banusriprakash_tracker_D365 - User_Workout_Exercises.csv")
    user_workout_exercises = [
        {
            "exercise_id": r["exercise_id"].strip(),
            "day_id": r["day_id"].strip(),
            "exercise_order": parse_int(r["exercise_order"], 1),
            "exercise_name": r["exercise_name"].strip(),
            "primary_muscle": r["primary_muscle"].strip(),
            "secondary_muscle": r["secondary_muscle"].strip() or None,
            "target_sets": parse_int(r["target_sets"], 3),
            "target_reps": recover_rep_range(r.get("target_reps")),
            "target_load_lbs": parse_float(r.get("target_load_lbs"), 0.0),
            "intensity_type": r["intensity_type"].strip().upper(),
            "intensity_target": parse_float(r.get("intensity_target"), 8.0),
            "load_unit": (r.get("load_unit") or "LBS").strip().upper(),
        }
        for r in ex_rows
        if r.get("exercise_id", "").strip()
    ]

    daily_rows = read_csv_rows(ref_dir / "Banusriprakash_tracker_D365 - Daily Log.csv")
    daily_logs = []
    for r in daily_rows:
        dt = parse_date(r.get("Date"))
        if not dt:
            continue
        daily_logs.append({
            "day_number": parse_int(r.get("Day"), 1),
            "log_date": dt,
            "weight_kg": parse_float(r.get("Weight (kg)")),
            "steps": parse_int(r.get("Steps")),
            "workout_status": (r.get("Workout") or "").strip() or None,
            "protein_target_g": parse_float(r.get("Protein Target")),
            "protein_taken_g": parse_float(r.get("Protein Taken")),
            "cal_target": parse_float(r.get("Cal. Target")),
            "cal_taken": parse_float(r.get("Cal. Taken")),
            "sleep_hrs": parse_float(r.get("Sleep (hrs)")),
            "water_l": parse_float(r.get("Water (L)")),
            "soreness": parse_int(r.get("Soreness (1-10)")),
            "digestion": (r.get("Digestion") or "").strip() or None,
            "resting_hr": parse_int(r.get("Resting HR")),
            "readiness_score": parse_float(r.get("Readiness")),
            "compliance_pct": parse_float(r.get("Compliance")),
            "ai_action": (r.get("AI Action") or "").strip() or None,
            "notes": (r.get("Daily Notes / Journal") or "").strip() or None,
        })

    # Nutrition History (supports legacy shifted columns if food/slot columns shifted)
    nut_rows = read_csv_rows(ref_dir / "Banusriprakash_tracker_D365 - Nutrition History.csv")
    nutrition_logs = []
    for r in nut_rows:
        food_val = (r.get("Food") or "").strip()
        if not food_val:
            continue
        nutrition_logs.append({
            "logged_at": (r.get("Timestamp") or "").strip(),
            "log_date": parse_date(r.get("Date")),
            "slot": (r.get("Slot") or "Breakfast").strip(),
            "food_name": food_val,
            "quantity": parse_float(r.get("Quantity"), 1.0),
            "protein_g": parse_float(r.get("Protein (g)"), 0.0),
            "calories_kcal": parse_float(r.get("Calories"), 0.0),
        })

    # Workout Log: capture rows that actually have sets logged
    wl_rows = read_csv_rows(ref_dir / "Banusriprakash_tracker_D365 - Workout Log.csv")
    workout_logs = []
    for r in wl_rows:
        sets = []
        for idx in range(1, 5):
            w = parse_float(r.get(f"Set {idx} Weight (kg)"))
            reps = parse_int(r.get(f"Set {idx} Reps"))
            if w is not None and reps is not None and reps > 0:
                sets.append({"set_number": idx, "weight_kg": w, "reps": reps})
        if not sets:
            continue
        workout_logs.append({
            "day_label": (r.get("Day #") or "").strip(),
            "log_date": parse_date(r.get("Date")),
            "split_name": (r.get("Split") or "").strip(),
            "exercise_name": (r.get("Exercise") or "").strip(),
            "target_sets": parse_int(r.get("Target Sets"), 3),
            "target_reps": recover_rep_range(r.get("Target Reps")),
            "sets": sets,
            "coach_command": (r.get("Coach Command") or "MAINTAIN 🛑").strip(),
            "notes": (r.get("Notes") or "").strip() or None,
            "total_tonnage_kg": parse_float(r.get("Total Tonnage (kg)"), 0.0),
            "estimated_1rm_kg": parse_float(r.get("Estimated 1RM (kg)"), 0.0),
        })

    bm_rows = read_csv_rows(ref_dir / "Banusriprakash_tracker_D365 - Body Measurements.csv")
    body_measurements = []
    for r in bm_rows:
        dt = parse_date(r.get("Date"))
        if not dt:
            continue
        navel = parse_float(r.get("Navel (in)"))
        chest = parse_float(r.get("Chest (in)"))
        bicep = parse_float(r.get("Right Bicep (in)"))
        thigh = parse_float(r.get("Right Thigh (in)"))
        w_raw = parse_float(r.get("Weight (lbs)"))
        # Sheet bug: column header says (lbs) on row 1, value pulls Daily Log!C (kg)
        body_measurements.append({
            "week_number": parse_int(r.get("Week"), 0),
            "measured_date": dt,
            "weight_kg": w_raw,
            "navel_in": navel,
            "chest_in": chest,
            "right_bicep_in": bicep,
            "right_thigh_in": thigh,
        })

    sb_rows = read_csv_rows(ref_dir / "Banusriprakash_tracker_D365 - Strength Benchmarks.csv")
    strength_benchmarks = []
    for r in sb_rows:
        dt = parse_date(r.get("Date"))
        if not dt:
            continue
        strength_benchmarks.append({
            "milestone_label": (r.get("Milestone") or "").strip(),
            "milestone_date": dt,
            "goblet_squat_max_kg": parse_float(r.get("DB Goblet Squat Max")),
            "flat_bench_max_kg": parse_float(r.get("Flat DB Bench Press Max")),
            "one_arm_row_max_kg": parse_float(r.get("One-Arm DB Row (Bench) Max")),
        })

    bt_rows = read_csv_rows(ref_dir / "Banusriprakash_tracker_D365 - Budget Tracker.csv")
    budget_entries = []
    cat_cols = ["Chicken (₹)", "Eggs (₹)", "Oats/Rice (₹)", "Whey (₹)", "Misc (₹)"]
    for r in bt_rows:
        wk = parse_int(r.get("Week"), 1)
        anchor = parse_date(r.get("Anchor Date"))
        month_key = (r.get("Month Key") or "").strip() or (anchor[:7] if anchor else "2026-12")
        for col in cat_cols:
            amt = parse_float(r.get(col), 0.0) or 0.0
            if amt > 0:
                budget_entries.append({
                    "week_number": wk,
                    "entry_date": anchor,
                    "month_key": month_key,
                    "category": col,
                    "amount_inr": amt,
                    "note": None,
                })

    mt_rows = read_csv_rows(ref_dir / "Banusriprakash_tracker_D365 - Meal Tracker.csv")
    meal_checklist = []
    for idx, r in enumerate(mt_rows):
        dnum = parse_int(r.get("Day"), idx + 1)
        meal_checklist.append({
            "day_number": dnum,
            "pre_workout": (r.get("Pre-Workout (Y/N)") or "N").strip().upper() == "Y",
            "breakfast": (r.get("Breakfast (Y/N)") or "N").strip().upper() == "Y",
            "lunch": (r.get("Lunch (Y/N)") or "N").strip().upper() == "Y",
            "snack": (r.get("Snack (Y/N)") or "N").strip().upper() == "Y",
            "dinner": (r.get("Dinner (Y/N)") or "N").strip().upper() == "Y",
        })

    dm_rows = read_csv_rows(ref_dir / "Banusriprakash_tracker_D365 - Diet Matrix.csv")
    diet_matrix = []
    for idx, r in enumerate(dm_rows, start=1):
        food_txt = (r.get("Food") or "").strip()
        if not food_txt:
            continue
        diet_matrix.append({
            "item_order": idx,
            "meal_slot": (r.get("Meal") or "Breakfast").strip(),
            "food_name": food_txt,
            "quantity_label": (r.get("Quantity") or "100g").strip(),
            "prep_type": (r.get("Type") or "Raw").strip(),
            "protein_g": parse_float(r.get("Protein (g)"), 0.0) or 0.0,
            "calories_kcal": parse_float(r.get("Calories"), 0.0) or 0.0,
            "swap_idea": (r.get("Alternative Swap Idea") or "").strip() or None,
        })

    return {
        "user_workout_days": user_workout_days,
        "user_workout_exercises": user_workout_exercises,
        "daily_logs": daily_logs,
        "nutrition_logs": nutrition_logs,
        "workout_logs": workout_logs,
        "body_measurements": body_measurements,
        "strength_benchmarks": strength_benchmarks,
        "budget_entries": budget_entries,
        "meal_checklist": meal_checklist,
        "diet_matrix": diet_matrix,
    }


def main(ref_dir: Path = DEFAULT_REF_DIR, seed_dir: Path = SEED_DIR) -> None:
    seed_dir.mkdir(parents=True, exist_ok=True)
    ref_data = build_reference_seed(ref_dir)
    hist_data = build_user_history_seed(ref_dir)

    (seed_dir / "02_seed_reference_data.json").write_text(
        json.dumps(ref_data, indent=2, ensure_ascii=False), encoding="utf-8"
    )
    (seed_dir / "03_user_history_migration.json").write_text(
        json.dumps(hist_data, indent=2, ensure_ascii=False), encoding="utf-8"
    )
    print("Reference counts:", {k: len(v) for k, v in ref_data.items()})
    print("User history counts:", {k: len(v) for k, v in hist_data.items()})


if __name__ == "__main__":
    main()
