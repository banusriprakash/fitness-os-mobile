"""Pure Workout Split Engine implementing specs/02_formulas.md (C2, C3) & specs/06_scripts_and_ui.md."""

from __future__ import annotations

from typing import Any, Iterable, Mapping

from app.engines.calc_engine import round_exact
from app.models.enums import MUSCLE_GROUPS, DayType, SplitTemplateId

SPLIT_DEFINITIONS: dict[str, dict[str, Any]] = {
    SplitTemplateId.PPL.value: {"name": "Push / Pull / Legs", "default_days": 6},
    SplitTemplateId.BRO_SPLIT.value: {"name": "Bro Split (5-Day)", "default_days": 5},
    SplitTemplateId.UPPER_LOWER.value: {"name": "Upper / Lower Split", "default_days": 4},
    SplitTemplateId.FULL_BODY.value: {"name": "Full Body Workout", "default_days": 3},
    SplitTemplateId.ARNOLD.value: {"name": "Arnold Split", "default_days": 6},
    SplitTemplateId.PHUL.value: {"name": "PHUL (Power Hypertrophy Upper Lower)", "default_days": 4},
    SplitTemplateId.PHAT.value: {"name": "PHAT (Power Hypertrophy Adaptive)", "default_days": 5},
    SplitTemplateId.CUSTOM.value: {"name": "Custom Workout Split", "default_days": 4},
}


def _attr(obj: Any, key: str, default: Any = None) -> Any:
    if isinstance(obj, Mapping):
        return obj.get(key, default)
    return getattr(obj, key, default)


def classify_volume_status(effective_sets: float) -> str:
    if effective_sets <= 0.0:
        return "No Volume Logged"
    if effective_sets < 6.0:
        return "Below MEV (Maintenance)"
    if effective_sets < 10.0:
        return "MEV (Minimum Effective)"
    if effective_sets <= 20.0:
        return "MAV (Optimal Hypertrophy)"
    return "MRV (High Fatigue / Overreaching)"


def estimate_session_minutes(day_type: str, exercise_count: int, total_sets: int) -> int:
    dt = (day_type or DayType.TRAINING.value).strip().upper()
    if dt == DayType.REST.value:
        return 0
    if dt == DayType.ACTIVE_RECOVERY.value:
        return 30
    return int(round_exact((total_sets * 3.2) + (exercise_count * 2.0), 0))


def compute_weekly_volume(
    days: Iterable[Any],
    exercises: Iterable[Any],
) -> list[dict[str, Any]]:
    """Compute effective weekly sets (1.0x primary + 0.5x secondary) across TRAINING days only."""
    training_day_ids = {
        str(_attr(d, "day_id"))
        for d in days
        if str(_attr(d, "day_type", "")).strip().upper() == DayType.TRAINING.value
    }

    direct: dict[str, int] = {m: 0 for m in MUSCLE_GROUPS}
    indirect: dict[str, float] = {m: 0.0 for m in MUSCLE_GROUPS}

    for ex in exercises:
        did = str(_attr(ex, "day_id"))
        if did not in training_day_ids:
            continue
        sets = int(_attr(ex, "target_sets", 0) or 0)
        pm = str(_attr(ex, "primary_muscle", "") or "").strip()
        sm = str(_attr(ex, "secondary_muscle", "") or "").strip()
        if pm in direct:
            direct[pm] += sets
        if sm in indirect and sm != pm:
            indirect[sm] += 0.5 * sets

    report = []
    for m in MUSCLE_GROUPS:
        d_sets = direct[m]
        i_sets = round_exact(indirect[m], 1)
        eff = round_exact(d_sets + i_sets, 1)
        report.append({
            "muscle": m,
            "direct_sets": d_sets,
            "indirect_sets": i_sets,
            "effective_sets": eff,
            "target_landmark": "10 - 20 sets (MAV)",
            "status": classify_volume_status(eff),
        })
    return report


