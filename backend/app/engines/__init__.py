"""Pure, framework-independent domain engines for Continuous Fitness OS."""

from app.engines.calc_engine import (
    LBS_TO_KG,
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

__all__ = [
    "LBS_TO_KG",
    "round_exact",
    "format_metric",
    "calculate_food_macros",
    "aggregate_meal_totals",
    "calculate_weight_progress",
    "calculate_nutrition_averages",
    "estimate_1rm",
    "session_tonnage_kg",
    "evaluate_coach_command",
    "evaluate_readiness",
    "calculate_budget_summary",
    "calculate_body_metrics",
]
