"""Nutrition logging endpoints with server-side CalcEngine recomputation."""

from __future__ import annotations

from datetime import date, datetime, timezone
from typing import Any

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlmodel import Session, select

from app.db import get_session
from app.engines.calc_engine import aggregate_meal_totals, calculate_food_macros, round_exact
from app.models import DailyLog, DietMatrixItem, Food, FoodUnit, MealChecklistDay, NutritionLog
from app.schemas import NutritionLogCreate
from pydantic import BaseModel
from app.services.search_cache import get_config_map, sync_daily_nutrition_totals

router = APIRouter(prefix="/api/v1/nutrition", tags=["nutrition"])


def _daily_summary_response(session: Session, target_date: date) -> dict[str, Any]:
    cfg = get_config_map(session)
    logs = session.exec(
        select(NutritionLog).where(NutritionLog.log_date == target_date).order_by(NutritionLog.logged_at)
    ).all()
    totals = aggregate_meal_totals(logs)

    soya_cap = float(cfg.get("soya_chunks_max_g", 50))
    soya_grams = sum(x.grams_resolved for x in logs if "soya" in x.food_name.lower() and "chunk" in x.food_name.lower())

    return {
        "date": target_date.isoformat(),
        "items": [x.model_dump(mode="json") for x in logs],
        "totals": totals,
        "targets": {
            "calories_kcal": float(cfg.get("kcal_target", 2100)),
            "protein_g": float(cfg.get("protein_target_g", 130)),
            "carbs_g": float(cfg.get("carbs_target_g", 265)),
            "fat_g": float(cfg.get("fat_target_g", 58)),
            "soya_chunks_max_g": soya_cap,
        },
        "soya_chunks_grams_today": round_exact(soya_grams, 1),
        "soya_cap_exceeded": soya_grams > soya_cap,
    }


@router.get("/logs")
def get_nutrition_logs(
    log_date: date | None = Query(default=None),
    session: Session = Depends(get_session),
) -> dict[str, Any]:
    target = log_date or date.today()
    return _daily_summary_response(session, target)


@router.post("/logs", status_code=201)
def create_nutrition_log(
    payload: NutritionLogCreate,
    session: Session = Depends(get_session),
) -> dict[str, Any]:
    if payload.client_entry_id:
        existing = session.exec(
            select(NutritionLog).where(NutritionLog.client_entry_id == payload.client_entry_id)
        ).first()
        if existing:
            summary = _daily_summary_response(session, existing.log_date)
            return {"entry": existing.model_dump(mode="json"), "daily_summary": summary}

    food = session.exec(select(Food).where(Food.food_id == payload.food_id)).first()
    if not food:
        raise HTTPException(status_code=404, detail=f"Food '{payload.food_id}' not found")

    units = session.exec(select(FoodUnit).where(FoodUnit.food_id == food.food_id)).all()
    unit_map = {u.unit_key.lower(): u.grams_per_unit for u in units}

    try:
        scaled = calculate_food_macros(
            food,
            payload.quantity,
            payload.unit_key,
            unit_map,
            allow_standard_units=True,
        )
    except ValueError as exc:
        raise HTTPException(status_code=422, detail=str(exc)) from exc

    logged_ts = payload.logged_at or datetime.now(timezone.utc)
    if logged_ts.tzinfo is None:
        logged_ts = logged_ts.replace(tzinfo=timezone.utc)

    entry = NutritionLog(
        client_entry_id=payload.client_entry_id,
        logged_at=logged_ts,
        log_date=payload.log_date,
        slot=payload.slot,
        food_id=food.food_id,
        food_name=food.food_name,
        quantity=payload.quantity,
        unit_key=payload.unit_key.strip().lower(),
        grams_resolved=scaled["grams_resolved"],
        protein_g=scaled["protein_g"],
        carbs_g=scaled["carbs_g"],
        fat_g=scaled["fat_g"],
        calories_kcal=scaled["calories_kcal"],
    )
    session.add(entry)
    session.flush()
    sync_daily_nutrition_totals(session, payload.log_date)
    session.commit()
    session.refresh(entry)

    return {
        "entry": entry.model_dump(mode="json"),
        "daily_summary": _daily_summary_response(session, payload.log_date),
    }


@router.delete("/logs/{log_id}")
def delete_nutrition_log(
    log_id: int,
    session: Session = Depends(get_session),
) -> dict[str, Any]:
    entry = session.get(NutritionLog, log_id)
    if not entry:
        raise HTTPException(status_code=404, detail=f"NutritionLog {log_id} not found")
    target_date = entry.log_date
    session.delete(entry)
    session.flush()
    sync_daily_nutrition_totals(session, target_date)
    session.commit()
    return {"deleted_id": log_id, "daily_summary": _daily_summary_response(session, target_date)}


class ChecklistUpdate(BaseModel):
    pre_workout: bool | None = None
    breakfast: bool | None = None
    lunch: bool | None = None
    snack: bool | None = None
    dinner: bool | None = None


