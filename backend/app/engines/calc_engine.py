"""Precision math engine implementing specs/02_formulas.md and specs/05_golden_tests.md."""

from __future__ import annotations

import re
from dataclasses import dataclass
from datetime import date
from decimal import Decimal, ROUND_HALF_UP
from typing import Any, Iterable, Mapping

LBS_TO_KG = 0.45359237
EPSILON = 1e-12
BASE_100_RE = re.compile(r"^100\s*(g|ml)\b", re.IGNORECASE)
UNIT_HINT_RE = re.compile(
    r"1\s*(?:unit|pc|pcs|piece|scoop|serving)\s*=\s*([0-9]+(?:\.[0-9]+)?)\s*(?:g|ml)?",
    re.IGNORECASE,
)

STANDARD_HOUSEHOLD_GRAMS: dict[str, float] = {
    "katori": 150.0,
    "bowl": 150.0,
    "davara": 135.0,
    "tumbler": 135.0,
    "plate": 250.0,
    "plates": 250.0,
    "cup": 175.0,
    "cups": 175.0,
    "tbsp": 14.0,
    "tablespoon": 14.0,
    "tsp": 5.0,
    "teaspoon": 5.0,
}


def round_exact(val: float, decimals: int = 1) -> float:
    """Half-up decimal rounding with epsilon snap (<1e-12 -> 0) and no -0.0."""
    if abs(val) < EPSILON:
        return 0.0
    d = Decimal(str(val))
    quant = Decimal("1") if decimals <= 0 else Decimal(f"1.{'0' * decimals}")
    rounded = float(d.quantize(quant, rounding=ROUND_HALF_UP))
    if abs(rounded) < EPSILON or rounded == 0.0:
        return 0.0
    return rounded


def _strip_trailing_zeros(val: float, decimals: int) -> str:
    r = round_exact(val, decimals)
    if decimals <= 0 or r == int(r):
        return str(int(r))
    s = f"{r:.{decimals}f}".rstrip("0").rstrip(".")
    return "0" if s in ("-0", "") else s


def format_metric(val: float | None, metric_type: str) -> str:
    """Format numeric metric with context-aware rules and zero floating-point artifacts."""
    if val is None:
        return "-"
    mtype = metric_type.strip().lower()
    if mtype == "weight":
        return f"{_strip_trailing_zeros(val, 1)} kg"
    if mtype == "weight_delta":
        r = round_exact(val, 2)
        if r == 0.0:
            return "0 kg"
        sign = "+" if r > 0 else "-"
        return f"{sign}{_strip_trailing_zeros(abs(r), 2)} kg"
    if mtype == "weekly_trend":
        r = round_exact(val, 2)
        if r == 0.0:
            return "0 kg/wk"
        sign = "+" if r > 0 else "-"
        return f"{sign}{_strip_trailing_zeros(abs(r), 2)} kg/wk"
    if mtype == "calories":
        return f"{int(round_exact(val, 0))} kcal"
    if mtype == "macro":
        return f"{_strip_trailing_zeros(val, 1)} g"
    if mtype == "currency":
        return f"₹{round_exact(val, 2):,.2f}"
    return _strip_trailing_zeros(val, 2)


def _attr_or_key(obj: Any, name: str, default: Any = None) -> Any:
    if isinstance(obj, Mapping):
        return obj.get(name, default)
    return getattr(obj, name, default)


def resolve_single_unit_weight(
    food: Any,
    unit_map: Mapping[str, float] | None = None,
) -> float:
    """Resolve item's base single-unit serving weight (g/ml)."""
    default_unit = str(_attr_or_key(food, "default_unit", "100g") or "100g")
    hint_m = UNIT_HINT_RE.search(default_unit)
    if hint_m:
        parsed = float(hint_m.group(1))
        if parsed > 0:
            return parsed

    norm_map = {k.strip().lower(): float(v) for k, v in (unit_map or {}).items()}
    for key in ("serving", "piece", "scoop"):
        if key in norm_map and norm_map[key] > 0:
            return norm_map[key]
    if norm_map:
        first_val = next(iter(norm_map.values()))
        if first_val > 0:
            return first_val

    base_g = float(_attr_or_key(food, "base_gram_weight", 100.0) or 100.0)
    return base_g if base_g > 0 else 100.0


