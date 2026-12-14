"""Workout plan CRUD, split switching, session logging, and Strength PR endpoints."""

from __future__ import annotations

from datetime import date
from typing import Any

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlmodel import Session, select

from app.db import get_session
from app.engines.calc_engine import (
    LBS_TO_KG,
    estimate_1rm,
    evaluate_coach_command,
    round_exact,
    session_tonnage_kg,
)
from app.engines.workout_engine import apply_split_template, compute_plan_summary, generate_exercises_for_split
from app.models import (
    DailyLog,
    SplitTemplate,
    StrengthBenchmark,
    UserWorkoutDay,
    UserWorkoutExercise,
    WorkoutLog,
    WorkoutLogSet,
)
from app.models.enums import LoadUnit, WorkoutStatus
from app.schemas import ApplySplitRequest, WorkoutLogCreate, WorkoutPlanUpdate
from app.services.search_cache import get_config_map, get_program_start_date

router = APIRouter(prefix="/api/v1", tags=["workouts"])


def _build_plan_payload(session: Session) -> dict[str, Any]:
    days = session.exec(select(UserWorkoutDay).order_by(UserWorkoutDay.day_order)).all()
    exercises = session.exec(
        select(UserWorkoutExercise).order_by(UserWorkoutExercise.day_id, UserWorkoutExercise.exercise_order)
    ).all()
    summary = compute_plan_summary(days, exercises)
    summary["exercises"] = [ex.model_dump() for ex in exercises]
    return summary


@router.get("/workout-plan")
def get_workout_plan(session: Session = Depends(get_session)) -> dict[str, Any]:
    return _build_plan_payload(session)


@router.put("/workout-plan")
def update_workout_plan(
    payload: WorkoutPlanUpdate,
    session: Session = Depends(get_session),
) -> dict[str, Any]:
    # Replace days & exercises atomically while preserving valid relational links
    day_ids = {d.day_id for d in payload.days}
    for ex in payload.exercises:
        if ex.day_id not in day_ids:
            raise HTTPException(status_code=422, detail=f"Exercise '{ex.exercise_id}' references unknown day_id '{ex.day_id}'")

    for old_ex in session.exec(select(UserWorkoutExercise)).all():
        session.delete(old_ex)
    session.flush()
    for old_day in session.exec(select(UserWorkoutDay)).all():
        session.delete(old_day)
    session.flush()

    for d in payload.days:
        session.add(UserWorkoutDay(
            day_id=d.day_id,
            plan_status="PLAN_INIT",
            template_id=d.template_id,
            day_order=d.day_order,
            day_label=d.day_label,
            day_type=d.day_type.value,
            muscle_groups_csv=d.muscle_groups_csv,
        ))
    session.flush()

    for ex in payload.exercises:
        session.add(UserWorkoutExercise(
            exercise_id=ex.exercise_id,
            day_id=ex.day_id,
            exercise_order=ex.exercise_order,
            exercise_name=ex.exercise_name,
            primary_muscle=ex.primary_muscle,
            secondary_muscle=ex.secondary_muscle,
            target_sets=ex.target_sets,
            target_reps=ex.target_reps,
            target_load_lbs=ex.target_load_lbs,
            intensity_type=ex.intensity_type.value,
            intensity_target=ex.intensity_target,
            load_unit=ex.load_unit.value,
        ))
    session.commit()
    return _build_plan_payload(session)


@router.post("/workout-plan/apply-split")
def apply_split(
    payload: ApplySplitRequest,
    session: Session = Depends(get_session),
) -> dict[str, Any]:
    templates = session.exec(select(SplitTemplate)).all()
    try:
        new_days = apply_split_template(
            payload.template_id.value, templates, target_training_days=payload.target_training_days
        )
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc

    existing_days = {d.day_id: d for d in session.exec(select(UserWorkoutDay)).all()}
    for d in new_days:
        if d["day_id"] in existing_days:
            row = existing_days[d["day_id"]]
            row.template_id = d["template_id"]
            row.day_order = d["day_order"]
            row.day_label = d["day_label"]
            row.day_type = d["day_type"]
            row.muscle_groups_csv = d["muscle_groups_csv"]
        else:
            session.add(UserWorkoutDay(**d))
    session.flush()

    for old_ex in session.exec(select(UserWorkoutExercise)).all():
        session.delete(old_ex)
    session.flush()

    for ex in generate_exercises_for_split(payload.template_id.value, new_days):
        session.add(UserWorkoutExercise(**ex))

    session.commit()
    return _build_plan_payload(session)