class DietMatrixIn(BaseModel):
    meal_slot: str
    food_name: str
    quantity_label: str = "100g"
    prep_type: str = "Raw"
    protein_g: float = 0.0
    calories_kcal: float = 0.0
    swap_idea: str | None = None


@router.get("/checklist")
def list_meal_checklist(session: Session = Depends(get_session)) -> dict[str, Any]:
    rows = session.exec(select(MealChecklistDay).order_by(MealChecklistDay.day_number)).all()
    daily_by_day = {d.day_number: d for d in session.exec(select(DailyLog)).all()}
    items = []
    for r in rows:
        dl = daily_by_day.get(r.day_number)
        items.append({
            **r.model_dump(),
            "log_date": dl.log_date.isoformat() if dl else None,
            "total_protein_g": dl.protein_taken_g if dl and dl.protein_taken_g else 0.0,
            "total_calories_kcal": dl.cal_taken if dl and dl.cal_taken else 0.0,
        })
    return {"items": items}


@router.put("/checklist/{day_number}")
def update_meal_checklist(
    day_number: int,
    payload: ChecklistUpdate,
    session: Session = Depends(get_session),
) -> dict[str, Any]:
    row = session.exec(select(MealChecklistDay).where(MealChecklistDay.day_number == day_number)).first()
    if row is None:
        row = MealChecklistDay(day_number=day_number)
        session.add(row)
    for fld in ("pre_workout", "breakfast", "lunch", "snack", "dinner"):
        val = getattr(payload, fld)
        if val is not None:
            setattr(row, fld, val)
    session.commit()
    session.refresh(row)
    return {"item": row.model_dump()}


@router.post("/checklist/{day_number}/auto-fill")
def auto_fill_meal_checklist(
    day_number: int,
    session: Session = Depends(get_session),
) -> dict[str, Any]:
    dl = session.exec(select(DailyLog).where(DailyLog.day_number == day_number)).first()
    if not dl:
        raise HTTPException(status_code=404, detail=f"Day {day_number} not found")
    logs = session.exec(select(NutritionLog).where(NutritionLog.log_date == dl.log_date)).all()
    slots = {x.slot.lower() for x in logs}
    row = session.exec(select(MealChecklistDay).where(MealChecklistDay.day_number == day_number)).first()
    if row is None:
        row = MealChecklistDay(day_number=day_number)
        session.add(row)
    row.pre_workout = any(s.startswith("pre") for s in slots) or row.pre_workout
    row.breakfast = "breakfast" in slots or row.breakfast
    row.lunch = "lunch" in slots or row.lunch
    row.snack = any(s.startswith("snack") for s in slots) or row.snack
    row.dinner = "dinner" in slots or row.dinner
    session.commit()
    session.refresh(row)
    return {"item": row.model_dump()}


@router.get("/diet-matrix")
def list_diet_matrix(session: Session = Depends(get_session)) -> dict[str, Any]:
    rows = session.exec(select(DietMatrixItem).order_by(DietMatrixItem.item_order, DietMatrixItem.id)).all()
    return {"items": [r.model_dump() for r in rows]}


@router.post("/diet-matrix", status_code=201)
def create_diet_matrix_item(
    payload: DietMatrixIn,
    session: Session = Depends(get_session),
) -> dict[str, Any]:
    count = len(session.exec(select(DietMatrixItem)).all())
    item = DietMatrixItem(
        item_order=count + 1,
        meal_slot=payload.meal_slot,
        food_name=payload.food_name,
        quantity_label=payload.quantity_label,
        prep_type=payload.prep_type,
        protein_g=payload.protein_g,
        calories_kcal=payload.calories_kcal,
        swap_idea=payload.swap_idea,
    )
    session.add(item)
    session.commit()
    session.refresh(item)
    return {"item": item.model_dump()}


@router.put("/diet-matrix/{item_id}")
def update_diet_matrix_item(
    item_id: int,
    payload: DietMatrixIn,
    session: Session = Depends(get_session),
) -> dict[str, Any]:
    item = session.get(DietMatrixItem, item_id)
    if not item:
        raise HTTPException(status_code=404, detail=f"DietMatrixItem {item_id} not found")
    item.meal_slot = payload.meal_slot
    item.food_name = payload.food_name
    item.quantity_label = payload.quantity_label
    item.prep_type = payload.prep_type
    item.protein_g = payload.protein_g
    item.calories_kcal = payload.calories_kcal
    item.swap_idea = payload.swap_idea
    session.commit()
    session.refresh(item)
    return {"item": item.model_dump()}


@router.delete("/diet-matrix/{item_id}")
def delete_diet_matrix_item(
    item_id: int,
    session: Session = Depends(get_session),
) -> dict[str, Any]:
    item = session.get(DietMatrixItem, item_id)
    if not item:
        raise HTTPException(status_code=404, detail=f"DietMatrixItem {item_id} not found")
    session.delete(item)
    session.commit()
    return {"deleted_id": item_id}