def _resolve_standard_unit_grams(
    norm_unit: str,
    food: Any,
    normalized_map: Mapping[str, float],
) -> float | None:
    if norm_unit in STANDARD_HOUSEHOLD_GRAMS:
        if norm_unit == "katori" and "bowl" in normalized_map:
            return normalized_map["bowl"]
        if norm_unit == "davara" and "tumbler" in normalized_map:
            return normalized_map["tumbler"]
        return STANDARD_HOUSEHOLD_GRAMS[norm_unit]

    single_w = resolve_single_unit_weight(food, normalized_map)
    if norm_unit in ("scoop", "scoops"):
        if 15.0 <= single_w <= 60.0:
            return single_w
        return 30.0
    if norm_unit in ("piece", "pieces", "count", "pcs"):
        return single_w if single_w > 0 else 100.0
    if norm_unit in ("serving", "servings", "standard", "standard_serving"):
        return single_w if single_w > 0 else 100.0
    return None


def calculate_food_macros(
    food: Any,
    qty: float,
    unit_key: str,
    unit_map: Mapping[str, float] | None = None,
    allow_standard_units: bool = False,
) -> dict[str, float]:
    """Scale food macros using universal g/kg/ml, food_units, or standard household multipliers.

    When allow_standard_units is False (default), raises ValueError on unmapped volume/portion units
    so strict reference-only validation continues to hold.
    """
    if qty <= 0:
        raise ValueError(f"Quantity must be > 0 (got {qty})")

    norm_unit = (unit_key or "g").strip().lower()
    normalized_map = {k.strip().lower(): float(v) for k, v in (unit_map or {}).items()}

    if norm_unit in ("g", "gram", "grams", "ml"):
        grams_per_unit = 1.0
    elif norm_unit in ("kg", "kilogram", "kilograms"):
        grams_per_unit = 1000.0
    elif norm_unit in normalized_map:
        grams_per_unit = normalized_map[norm_unit]
    else:
        std_grams = _resolve_standard_unit_grams(norm_unit, food, normalized_map) if allow_standard_units else None
        if std_grams is not None and std_grams > 0:
            grams_per_unit = std_grams
        else:
            food_name = _attr_or_key(food, "food_name", "unknown")
            raise ValueError(
                f"Unmapped unit '{unit_key}' for food '{food_name}'; "
                "volume/portion units must exist in food_units"
            )

    default_unit = str(_attr_or_key(food, "default_unit", "100g") or "100g")
    base_gram_weight = float(_attr_or_key(food, "base_gram_weight", 100.0) or 100.0)
    denom = 100.0 if BASE_100_RE.match(default_unit) else (base_gram_weight if base_gram_weight > 0 else 100.0)

    grams_resolved = float(qty) * grams_per_unit
    factor = grams_resolved / denom

    raw_kcal = float(_attr_or_key(food, "calories_kcal", 0.0) or 0.0) * factor
    raw_p = float(_attr_or_key(food, "protein_g", 0.0) or 0.0) * factor
    raw_c = float(_attr_or_key(food, "carbs_g", 0.0) or 0.0) * factor
    raw_f = float(_attr_or_key(food, "fat_g", 0.0) or 0.0) * factor

    return {
        "grams_resolved": round_exact(grams_resolved, 2),
        "raw_calories": raw_kcal,
        "raw_protein_g": raw_p,
        "raw_carbs_g": raw_c,
        "raw_fat_g": raw_f,
        "calories_kcal": round_exact(raw_kcal, 0),
        "protein_g": round_exact(raw_p, 1),
        "carbs_g": round_exact(raw_c, 1),
        "fat_g": round_exact(raw_f, 1),
    }


