"""Shared helper services for computing food sync hash, search index, and config maps."""

from __future__ import annotations

import hashlib
import json
from datetime import date
from typing import Any

from sqlmodel import Session, select

from app.engines.calc_engine import (
    calculate_budget_summary,
    calculate_nutrition_averages,
    calculate_weight_progress,
    evaluate_readiness,
    round_exact,
)
from app.engines.search_engine import FoodSearchEngine
from app.models import (
    BudgetEntry,
    DailyLog,
    Food,
    FoodSynonym,
    FoodUnit,
    GlobalConfig,
    NutritionLog,
)


def get_config_map(session: Session) -> dict[str, str]:
    rows = session.exec(select(GlobalConfig)).all()
    return {r.setting_key: r.setting_value for r in rows}


def get_program_start_date(cfg: dict[str, str]) -> date:
    raw = cfg.get("program_start_date", "2026-12-12")
    try:
        return date.fromisoformat(raw[:10])
    except ValueError:
        return date(2026, 12, 12)


def compute_sync_version_hash(session: Session) -> str:
    foods = session.exec(select(Food).order_by(Food.food_id)).all()
    units = session.exec(select(FoodUnit).order_by(FoodUnit.food_id, FoodUnit.unit_key)).all()
    syns = session.exec(select(FoodSynonym).order_by(FoodSynonym.synonym_term)).all()
    payload = {
        "foods": len(foods),
        "last_food": foods[-1].food_id if foods else "",
        "units": len(units),
        "syns": len(syns),
    }
    raw = json.dumps(payload, sort_keys=True).encode("utf-8")
    return hashlib.sha256(raw).hexdigest()[:16]


def build_search_engine(session: Session) -> FoodSearchEngine:
    foods = session.exec(select(Food)).all()
    synonyms = session.exec(select(FoodSynonym)).all()
    history = session.exec(select(NutritionLog)).all()
    return FoodSearchEngine(foods=foods, synonyms=synonyms, nutrition_logs=history)


def sync_daily_nutrition_totals(session: Session, target_date: date) -> DailyLog:
    """Recompute DailyLog.protein_taken_g and DailyLog.cal_taken from NutritionLog rows."""
    cfg = get_config_map(session)
    start_dt = get_program_start_date(cfg)
    day_num = max(1, (target_date - start_dt).days + 1)

    dl = session.exec(select(DailyLog).where(DailyLog.log_date == target_date)).first()
    if dl is None:
        dl = DailyLog(
            day_number=day_num,
            log_date=target_date,
            protein_target_g=float(cfg.get("protein_target_g", 130)),
            cal_target=float(cfg.get("kcal_target", 2100)),
        )
        session.add(dl)

    logs = session.exec(select(NutritionLog).where(NutritionLog.log_date == target_date)).all()
    if not logs:
        dl.protein_taken_g = None
        dl.cal_taken = None
    else:
        dl.protein_taken_g = round_exact(sum(x.protein_g for x in logs), 1)
        dl.cal_taken = round_exact(sum(x.calories_kcal for x in logs), 0)
    session.flush()
    return dl


def compute_dashboard_kpis(session: Session, ref_date: date | None = None) -> dict[str, Any]:
    cfg = get_config_map(session)
    today = ref_date or date.today()
    start_dt = get_program_start_date(cfg)
    program_day = max(1, (today - start_dt).days + 1)

    daily_logs = session.exec(select(DailyLog).order_by(DailyLog.log_date)).all()
    weight_stats = calculate_weight_progress(daily_logs, window_days=28)
    nutrition_avgs = calculate_nutrition_averages(daily_logs, window_days=7)

    today_dl = next((d for d in daily_logs if d.log_date == today), None)
    readiness = evaluate_readiness(
        sleep=today_dl.sleep_hrs if today_dl else None,
        soreness=today_dl.soreness if today_dl else None,
        rhr=today_dl.resting_hr if today_dl else None,
    )

    month_key = today.strftime("%Y-%m")
    month_budget_rows = session.exec(
        select(BudgetEntry).where(BudgetEntry.month_key == month_key)
    ).all()
    cap = float(cfg.get("monthly_grocery_cap_inr", 6000.0))
    budget_summary = calculate_budget_summary(month_budget_rows, cap=cap)

    return {
        "program_day": program_day,
        "reference_date": today.isoformat(),
        "weight_progress": weight_stats,
        "nutrition_7d_avg": nutrition_avgs,
        "readiness": readiness,
        "budget_month": month_summary_with_key(month_key, budget_summary),
    }


def month_summary_with_key(month_key: str, summary: dict[str, Any]) -> dict[str, Any]:
    out = dict(summary)
    out["month_key"] = month_key
    return out
