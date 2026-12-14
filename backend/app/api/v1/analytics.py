"""Daily logs, analytics overview/trends, body measurements, and budget endpoints."""

from __future__ import annotations

from datetime import date
from typing import Any

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlmodel import Session, select

from app.db import get_session
from app.engines.calc_engine import (
    calculate_body_metrics,
    calculate_budget_summary,
    evaluate_readiness,
    round_exact,
)
from app.models import BodyMeasurement, BudgetEntry, DailyLog
from app.schemas import BodyMeasurementCreate, BudgetEntryCreate, DailyLogUpsert
from app.services.search_cache import (
    compute_dashboard_kpis,
    get_config_map,
    get_program_start_date,
)

router = APIRouter(prefix="/api/v1", tags=["analytics"])


@router.get("/daily-logs")
def list_daily_logs(
    start_date: date | None = Query(default=None),
    end_date: date | None = Query(default=None),
    logged_only: bool = Query(default=False),
    session: Session = Depends(get_session),
) -> dict[str, Any]:
    stmt = select(DailyLog).order_by(DailyLog.log_date)
    if start_date:
        stmt = stmt.where(DailyLog.log_date >= start_date)
    if end_date:
        stmt = stmt.where(DailyLog.log_date <= end_date)
    rows = session.exec(stmt).all()
    if logged_only:
        rows = [
            r for r in rows
            if r.weight_kg is not None or r.cal_taken is not None or r.sleep_hrs is not None or r.steps is not None
        ]
    return {"items": [r.model_dump(mode="json") for r in rows]}


@router.post("/daily-logs")
def upsert_daily_log(
    payload: DailyLogUpsert,
    session: Session = Depends(get_session),
) -> dict[str, Any]:
    cfg = get_config_map(session)
    start_dt = get_program_start_date(cfg)
    day_num = max(1, (payload.log_date - start_dt).days + 1)

    readiness = evaluate_readiness(payload.sleep_hrs, payload.soreness, payload.resting_hr)

    dl = session.exec(select(DailyLog).where(DailyLog.log_date == payload.log_date)).first()
    if dl is None:
        dl = DailyLog(
            day_number=day_num,
            log_date=payload.log_date,
            protein_target_g=float(cfg.get("protein_target_g", 130)),
            cal_target=float(cfg.get("kcal_target", 2100)),
        )
        session.add(dl)

    if payload.weight_kg is not None:
        dl.weight_kg = payload.weight_kg
    if payload.steps is not None:
        dl.steps = payload.steps
    if payload.workout_status is not None:
        dl.workout_status = payload.workout_status.value
    if payload.sleep_hrs is not None:
        dl.sleep_hrs = payload.sleep_hrs
    if payload.water_l is not None:
        dl.water_l = payload.water_l
    if payload.soreness is not None:
        dl.soreness = payload.soreness
    if payload.digestion is not None:
        dl.digestion = payload.digestion.value
    if payload.resting_hr is not None:
        dl.resting_hr = payload.resting_hr
    if payload.notes is not None:
        dl.notes = payload.notes

    dl.readiness_score = readiness["score"]
    dl.ai_action = readiness["status"]

    session.commit()
    session.refresh(dl)

    return {
        "daily_log": dl.model_dump(mode="json"),
        "readiness": readiness,
        "kpis": compute_dashboard_kpis(session, ref_date=payload.log_date),
    }


@router.get("/analytics/overview")
def get_analytics_overview(
    ref_date: date | None = Query(default=None),
    session: Session = Depends(get_session),
) -> dict[str, Any]:
    return compute_dashboard_kpis(session, ref_date=ref_date)