def aggregate_meal_totals(items: Iterable[Mapping[str, Any] | Any]) -> dict[str, float]:
    """Sum full-precision floats across items, rounding only once at the total boundary."""
    raw_kcal = 0.0
    raw_p = 0.0
    raw_c = 0.0
    raw_f = 0.0

    for item in items:
        raw_kcal += float(_attr_or_key(item, "raw_calories", _attr_or_key(item, "calories_kcal", 0.0)) or 0.0)
        raw_p += float(_attr_or_key(item, "raw_protein_g", _attr_or_key(item, "protein_g", 0.0)) or 0.0)
        raw_c += float(_attr_or_key(item, "raw_carbs_g", _attr_or_key(item, "carbs_g", 0.0)) or 0.0)
        raw_f += float(_attr_or_key(item, "raw_fat_g", _attr_or_key(item, "fat_g", 0.0)) or 0.0)

    return {
        "calories_kcal": round_exact(raw_kcal, 0),
        "protein_g": round_exact(raw_p, 1),
        "carbs_g": round_exact(raw_c, 1),
        "fat_g": round_exact(raw_f, 1),
    }


def calculate_weight_progress(
    entries: Iterable[Any],
    window_days: int = 28,
) -> dict[str, float | int | None]:
    """Compute weight progress & noise-resistant OLS weekly trend.

    Accepts (day_index_or_date, weight_kg) tuples or dicts/objects with (day_number/log_date, weight_kg).
    Ignores null or <= 0 weigh-ins.
    """
    valid_points: list[tuple[float, float]] = []
    base_date: date | None = None

    for idx, entry in enumerate(entries):
        if isinstance(entry, tuple):
            t_raw, w_raw = entry[0], entry[1]
        else:
            t_raw = _attr_or_key(entry, "day_number", _attr_or_key(entry, "log_date", idx + 1))
            w_raw = _attr_or_key(entry, "weight_kg", None)

        if w_raw is None:
            continue
        w = float(w_raw)
        if w <= 0.0:
            continue

        if isinstance(t_raw, date):
            if base_date is None:
                base_date = t_raw
            t = float((t_raw - base_date).days + 1)
        else:
            t = float(t_raw)
        valid_points.append((t, w))

    valid_points.sort(key=lambda pt: pt[0])

    if not valid_points:
        return {
            "tracked_days": 0,
            "starting_weight": None,
            "latest_weight": None,
            "net_progress": 0.0,
            "lifetime_avg_weekly": 0.0,
            "weekly_trend_ols": 0.0,
        }

    start_t, start_w = valid_points[0]
    latest_t, latest_w = valid_points[-1]
    net_progress = round_exact(latest_w - start_w, 2)

    elapsed_days = latest_t - start_t
    if elapsed_days < 7.0:
        lifetime_avg_weekly = 0.0
    else:
        lifetime_avg_weekly = round_exact(((latest_w - start_w) / elapsed_days) * 7.0, 2)

    subset = valid_points[-window_days:] if window_days > 0 else valid_points
    if len(subset) < 2:
        weekly_trend_ols = 0.0
    else:
        n = float(len(subset))
        t_mean = sum(pt[0] for pt in subset) / n
        w_mean = sum(pt[1] for pt in subset) / n
        num = sum((pt[0] - t_mean) * (pt[1] - w_mean) for pt in subset)
        den = sum((pt[0] - t_mean) ** 2 for pt in subset)
        if abs(den) < EPSILON:
            weekly_trend_ols = 0.0
        else:
            slope_daily = num / den
            weekly_trend_ols = round_exact(slope_daily * 7.0, 2)

    return {
        "tracked_days": len(valid_points),
        "starting_weight": round_exact(start_w, 1),
        "latest_weight": round_exact(latest_w, 1),
        "net_progress": net_progress,
        "lifetime_avg_weekly": lifetime_avg_weekly,
        "weekly_trend_ols": weekly_trend_ols,
    }


