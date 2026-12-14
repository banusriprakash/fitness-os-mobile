"""Shared Pydantic v2 validation helpers from specs/02_formulas.md and specs/03_validations.md."""

from __future__ import annotations

import re

MINERAL_EXEMPT_RE = re.compile(
    r"salt|water|namak|zero sugar|diet|sugarfree|black \(zero",
    re.IGNORECASE,
)

REP_RANGE_RE = re.compile(r"^\d+(-\d+)?$")

MONTH_MAP = {
    "jan": "1", "feb": "2", "mar": "3", "apr": "4",
    "may": "5", "jun": "6", "jul": "7", "aug": "8",
    "sep": "9", "oct": "10", "nov": "11", "dec": "12",
}


def recover_rep_range(raw: str) -> str:
    """Recover rep ranges like '6-8' if Excel/Sheets coerced them to dates."""
    val = raw.strip()
    if REP_RANGE_RE.fullmatch(val):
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
    raise ValueError(f"Invalid rep range format '{raw}'; expected e.g. '6-8' or '10'")


def audit_food_nutrition(
    food_name: str,
    carbs_g: float,
    fat_g: float,
    protein_g: float,
    calories_kcal: float,
    base_gram_weight: float = 100.0,
    fiber_100g: float | None = None,
    is_zero_cal_mineral: bool = False,
) -> tuple[bool, str]:
    """Validate physical mass conservation & Atwater energy consistency.

    Returns (passed, message).
    """
    if base_gram_weight <= 0:
        return False, f"Invalid base_gram_weight={base_gram_weight} <= 0"

    # Normalize to per-100g equivalent if base_gram_weight != 100
    scale = 100.0 / base_gram_weight if base_gram_weight != 100.0 else 1.0
    c_100 = carbs_g * scale
    f_100 = fat_g * scale
    p_100 = protein_g * scale
    kcal_100 = calories_kcal * scale

    macro_sum_raw = carbs_g + fat_g + protein_g
    macro_sum_100 = c_100 + f_100 + p_100

    # 1. Physical Mass Conservation: P + C + F <= 100.5 g per 100g (unless mineral exempt)
    if not is_zero_cal_mineral and macro_sum_100 > 100.5 and macro_sum_raw > 100.5:
        return False, f"Failed physical bounds (Sum={round(macro_sum_100, 1)}g > 100.5g)"

    is_zero_cal = (macro_sum_raw == 0.0 and calories_kcal == 0.0)
    mineral_exempt = is_zero_cal_mineral or bool(MINERAL_EXEMPT_RE.search(food_name))

    # 2. Zero-Calorie Mineral Exemption
    if is_zero_cal:
        if not mineral_exempt:
            return False, "Zero macro/cal without mineral exemption"
        return True, "PASSED"

    # 3. Atwater Energy Tolerance (with optional fiber adjustment: fiber ~2 kcal/g vs 4 kcal/g)
    expected_std = (4.0 * carbs_g) + (9.0 * fat_g) + (4.0 * protein_g)
    tol_std = max(45.0, expected_std * 0.35)
    if abs(calories_kcal - expected_std) <= tol_std:
        return True, "PASSED"

    if fiber_100g is not None and fiber_100g > 0:
        eff_fiber = min(fiber_100g / scale, carbs_g)
        expected_fiber_adj = (4.0 * (carbs_g - eff_fiber)) + (2.0 * eff_fiber) + (9.0 * fat_g) + (4.0 * protein_g)
        tol_fib = max(45.0, expected_fiber_adj * 0.35)
        if abs(calories_kcal - expected_fiber_adj) <= tol_fib:
            return True, "PASSED"

    return (
        False,
        f"Atwater energy mismatch (Reported={round(calories_kcal, 1)}, Expected={round(expected_std, 0)})",
    )
