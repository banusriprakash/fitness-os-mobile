"""Food search, offline catalog sync, custom food creation & DB integrity audit endpoints."""

from __future__ import annotations

from typing import Any

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlmodel import Session, select

from app.db import get_session
from app.models import Food, FoodSynonym, FoodUnit, SplitTemplate
from app.models.validators import audit_food_nutrition
from app.schemas import FoodCreate
from app.services.search_cache import build_search_engine, compute_sync_version_hash

router = APIRouter(prefix="/api/v1/foods", tags=["foods"])


@router.get("/search")
def search_foods(
    q: str = Query(default=""),
    state: str | None = Query(default=None),
    category: str | None = Query(default=None),
    sort_by: str = Query(default="relevance"),
    limit: int = Query(default=25, ge=1, le=100),
    session: Session = Depends(get_session),
) -> dict[str, Any]:
    engine = build_search_engine(session)
    res = engine.search(query=q, state=state, category=category, sort_by=sort_by, limit=limit)

    food_ids = [r["food"].food_id for r in res["results"]]
    units_by_food: dict[str, list[dict[str, Any]]] = {}
    if food_ids:
        units = session.exec(select(FoodUnit).where(FoodUnit.food_id.in_(food_ids))).all()
        for u in units:
            units_by_food.setdefault(u.food_id, []).append(u.model_dump())

    serialized = []
    for item in res["results"]:
        f = item["food"]
        serialized.append({
            "food": f.model_dump(),
            "units": units_by_food.get(f.food_id, []),
            "score": item["score"],
            "highlight_ranges": item["highlight_ranges"],
            "matched_via": item["matched_via"],
        })

    return {
        "query": q,
        "results": serialized,
        "did_you_mean": res["did_you_mean"],
        "fallback_all_categories": res["fallback_all_categories"],
        "total_matches": res["total_matches"],
    }


@router.get("/sync")
def sync_catalog(session: Session = Depends(get_session)) -> dict[str, Any]:
    foods = session.exec(select(Food).order_by(Food.food_id)).all()
    units = session.exec(select(FoodUnit).order_by(FoodUnit.food_id, FoodUnit.unit_key)).all()
    synonyms = session.exec(select(FoodSynonym).order_by(FoodSynonym.synonym_term)).all()
    templates = session.exec(
        select(SplitTemplate).order_by(SplitTemplate.template_id, SplitTemplate.day_order)
    ).all()

    return {
        "version_hash": compute_sync_version_hash(session),
        "foods": [f.model_dump() for f in foods],
        "food_units": [u.model_dump() for u in units],
        "food_synonyms": [s.model_dump() for s in synonyms],
        "split_templates": [t.model_dump() for t in templates],
    }


@router.post("", status_code=201)
def create_custom_food(
    payload: FoodCreate,
    session: Session = Depends(get_session),
) -> dict[str, Any]:
    dup = session.exec(select(Food).where(Food.food_name == payload.food_name)).first()
    if dup:
        raise HTTPException(status_code=409, detail=f"Food '{payload.food_name}' already exists")

    fid = payload.food_id
    if not fid:
        existing_count = len(session.exec(select(Food)).all())
        fid = f"CUSTOM_{existing_count + 1:04d}"

    food = Food(
        food_id=fid,
        food_name=payload.food_name,
        default_unit=payload.default_unit,
        carbs_g=payload.carbs_g,
        fat_g=payload.fat_g,
        protein_g=payload.protein_g,
        calories_kcal=payload.calories_kcal,
        base_gram_weight=payload.base_gram_weight,
        category_tag=payload.category_tag,
        prep_tag=payload.prep_tag,
        verification_status=payload.verification_status,
        state=payload.state,
        prep_method=payload.prep_method,
        fiber_100g=payload.fiber_100g,
        data_source=payload.data_source,
        is_zero_cal_mineral=payload.is_zero_cal_mineral,
    )
    session.add(food)
    session.commit()
    session.refresh(food)
    return {"food": food.model_dump()}


@router.get("/audit")
def audit_foods(session: Session = Depends(get_session)) -> dict[str, Any]:
    foods = session.exec(select(Food).order_by(Food.food_id)).all()
    violations = []
    for f in foods:
        ok, msg = audit_food_nutrition(
            food_name=f.food_name,
            carbs_g=f.carbs_g,
            fat_g=f.fat_g,
            protein_g=f.protein_g,
            calories_kcal=f.calories_kcal,
            base_gram_weight=f.base_gram_weight,
            fiber_100g=f.fiber_100g,
            is_zero_cal_mineral=f.is_zero_cal_mineral,
        )
        if not ok:
            violations.append({"food_id": f.food_id, "food_name": f.food_name, "issue": msg})

    return {
        "status": "ALL_PASSED" if not violations else "ISSUES_FOUND",
        "checked_count": len(foods),
        "violation_count": len(violations),
        "violations": violations,
    }