def calculate_nutrition_averages(
    daily_logs: Iterable[Any],
    window_days: int = 7,
) -> dict[str, float | int]:
    """Compute rolling averages excluding unlogged / 0-kcal days."""
    logged: list[tuple[float, float]] = []
    for log in daily_logs:
        cal = _attr_or_key(log, "cal_taken", _attr_or_key(log, "calories_kcal", None))
        prot = _attr_or_key(log, "protein_taken_g", _attr_or_key(log, "protein_g", 0.0))
        if cal is None:
            continue
        cal_f = float(cal)
        if cal_f <= 0.0:
            continue
        prot_f = float(prot or 0.0)
        logged.append((cal_f, prot_f))

    if not logged:
        return {"logged_days": 0, "avg_calories": 0, "avg_protein": 0.0}

    subset = logged[-window_days:] if window_days > 0 else logged
    n = float(len(subset))
    avg_cals = int(round_exact(sum(x[0] for x in subset) / n, 0))
    avg_prot = round_exact(sum(x[1] for x in subset) / n, 1)
    return {"logged_days": len(subset), "avg_calories": avg_cals, "avg_protein": avg_prot}


def estimate_1rm(weight: float, reps: int) -> float:
    """Epley 1RM formula rounded to 1 decimal place."""
    if weight <= 0.0 or reps <= 0:
        return 0.0
    if reps == 1:
        return round_exact(weight, 1)
    return round_exact(weight * (1.0 + (reps / 30.0)), 1)


def session_tonnage_kg(sets: Iterable[Any]) -> float:
    """Compute total session tonnage in KG using exact LBS->KG conversion."""
    total = 0.0
    for s in sets:
        if isinstance(s, tuple):
            w = float(s[0])
            r = int(s[1])
            unit = str(s[2] if len(s) > 2 else "KG").strip().upper()
        else:
            w = float(_attr_or_key(s, "weight_kg", _attr_or_key(s, "weight", 0.0)) or 0.0)
            r = int(_attr_or_key(s, "reps", 0) or 0)
            unit = str(_attr_or_key(s, "unit", _attr_or_key(s, "input_unit", "KG")) or "KG").strip().upper()
        if w <= 0.0 or r <= 0:
            continue
        w_kg = w * LBS_TO_KG if unit == "LBS" else w
        total += w_kg * r
    return round_exact(total, 2)


def evaluate_coach_command(
    current_1rm: float,
    prev_1rm: float | None,
    max_reps: int,
) -> str:
    """Evaluate progressive overload coach command matching specs/02_formulas.md C1."""
    if current_1rm <= 0.0:
        return "MAINTAIN 🛑"
    if prev_1rm is not None and prev_1rm > 0.0:
        return "UP WEIGHT 🚀" if current_1rm > prev_1rm else "MAINTAIN 🛑"
    return "UP WEIGHT 🚀" if max_reps >= 8 else "MAINTAIN 🛑"


@dataclass(frozen=True)
class ReadinessResult:
    score: float
    status: str
    deload_recommended: bool
    reason: str


def evaluate_readiness(
    sleep: float | None,
    soreness: int | None,
    rhr: int | None,
) -> dict[str, Any]:
    """Evaluate CNS readiness from sleep, soreness (1-10), and resting HR."""
    score = 100.0
    reasons: list[str] = []

    if sleep is not None:
        if sleep < 5.5:
            score -= 35.0
            reasons.append("Low sleep (<5.5h)")
        elif sleep < 6.5:
            score -= 18.0
            reasons.append("Sub-optimal sleep (<6.5h)")
        elif sleep >= 7.5:
            score += 5.0

    if soreness is not None:
        if soreness >= 8:
            score -= 35.0
            reasons.append("High soreness (>=8/10)")
        elif soreness >= 6:
            score -= 15.0
            reasons.append("Elevated soreness (>=6/10)")

    if rhr is not None:
        if rhr >= 75:
            score -= 20.0
            reasons.append("Elevated resting HR (>=75 bpm)")
        elif rhr >= 68:
            score -= 10.0
            reasons.append("Slightly elevated RHR")

    score = max(0.0, min(100.0, round_exact(score, 1)))
    if score < 50.0 or (soreness is not None and soreness >= 8 and sleep is not None and sleep < 6.0):
        status = "DELOAD_OVERRIDE"
        deload = True
    elif score < 75.0:
        status = "MODERATE"
        deload = False
    else:
        status = "OPTIMAL"
        deload = False

    return {
        "score": score,
        "status": status,
        "deload_recommended": deload,
        "reason": "; ".join(reasons) if reasons else "All recovery markers optimal",
    }


