"""Bootstrap & GlobalConfig endpoints."""

from __future__ import annotations

from datetime import date
from typing import Any

from fastapi import APIRouter, Depends, Query
from sqlmodel import Session, select

from app.db import get_session
from app.engines.calc_engine import aggregate_meal_totals, calculate_bmr_tdee
from app.engines.workout_engine import compute_plan_summary
from app.models import (
    DietMatrixItem,
    FoodUnit,
    GlobalConfig,
    NutritionLog,
    UserWorkoutDay,
    UserWorkoutExercise,
)
from app.schemas import ConfigUpdateRequest
from app.services.search_cache import (
    compute_dashboard_kpis,
    compute_sync_version_hash,
    get_config_map,
)

router = APIRouter(prefix="/api/v1", tags=["bootstrap"])


@router.get("/bootstrap")
def get_bootstrap(
    target_date: date | None = Query(default=None),
    session: Session = Depends(get_session),
) -> dict[str, Any]:
    ref_date = target_date or date.today()
    cfg = get_config_map(session)

    days = session.exec(select(UserWorkoutDay).order_by(UserWorkoutDay.day_order)).all()
    exercises = session.exec(
        select(UserWorkoutExercise).order_by(UserWorkoutExercise.day_id, UserWorkoutExercise.exercise_order)
    ).all()
    plan = compute_plan_summary(days, exercises)
    plan["exercises"] = [ex.model_dump() for ex in exercises]

    today_meals = session.exec(
        select(NutritionLog).where(NutritionLog.log_date == ref_date).order_by(NutritionLog.logged_at)
    ).all()
    meal_totals = aggregate_meal_totals(today_meals)

    kpis = compute_dashboard_kpis(session, ref_date=ref_date)
    latest_w = kpis["weight_progress"]["latest_weight"] or float(cfg.get("start_weight_kg", 80.0))
    bmr_tdee = calculate_bmr_tdee(
        weight_kg=float(latest_w),
        height_cm=float(cfg.get("height_cm", 169.0)),
        age_years=int(float(cfg.get("age_years", 23))),
        gender=cfg.get("gender", "male"),
        activity_multiplier=float(cfg.get("activity_multiplier", 1.55)),
    )
    diet_matrix = session.exec(select(DietMatrixItem).order_by(DietMatrixItem.item_order)).all()

    return {
        "config": cfg,
        "bmr_tdee": bmr_tdee,
        "workout_plan": plan,
        "diet_matrix": [d.model_dump() for d in diet_matrix],
        "today_meals": {
            "date": ref_date.isoformat(),
            "items": [m.model_dump(mode="json") for m in today_meals],
            "totals": meal_totals,
            "targets": {
                "calories_kcal": float(cfg.get("kcal_target", 2100)),
                "protein_g": float(cfg.get("protein_target_g", 130)),
                "carbs_g": float(cfg.get("carbs_target_g", 265)),
                "fat_g": float(cfg.get("fat_target_g", 58)),
                "soya_chunks_max_g": float(cfg.get("soya_chunks_max_g", 50)),
            },
        },
        "kpis": kpis,
        "food_sync_version_hash": compute_sync_version_hash(session),
    }


@router.put("/config")
def update_config(
    payload: ConfigUpdateRequest,
    session: Session = Depends(get_session),
) -> dict[str, Any]:
    existing = {c.setting_key: c for c in session.exec(select(GlobalConfig)).all()}
    for key, val in payload.settings.items():
        if key in existing:
            existing[key].setting_value = str(val)
        else:
            session.add(GlobalConfig(setting_key=key, setting_value=str(val)))
    session.commit()
    return {"config": get_config_map(session)}