@router.get("/workouts/logs")
def get_workout_logs(
    log_date: date | None = Query(default=None),
    split_name: str | None = Query(default=None),
    session: Session = Depends(get_session),
) -> dict[str, Any]:
    stmt = select(WorkoutLog).order_by(WorkoutLog.log_date.desc(), WorkoutLog.id.desc())
    if log_date:
        stmt = stmt.where(WorkoutLog.log_date == log_date)
    if split_name:
        stmt = stmt.where(WorkoutLog.split_name == split_name)
    logs = session.exec(stmt).all()

    out = []
    for wl in logs:
        sets = session.exec(
            select(WorkoutLogSet).where(WorkoutLogSet.workout_log_id == wl.id).order_by(WorkoutLogSet.set_number)
        ).all()
        out.append({**wl.model_dump(mode="json"), "sets": [s.model_dump() for s in sets]})
    return {"logs": out}


@router.post("/workouts/logs", status_code=201)
def upsert_workout_log(
    payload: WorkoutLogCreate,
    session: Session = Depends(get_session),
) -> dict[str, Any]:
    # Look up previous peak 1RM for this exercise strictly prior to log_date
    prior_logs = session.exec(
        select(WorkoutLog).where(
            WorkoutLog.exercise_name == payload.exercise_name,
            WorkoutLog.log_date < payload.log_date,
        )
    ).all()
    prev_1rm = max((x.estimated_1rm_kg for x in prior_logs), default=None)

    normalized_sets = []
    peak_1rm = 0.0
    max_reps = 0
    for s in payload.sets:
        w_kg = s.weight * LBS_TO_KG if s.unit == LoadUnit.LBS else s.weight
        w_kg_r = round_exact(w_kg, 2)
        e1rm = estimate_1rm(w_kg, s.reps)
        peak_1rm = max(peak_1rm, e1rm)
        max_reps = max(max_reps, s.reps)
        normalized_sets.append((s.set_number, w_kg_r, s.reps, s.unit.value))

    tonnage = session_tonnage_kg(
        [(s.weight, s.reps, s.unit.value) for s in payload.sets]
    )
    coach = evaluate_coach_command(peak_1rm, prev_1rm, max_reps)

    existing = session.exec(
        select(WorkoutLog).where(
            WorkoutLog.log_date == payload.log_date,
            WorkoutLog.split_name == payload.split_name,
            WorkoutLog.exercise_name == payload.exercise_name,
        )
    ).first()

    if existing:
        wl = existing
        wl.day_label = payload.day_label
        wl.target_sets = payload.target_sets
        wl.target_reps = payload.target_reps
        wl.coach_command = coach
        wl.notes = payload.notes
        wl.total_tonnage_kg = tonnage
        wl.estimated_1rm_kg = peak_1rm
        for old_s in session.exec(select(WorkoutLogSet).where(WorkoutLogSet.workout_log_id == wl.id)).all():
            session.delete(old_s)
        session.flush()
    else:
        wl = WorkoutLog(
            day_label=payload.day_label,
            log_date=payload.log_date,
            split_name=payload.split_name,
            exercise_name=payload.exercise_name,
            target_sets=payload.target_sets,
            target_reps=payload.target_reps,
            coach_command=coach,
            notes=payload.notes,
            total_tonnage_kg=tonnage,
            estimated_1rm_kg=peak_1rm,
        )
        session.add(wl)
        session.flush()

    saved_sets = []
    for set_num, w_kg_r, reps, unit in normalized_sets:
        ws = WorkoutLogSet(
            workout_log_id=wl.id,
            set_number=set_num,
            weight_kg=w_kg_r,
            reps=reps,
            input_unit=unit,
        )
        session.add(ws)
        saved_sets.append(ws)

    # Mark DailyLog.workout_status = Completed if at least 1 valid set was logged
    if any(r > 0 for _, _, r, _ in normalized_sets):
        dl = session.exec(select(DailyLog).where(DailyLog.log_date == payload.log_date)).first()
        if dl is None:
            cfg = get_config_map(session)
            start_dt = get_program_start_date(cfg)
            dl = DailyLog(
                day_number=max(1, (payload.log_date - start_dt).days + 1),
                log_date=payload.log_date,
                workout_status=WorkoutStatus.COMPLETED.value,
            )
            session.add(dl)
        else:
            dl.workout_status = WorkoutStatus.COMPLETED.value

    session.commit()
    session.refresh(wl)
    return {
        "log": {**wl.model_dump(mode="json"), "sets": [s.model_dump() for s in saved_sets]},
        "previous_est_1rm_kg": prev_1rm,
    }