def calculate_budget_summary(
    entries: Iterable[Any],
    cap: float = 6000.0,
) -> dict[str, Any]:
    """Compute monthly budget utilization excluding Whey/Supplements from grocery cap."""
    total_spent = 0.0
    whey_spent = 0.0
    by_category: dict[str, float] = {}

    for e in entries:
        if isinstance(e, tuple):
            cat, amt = str(e[0]), float(e[1])
        else:
            cat = str(_attr_or_key(e, "category", "Misc (₹)"))
            amt = float(_attr_or_key(e, "amount_inr", _attr_or_key(e, "amount", 0.0)) or 0.0)
        if amt <= 0:
            continue
        total_spent += amt
        by_category[cat] = round_exact(by_category.get(cat, 0.0) + amt, 2)
        if "whey" in cat.lower():
            whey_spent += amt

    non_supp_spent = total_spent - whey_spent
    remaining = cap - non_supp_spent
    utilization_pct = (non_supp_spent / cap) * 100.0 if cap > 0 else 0.0

    if non_supp_spent <= 0.0 and total_spent <= 0.0:
        status = "UPCOMING"
    elif non_supp_spent <= cap:
        status = "ON TRACK"
    else:
        status = "OVER BUDGET"

    return {
        "cap_inr": round_exact(cap, 2),
        "total_spent_inr": round_exact(total_spent, 2),
        "non_supplement_spent_inr": round_exact(non_supp_spent, 2),
        "whey_spent_inr": round_exact(whey_spent, 2),
        "remaining_inr": round_exact(remaining, 2),
        "utilization_pct": round_exact(utilization_pct, 1),
        "status": status,
        "by_category": by_category,
    }


def calculate_body_metrics(
    weight_kg: float | None,
    navel_in: float | None,
    chest_in: float | None,
) -> dict[str, float | None]:
    """Compute V-Taper ratio and YMCA Est. Body Fat % (converting kg -> lbs properly)."""
    v_taper: float | None = None
    if chest_in and navel_in and chest_in > 0 and navel_in > 0:
        v_taper = round_exact(chest_in / navel_in, 2)

    bf_pct: float | None = None
    if weight_kg and navel_in and weight_kg > 0 and navel_in > 0:
        weight_lbs = weight_kg / LBS_TO_KG
        bf_ratio = (-98.42 + (4.15 * navel_in) - (0.082 * weight_lbs)) / weight_lbs
        bf_pct = round_exact(bf_ratio * 100.0, 1)

    return {"v_taper_ratio": v_taper, "body_fat_pct": bf_pct}


def calculate_bmr_tdee(
    weight_kg: float = 80.0,
    height_cm: float = 169.0,
    age_years: int = 23,
    gender: str = "male",
    activity_multiplier: float = 1.55,
) -> dict[str, Any]:
    """Compute Mifflin-St Jeor BMR, TDEE, and 3 macro strategy targets."""
    sex_offset = 5.0 if gender.strip().lower() != "female" else -161.0
    bmr = (10.0 * weight_kg) + (6.25 * height_cm) - (5.0 * age_years) + sex_offset
    tdee = bmr * activity_multiplier

    def _strategy(name: str, delta: float, p_mult: float) -> dict[str, Any]:
        kcal = max(1200, int(round_exact(tdee + delta, 0)))
        prot = int(round_exact(weight_kg * p_mult, 0))
        fat = int(round_exact((kcal * 0.25) / 9.0, 0))
        carbs = max(50, int(round_exact((kcal - (prot * 4.0) - (fat * 9.0)) / 4.0, 0)))
        return {
            "name": name,
            "kcal_delta": int(delta),
            "calories_kcal": kcal,
            "protein_g": prot,
            "carbs_g": carbs,
            "fat_g": fat,
        }

    return {
        "bmr_kcal": int(round_exact(bmr, 0)),
        "tdee_kcal": int(round_exact(tdee, 0)),
        "strategies": {
            "cutting": _strategy("Cutting Calories (-500 kcal)", -500.0, 2.0),
            "maintenance": _strategy("Maintenance Calories (TDEE)", 0.0, 1.8),
            "lean_bulk": _strategy("Lean Bulk Calories (+350 kcal)", 350.0, 1.8),
        },
    }