@router.get("/analytics/weekly-trends")
def get_weekly_trends(session: Session = Depends(get_session)) -> dict[str, Any]:
    logs = session.exec(select(DailyLog).order_by(DailyLog.day_number)).all()
    weeks: dict[int, list[DailyLog]] = {}
    for row in logs:
        wk = ((row.day_number - 1) // 7) + 1
        weeks.setdefault(wk, []).append(row)

    rollups = []
    prev_avg_w: float | None = None
    for wk in sorted(weeks):
        items = weeks[wk]
        weights = [x.weight_kg for x in items if x.weight_kg is not None and x.weight_kg > 0]
        sleeps = [x.sleep_hrs for x in items if x.sleep_hrs is not None and x.sleep_hrs > 0]
        sorenesses = [x.soreness for x in items if x.soreness is not None]
        cals = [x.cal_taken for x in items if x.cal_taken is not None and x.cal_taken > 0]
        prots = [x.protein_taken_g for x in items if x.protein_taken_g is not None and x.protein_taken_g > 0]
        workouts_done = sum(1 for x in items if x.workout_status == "Completed")

        avg_w = round_exact(sum(weights) / len(weights), 2) if weights else None
        delta = round_exact(avg_w - prev_avg_w, 2) if (avg_w is not None and prev_avg_w is not None) else None
        if avg_w is not None:
            prev_avg_w = avg_w

        if avg_w is not None or workouts_done > 0 or sleeps or cals:
            rollups.append({
                "week": wk,
                "start_date": items[0].log_date.isoformat(),
                "avg_weight_kg": avg_w,
                "weight_delta_kg": delta,
                "workouts_done": workouts_done,
                "avg_sleep_hrs": round_exact(sum(sleeps) / len(sleeps), 2) if sleeps else None,
                "avg_soreness": round_exact(sum(sorenesses) / len(sorenesses), 1) if sorenesses else None,
                "avg_calories": round_exact(sum(cals) / len(cals), 0) if cals else None,
                "avg_protein_g": round_exact(sum(prots) / len(prots), 1) if prots else None,
            })

    weight_series = [
        {
            "day_number": x.day_number,
            "date": x.log_date.isoformat(),
            "weight_kg": x.weight_kg,
            "cal_taken": x.cal_taken,
            "protein_taken_g": x.protein_taken_g,
        }
        for x in logs
        if x.weight_kg is not None or (x.cal_taken is not None and x.cal_taken > 0)
    ]

    return {"weekly_rollups": rollups, "daily_series": weight_series}


@router.get("/body-measurements")
def list_body_measurements(session: Session = Depends(get_session)) -> dict[str, Any]:
    rows = session.exec(select(BodyMeasurement).order_by(BodyMeasurement.measured_date)).all()
    items = []
    baseline = next(
        (r for r in rows if any(v is not None for v in (r.navel_in, r.chest_in, r.right_bicep_in, r.right_thigh_in))),
        None,
    )
    for r in rows:
        metrics = calculate_body_metrics(r.weight_kg, r.navel_in, r.chest_in)
        items.append({
            **r.model_dump(mode="json"),
            **metrics,
            "navel_delta_in": round_exact(r.navel_in - baseline.navel_in, 2)
            if (baseline and baseline.navel_in and r.navel_in)
            else None,
        })
    return {"items": items}


@router.post("/body-measurements", status_code=201)
def upsert_body_measurement(
    payload: BodyMeasurementCreate,
    session: Session = Depends(get_session),
) -> dict[str, Any]:
    cfg = get_config_map(session)
    start_dt = get_program_start_date(cfg)
    wk = payload.week_number if payload.week_number is not None else max(0, (payload.measured_date - start_dt).days // 7)

    # Pull latest weight on/before measured_date if omitted
    w_kg = payload.weight_kg
    if w_kg is None:
        dl = session.exec(select(DailyLog).where(DailyLog.log_date == payload.measured_date)).first()
        if dl and dl.weight_kg:
            w_kg = dl.weight_kg

    existing = session.exec(
        select(BodyMeasurement).where(BodyMeasurement.measured_date == payload.measured_date)
    ).first()
    if existing:
        bm = existing
        bm.week_number = wk
        bm.weight_kg = w_kg
        bm.navel_in = payload.navel_in
        bm.chest_in = payload.chest_in
        bm.right_bicep_in = payload.right_bicep_in
        bm.right_thigh_in = payload.right_thigh_in
    else:
        bm = BodyMeasurement(
            week_number=wk,
            measured_date=payload.measured_date,
            weight_kg=w_kg,
            navel_in=payload.navel_in,
            chest_in=payload.chest_in,
            right_bicep_in=payload.right_bicep_in,
            right_thigh_in=payload.right_thigh_in,
        )
        session.add(bm)

    session.commit()
    session.refresh(bm)
    metrics = calculate_body_metrics(bm.weight_kg, bm.navel_in, bm.chest_in)
    return {"measurement": {**bm.model_dump(mode="json"), **metrics}}


@router.delete("/body-measurements/{measurement_id}")
def delete_body_measurement(
    measurement_id: int,
    session: Session = Depends(get_session),
) -> dict[str, Any]:
    bm = session.get(BodyMeasurement, measurement_id)
    if not bm:
        raise HTTPException(status_code=404, detail=f"BodyMeasurement {measurement_id} not found")
    session.delete(bm)
    session.commit()
    return {"deleted_id": measurement_id}


@router.get("/budget/entries")
def list_budget_entries(
    month_key: str | None = Query(default=None),
    session: Session = Depends(get_session),
) -> dict[str, Any]:
    cfg = get_config_map(session)
    cap = float(cfg.get("monthly_grocery_cap_inr", 6000.0))
    target_month = month_key or date.today().strftime("%Y-%m")

    entries = session.exec(
        select(BudgetEntry).where(BudgetEntry.month_key == target_month).order_by(BudgetEntry.entry_date.desc())
    ).all()
    summary = calculate_budget_summary(entries, cap=cap)
    summary["month_key"] = target_month
    return {
        "entries": [e.model_dump(mode="json") for e in entries],
        "summary": summary,
    }


@router.post("/budget/entries", status_code=201)
def create_budget_entry(
    payload: BudgetEntryCreate,
    session: Session = Depends(get_session),
) -> dict[str, Any]:
    cfg = get_config_map(session)
    start_dt = get_program_start_date(cfg)
    cap = float(cfg.get("monthly_grocery_cap_inr", 6000.0))

    if payload.client_entry_id:
        existing = session.exec(
            select(BudgetEntry).where(BudgetEntry.client_entry_id == payload.client_entry_id)
        ).first()
        if existing:
            entries = session.exec(
                select(BudgetEntry).where(BudgetEntry.month_key == existing.month_key)
            ).all()
            summary = calculate_budget_summary(entries, cap=cap)
            summary["month_key"] = existing.month_key
            return {"entry": existing.model_dump(mode="json"), "summary": summary}

    week_num = max(1, ((payload.entry_date - start_dt).days // 7) + 1)
    month_key = payload.entry_date.strftime("%Y-%m")

    entry = BudgetEntry(
        client_entry_id=payload.client_entry_id,
        week_number=week_num,
        entry_date=payload.entry_date,
        month_key=month_key,
        category=payload.category.value,
        amount_inr=round_exact(payload.amount_inr, 2),
        note=payload.note,
    )
    session.add(entry)
    session.commit()
    session.refresh(entry)

    month_entries = session.exec(
        select(BudgetEntry).where(BudgetEntry.month_key == month_key)
    ).all()
    summary = calculate_budget_summary(month_entries, cap=cap)
    summary["month_key"] = month_key
    return {"entry": entry.model_dump(mode="json"), "summary": summary}


@router.delete("/budget/entries/{entry_id}")
def delete_budget_entry(
    entry_id: int,
    session: Session = Depends(get_session),
) -> dict[str, Any]:
    entry = session.get(BudgetEntry, entry_id)
    if not entry:
        raise HTTPException(status_code=404, detail=f"BudgetEntry {entry_id} not found")
    month_key = entry.month_key
    session.delete(entry)
    session.commit()

    cfg = get_config_map(session)
    cap = float(cfg.get("monthly_grocery_cap_inr", 6000.0))
    month_entries = session.exec(
        select(BudgetEntry).where(BudgetEntry.month_key == month_key)
    ).all()
    summary = calculate_budget_summary(month_entries, cap=cap)
    summary["month_key"] = month_key
    return {"deleted_id": entry_id, "summary": summary}


@router.get("/budget/weekly-ledger")
def get_weekly_budget_ledger(session: Session = Depends(get_session)) -> dict[str, Any]:
    """52-week financial & Protein ROI ledger matching specs/02_formulas.md E1."""
    cfg = get_config_map(session)
    start_dt = get_program_start_date(cfg)
    cap = float(cfg.get("monthly_grocery_cap_inr", 6000.0))

    entries = session.exec(select(BudgetEntry)).all()
    daily_logs = session.exec(select(DailyLog).order_by(DailyLog.day_number)).all()

    weekly_protein: dict[int, float] = {}
    for dl in daily_logs:
        wk = ((dl.day_number - 1) // 7) + 1
        if dl.protein_taken_g and dl.protein_taken_g > 0:
            weekly_protein[wk] = weekly_protein.get(wk, 0.0) + dl.protein_taken_g

    by_week: dict[int, list[BudgetEntry]] = {}
    for e in entries:
        by_week.setdefault(e.week_number, []).append(e)

    rows = []
    running_rem = cap
    prev_month = None
    for wk in range(1, 53):
        anchor = date.fromordinal(start_dt.toordinal() + (wk - 1) * 7)
        month_key = anchor.strftime("%Y-%m")
        if prev_month != month_key:
            running_rem = cap
            prev_month = month_key

        wk_entries = by_week.get(wk, [])
        cats = {
            "chicken": sum(e.amount_inr for e in wk_entries if "chicken" in e.category.lower()),
            "eggs": sum(e.amount_inr for e in wk_entries if "egg" in e.category.lower()),
            "oats_rice": sum(e.amount_inr for e in wk_entries if "oats" in e.category.lower()),
            "whey": sum(e.amount_inr for e in wk_entries if "whey" in e.category.lower()),
            "misc": sum(e.amount_inr for e in wk_entries if "misc" in e.category.lower()),
        }
        total = sum(cats.values())
        running_rem = round_exact(running_rem + cats["whey"] - total, 2)
        prot_g = weekly_protein.get(wk, 0.0)
        prot_roi = round_exact((total / prot_g) * 100.0, 2) if (total > 0 and prot_g > 0) else None
        rows.append({
            "week_number": wk,
            "anchor_date": anchor.isoformat(),
            "month_key": month_key,
            "chicken_inr": round_exact(cats["chicken"], 2),
            "eggs_inr": round_exact(cats["eggs"], 2),
            "oats_rice_inr": round_exact(cats["oats_rice"], 2),
            "whey_inr": round_exact(cats["whey"], 2),
            "misc_inr": round_exact(cats["misc"], 2),
            "total_spent_inr": round_exact(total, 2),
            "monthly_remaining_inr": running_rem,
            "daily_food_cost_inr": round_exact(total / 7.0, 2) if total > 0 else 0.0,
            "protein_cost_per_100g_inr": prot_roi,
        })

    return {"weeks": rows, "monthly_cap_inr": cap}