def compute_plan_summary(
    days: Iterable[Any],
    exercises: Iterable[Any],
) -> dict[str, Any]:
    day_list = sorted(list(days), key=lambda d: int(_attr(d, "day_order", 1)))
    ex_list = list(exercises)

    day_summaries = []
    total_training_days = 0
    total_weekly_sets = 0
    total_weekly_minutes = 0

    for d in day_list:
        did = str(_attr(d, "day_id"))
        dtype = str(_attr(d, "day_type", DayType.TRAINING.value)).strip().upper()
        day_exs = [e for e in ex_list if str(_attr(e, "day_id")) == did]
        ex_count = len(day_exs)
        sets_sum = sum(int(_attr(e, "target_sets", 0) or 0) for e in day_exs)
        est_min = estimate_session_minutes(dtype, ex_count, sets_sum)

        if dtype == DayType.TRAINING.value:
            total_training_days += 1
        total_weekly_sets += sets_sum if dtype == DayType.TRAINING.value else 0
        total_weekly_minutes += est_min

        day_summaries.append({
            "day_id": did,
            "day_order": int(_attr(d, "day_order", 1)),
            "day_label": str(_attr(d, "day_label", "")),
            "day_type": dtype,
            "template_id": str(_attr(d, "template_id", SplitTemplateId.PPL.value)),
            "muscle_groups_csv": str(_attr(d, "muscle_groups_csv", "")),
            "exercise_count": ex_count,
            "total_sets": sets_sum,
            "estimated_session_minutes": est_min,
        })

    return {
        "training_days_count": total_training_days,
        "total_weekly_sets": total_weekly_sets,
        "estimated_weekly_minutes": total_weekly_minutes,
        "days": day_summaries,
        "weekly_volume": compute_weekly_volume(day_list, ex_list),
    }


def scale_training_days(
    days: list[dict[str, Any]],
    target_training_days: int,
) -> list[dict[str, Any]]:
    """Scale active training days (1-7) by toggling day_type without wiping exercises."""
    if not 1 <= target_training_days <= 7:
        raise ValueError("target_training_days must be between 1 and 7")

    ordered = sorted([dict(d) for d in days], key=lambda d: int(d["day_order"]))
    # Prefer days that have non-empty muscles / aren't labeled purely Rest when activating
    non_rest_candidates = [
        d for d in ordered
        if "rest" not in d["day_label"].lower() and "recovery" not in d["day_label"].lower()
    ]
    rest_candidates = [d for d in ordered if d not in non_rest_candidates]
    priority = non_rest_candidates + rest_candidates

    active_ids = {d["day_id"] for d in priority[:target_training_days]}
    for d in ordered:
        if d["day_id"] in active_ids:
            d["day_type"] = DayType.TRAINING.value
        else:
            if d["day_type"] == DayType.TRAINING.value:
                d["day_type"] = DayType.REST.value
    return ordered


def apply_split_template(
    template_id: str,
    template_rows: Iterable[Any],
    target_training_days: int | None = None,
) -> list[dict[str, Any]]:
    tid = template_id.strip().upper()
    if tid not in SPLIT_DEFINITIONS:
        raise ValueError(f"Unsupported split template '{template_id}'")

    rows = sorted(
        [r for r in template_rows if str(_attr(r, "template_id", "")).strip().upper() == tid],
        key=lambda r: int(_attr(r, "day_order", 1)),
    )
    if not rows:
        raise ValueError(f"No template rows found for '{tid}'")

    days = [
        {
            "day_id": f"DAY_{int(_attr(r, 'day_order', idx + 1))}",
            "plan_status": "PLAN_INIT",
            "template_id": tid,
            "day_order": int(_attr(r, "day_order", idx + 1)),
            "day_label": str(_attr(r, "day_label", "")),
            "day_type": str(_attr(r, "day_type", DayType.TRAINING.value)).strip().upper(),
            "muscle_groups_csv": str(_attr(r, "muscle_groups_csv", "")),
        }
        for idx, r in enumerate(rows)
    ]

    if target_training_days is not None:
        days = scale_training_days(days, target_training_days)
    return days