@router.get("/strength/prs")
def get_strength_prs(session: Session = Depends(get_session)) -> dict[str, Any]:
    logs = session.exec(select(WorkoutLog).order_by(WorkoutLog.log_date)).all()
    daily_weights = session.exec(
        select(DailyLog).where(DailyLog.weight_kg != None).order_by(DailyLog.log_date)  # noqa: E711
    ).all()
    latest_bw = next((d.weight_kg for d in reversed(daily_weights) if d.weight_kg and d.weight_kg > 0), None)

    by_exercise: dict[str, list[WorkoutLog]] = {}
    session_dates = set()
    lifetime_tonnage = 0.0

    for wl in logs:
        if wl.total_tonnage_kg > 0:
            session_dates.add(wl.log_date)
        lifetime_tonnage += wl.total_tonnage_kg
        by_exercise.setdefault(wl.exercise_name, []).append(wl)

    leaderboard = []
    for ex_name, entries in by_exercise.items():
        peak_log = max(entries, key=lambda e: e.estimated_1rm_kg)
        bw_ratio = round_exact(peak_log.estimated_1rm_kg / latest_bw, 2) if latest_bw and latest_bw > 0 else None
        leaderboard.append({
            "exercise_name": ex_name,
            "peak_est_1rm_kg": peak_log.estimated_1rm_kg,
            "best_date": peak_log.log_date.isoformat(),
            "bw_ratio": bw_ratio,
            "latest_coach_command": entries[-1].coach_command,
            "history": [
                {
                    "date": e.log_date.isoformat(),
                    "estimated_1rm_kg": e.estimated_1rm_kg,
                    "tonnage_kg": e.total_tonnage_kg,
                }
                for e in entries
            ],
        })

    leaderboard.sort(key=lambda r: -r["peak_est_1rm_kg"])
    n_sessions = len(session_dates)
    return {
        "total_sessions": n_sessions,
        "lifetime_tonnage_kg": round_exact(lifetime_tonnage, 2),
        "avg_tonnage_per_session_kg": round_exact(lifetime_tonnage / n_sessions, 0) if n_sessions > 0 else 0.0,
        "peak_est_1rm_kg": leaderboard[0]["peak_est_1rm_kg"] if leaderboard else 0.0,
        "latest_bodyweight_kg": latest_bw,
        "leaderboard": leaderboard,
    }


@router.post("/workouts/skip-day")
def skip_workout_day(
    log_date: date = Query(...),
    session: Session = Depends(get_session),
) -> dict[str, Any]:
    dl = session.exec(select(DailyLog).where(DailyLog.log_date == log_date)).first()
    if dl is None:
        cfg = get_config_map(session)
        start_dt = get_program_start_date(cfg)
        dl = DailyLog(
            day_number=max(1, (log_date - start_dt).days + 1),
            log_date=log_date,
            workout_status=WorkoutStatus.REST.value,
            notes="Skipped & moved workout to tomorrow",
        )
        session.add(dl)
    else:
        dl.workout_status = WorkoutStatus.REST.value
    session.commit()
    return {"log_date": log_date.isoformat(), "workout_status": "Rest", "moved_to": log_date.fromordinal(log_date.toordinal() + 1).isoformat()}


@router.get("/strength/benchmarks")
def get_strength_benchmarks(session: Session = Depends(get_session)) -> dict[str, Any]:
    rows = session.exec(select(StrengthBenchmark).order_by(StrengthBenchmark.milestone_date)).all()
    logs = session.exec(select(WorkoutLog).order_by(WorkoutLog.log_date)).all()
    daily_weights = session.exec(
        select(DailyLog).where(DailyLog.weight_kg != None).order_by(DailyLog.log_date)  # noqa: E711
    ).all()
    latest_bw = next((d.weight_kg for d in reversed(daily_weights) if d.weight_kg and d.weight_kg > 0), None)

    def _max_until(ex_sub: str, cutoff: date) -> float:
        vals = [
            w.estimated_1rm_kg
            for w in logs
            if ex_sub in w.exercise_name.lower() and w.log_date <= cutoff
        ]
        return max(vals) if vals else 0.0

    def _tier(bench_1rm: float, bw: float | None) -> str:
        if bench_1rm <= 0 or not bw or bw <= 0:
            return "Pending Logs ⏳"
        ratio = bench_1rm / bw
        if ratio >= 1.25:
            return "Elite 🏆"
        if ratio >= 1.0:
            return "Advanced 🥇"
        if ratio >= 0.75:
            return "Intermediate 🟢"
        return "Novice 🟡"

    out = []
    for r in rows:
        squat = r.goblet_squat_max_kg or _max_until("squat", r.milestone_date)
        bench = r.flat_bench_max_kg or _max_until("bench", r.milestone_date)
        row_lift = r.one_arm_row_max_kg or _max_until("row", r.milestone_date)
        out.append({
            "milestone_label": r.milestone_label,
            "milestone_date": r.milestone_date.isoformat(),
            "goblet_squat_max_kg": squat,
            "flat_bench_max_kg": bench,
            "one_arm_row_max_kg": row_lift,
            "bodyweight_kg": latest_bw,
            "squat_bw_ratio": round_exact(squat / latest_bw, 2) if (latest_bw and squat > 0) else None,
            "bench_bw_ratio": round_exact(bench / latest_bw, 2) if (latest_bw and bench > 0) else None,
            "row_bw_ratio": round_exact(row_lift / latest_bw, 2) if (latest_bw and row_lift > 0) else None,
            "tier": _tier(bench, latest_bw),
        })
    return {"milestones": out}