_MUSCLE_DEFAULTS: dict[str, tuple[str, str, str | None, int, str, float, str, float]] = {
    "Chest": ("Incline Dumbbell Press", "Chest", "Triceps", 4, "8-10", 120.0, "RPE", 8.5),
    "Back": ("Wide Grip Lat Pulldown", "Back", "Biceps", 4, "8-12", 130.0, "RPE", 8.5),
    "Shoulders": ("Cable Lateral Raise", "Shoulders", None, 3, "12-15", 25.0, "RIR", 1.0),
    "Biceps": ("Incline Dumbbell Curl", "Biceps", None, 3, "10-12", 50.0, "RIR", 1.0),
    "Triceps": ("Overhead Cable Tricep Extension", "Triceps", None, 3, "10-12", 65.0, "RIR", 1.0),
    "Quads": ("Barbell / Hack Squat", "Quads", "Glutes", 4, "6-8", 195.0, "RPE", 8.5),
    "Hamstrings": ("Romanian Deadlift", "Hamstrings", "Glutes", 3, "8-10", 175.0, "RPE", 8.0),
    "Glutes": ("Bulgarian Split Squat", "Glutes", "Quads", 3, "8-12", 90.0, "RPE", 8.5),
    "Calves": ("Standing Calf Raise", "Calves", None, 4, "12-15", 145.0, "RIR", 1.0),
    "Core": ("Standing Cable Crunch", "Core", None, 3, "12-15", 90.0, "RPE", 8.5),
}


def _presets_for_day(tid: str, day_order: int, day_label: str, muscles_csv: str) -> list[tuple[str, str, str | None, int, str, float, str, float]]:
    lbl = day_label.lower()
    if tid == "PHUL":
        if ("upper" in lbl and "power" in lbl) or day_order == 1:
            return [
                ("Flat Barbell Bench Press", "Chest", "Triceps", 4, "3-5", 155.0, "RPE", 8.5),
                ("Bent-Over Barbell Row", "Back", "Biceps", 4, "3-5", 145.0, "RPE", 8.5),
                ("Overhead Barbell Press", "Shoulders", "Triceps", 3, "5-8", 105.0, "RPE", 8.0),
                ("EZ-Bar Curl", "Biceps", None, 3, "6-10", 70.0, "RIR", 1.5),
                ("EZ-Bar Skullcrushers", "Triceps", None, 3, "6-10", 75.0, "RIR", 1.5),
            ]
        if ("lower" in lbl and "power" in lbl) or day_order == 2:
            return [
                ("Barbell / Hack Squat", "Quads", "Glutes", 4, "3-5", 205.0, "RPE", 8.5),
                ("Romanian Deadlift", "Hamstrings", "Glutes", 4, "5-8", 185.0, "RPE", 8.0),
                ("45-Degree Leg Press", "Quads", "Glutes", 3, "8-10", 320.0, "RIR", 1.5),
                ("Seated Leg Curl", "Hamstrings", None, 3, "6-10", 110.0, "RPE", 8.5),
                ("Standing Calf Raise", "Calves", None, 4, "6-10", 150.0, "RIR", 1.0),
            ]
        if ("upper" in lbl and "hypertrophy" in lbl) or day_order == 4:
            return [
                ("Incline Dumbbell Press", "Chest", "Shoulders", 4, "8-12", 120.0, "RPE", 8.5),
                ("Wide Grip Lat Pulldown", "Back", "Biceps", 4, "8-12", 130.0, "RPE", 8.5),
                ("Cable Lateral Raise", "Shoulders", None, 3, "12-15", 25.0, "RIR", 1.0),
                ("Chest-Supported Row", "Back", "Biceps", 3, "10-12", 120.0, "RPE", 8.5),
                ("Incline Dumbbell Curl", "Biceps", None, 3, "10-12", 50.0, "RIR", 1.0),
                ("Overhead Cable Tricep Extension", "Triceps", None, 3, "10-12", 65.0, "RIR", 1.0),
            ]
        return [
            ("Bulgarian Split Squat", "Quads", "Glutes", 3, "8-12", 90.0, "RPE", 8.5),
            ("Seated Leg Curl", "Hamstrings", None, 4, "10-12", 100.0, "RPE", 8.5),
            ("Leg Extension", "Quads", None, 3, "12-15", 120.0, "RIR", 1.0),
            ("Seated Calf Raise", "Calves", None, 4, "12-15", 90.0, "RIR", 1.0),
            ("Standing Cable Crunch", "Core", None, 3, "12-15", 90.0, "RPE", 8.5),
        ]

    if tid == "UPPER_LOWER":
        if "upper" in lbl and ("a" in lbl or day_order <= 2):
            return [
                ("Smith Machine Chest Press", "Chest", "Triceps", 4, "6-8", 150.0, "RPE", 8.5),
                ("Bent-Over Barbell Row", "Back", "Biceps", 4, "6-8", 145.0, "RPE", 8.5),
                ("Seated Smith Overhead Press", "Shoulders", "Triceps", 3, "8-10", 115.0, "RPE", 8.0),
                ("Wide Grip Lat Pulldown", "Back", "Biceps", 3, "8-12", 130.0, "RPE", 8.5),
                ("Incline Dumbbell Curl", "Biceps", None, 3, "10-12", 50.0, "RIR", 1.0),
                ("EZ-Bar Skullcrushers", "Triceps", None, 3, "10-12", 75.0, "RPE", 8.5),
            ]
        if "upper" in lbl:
            return [
                ("Incline Dumbbell Press", "Chest", "Shoulders", 4, "8-10", 120.0, "RPE", 8.5),
                ("Chest-Supported Row", "Back", "Biceps", 4, "8-10", 125.0, "RPE", 8.5),
                ("Cable Lateral Raise", "Shoulders", None, 3, "12-15", 25.0, "RIR", 1.0),
                ("Pec Deck Fly", "Chest", None, 3, "12-15", 110.0, "RIR", 1.0),
                ("Hammer Curl", "Biceps", None, 3, "10-12", 55.0, "RIR", 1.0),
                ("Overhead Cable Tricep Extension", "Triceps", None, 3, "10-12", 65.0, "RPE", 8.5),
            ]
        return [
            ("Barbell / Hack Squat", "Quads", "Glutes", 4, "6-8", 195.0, "RPE", 8.0),
            ("Romanian Deadlift", "Hamstrings", "Glutes", 3, "8-10", 175.0, "RPE", 8.0),
            ("Seated Leg Curl", "Hamstrings", None, 3, "10-12", 105.0, "RPE", 8.5),
            ("Standing Calf Raise", "Calves", None, 4, "12-15", 145.0, "RIR", 1.0),
            ("Standing Cable Crunch", "Core", None, 3, "12-15", 90.0, "RPE", 8.5),
        ]

    muscles = [m.strip() for m in (muscles_csv or "").split(",") if m.strip() in _MUSCLE_DEFAULTS]
    if not muscles:
        muscles = ["Chest", "Back", "Quads"]
    return [_MUSCLE_DEFAULTS[m] for m in muscles]


def generate_exercises_for_split(template_id: str, days: list[dict[str, Any]]) -> list[dict[str, Any]]:
    tid = template_id.strip().upper()
    ordered = sorted(days, key=lambda d: int(d["day_order"]))
    out: list[dict[str, Any]] = []
    idx = 1
    for d in ordered:
        if str(d.get("day_type", "")).strip().upper() != DayType.TRAINING.value:
            continue
        presets = _presets_for_day(tid, int(d["day_order"]), str(d.get("day_label", "")), str(d.get("muscle_groups_csv", "")))
        for ord_i, (name, pm, sm, sets, reps, load_lbs, itype, itarget) in enumerate(presets, start=1):
            out.append({
                "exercise_id": f"{tid}_EX_{idx}",
                "day_id": d["day_id"],
                "exercise_order": ord_i,
                "exercise_name": name,
                "primary_muscle": pm,
                "secondary_muscle": sm,
                "target_sets": sets,
                "target_reps": reps,
                "target_load_lbs": load_lbs,
                "intensity_type": itype,
                "intensity_target": itarget,
                "load_unit": "LBS",
            })
            idx += 1
    return out


def reorder_items(items: list[dict[str, Any]], ordered_ids: list[str], id_key: str, order_key: str) -> list[dict[str, Any]]:
    by_id = {item[id_key]: dict(item) for item in items}
    result: list[dict[str, Any]] = []
    seen = set()
    for idx, item_id in enumerate(ordered_ids, start=1):
        if item_id in by_id:
            obj = by_id[item_id]
            obj[order_key] = idx
            result.append(obj)
            seen.add(item_id)
    next_idx = len(result) + 1
    for item in items:
        if item[id_key] not in seen:
            obj = dict(item)
            obj[order_key] = next_idx
            next_idx += 1
            result.append(obj)
    return result
