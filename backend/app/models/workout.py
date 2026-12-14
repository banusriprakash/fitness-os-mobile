"""User workout plan state & transactional workout log tables."""

from __future__ import annotations

from datetime import date as dt_date
from typing import Optional

from pydantic import field_validator
from sqlmodel import Field, SQLModel, UniqueConstraint

from app.models.enums import DayType, IntensityType, LoadUnit, SplitTemplateId
from app.models.validators import recover_rep_range


class UserWorkoutDay(SQLModel, table=True):
    __tablename__ = "user_workout_days"

    id: Optional[int] = Field(default=None, primary_key=True)
    day_id: str = Field(index=True, unique=True, max_length=32)
    plan_status: str = Field(default="PLAN_INIT", max_length=32)
    template_id: str = Field(default=SplitTemplateId.PPL.value, max_length=32)
    day_order: int = Field(ge=1, le=7)
    day_label: str = Field(max_length=128)
    day_type: str = Field(default=DayType.TRAINING.value, max_length=32)
    muscle_groups_csv: str = Field(default="", max_length=255)

    @field_validator("day_type", mode="before")
    @classmethod
    def validate_day_type(cls, v: str) -> str:
        norm = str(v).strip().upper()
        allowed = {e.value for e in DayType}
        if norm not in allowed:
            raise ValueError(f"Invalid day_type '{v}'; allowed={sorted(allowed)}")
        return norm


class UserWorkoutExercise(SQLModel, table=True):
    __tablename__ = "user_workout_exercises"

    id: Optional[int] = Field(default=None, primary_key=True)
    exercise_id: str = Field(index=True, unique=True, max_length=64)
    day_id: str = Field(foreign_key="user_workout_days.day_id", index=True, max_length=32)
    exercise_order: int = Field(ge=1)
    exercise_name: str = Field(index=True, max_length=255)
    primary_muscle: str = Field(max_length=64)
    secondary_muscle: Optional[str] = Field(default=None, max_length=64)
    target_sets: int = Field(ge=1, le=20)
    target_reps: str = Field(default="8-12", max_length=32)
    target_load_lbs: float = Field(default=0.0, ge=0.0)
    intensity_type: str = Field(default=IntensityType.RPE.value, max_length=16)
    intensity_target: float = Field(default=8.0, ge=0.0, le=100.0)
    load_unit: str = Field(default=LoadUnit.LBS.value, max_length=8)

    @field_validator("target_reps", mode="before")
    @classmethod
    def preserve_rep_range_string(cls, v: object) -> str:
        # Never allow date coercion or numeric cast to corrupt "6-8"
        return recover_rep_range(str(v))

    @field_validator("intensity_type", mode="before")
    @classmethod
    def validate_intensity_type(cls, v: str) -> str:
        norm = str(v).strip().upper()
        if norm == "%1RM":
            norm = IntensityType.PCT_1RM.value
        allowed = {e.value for e in IntensityType}
        if norm not in allowed:
            raise ValueError(f"Invalid intensity_type '{v}'; allowed={sorted(allowed)}")
        return norm

    @field_validator("load_unit", mode="before")
    @classmethod
    def validate_load_unit(cls, v: str) -> str:
        norm = str(v or LoadUnit.LBS.value).strip().upper()
        if norm not in {LoadUnit.LBS.value, LoadUnit.KG.value}:
            raise ValueError(f"Invalid load_unit '{v}'")
        return norm


class WorkoutLog(SQLModel, table=True):
    __tablename__ = "workout_logs"
    __table_args__ = (
        UniqueConstraint("log_date", "split_name", "exercise_name", name="uq_workout_session_ex"),
    )

    id: Optional[int] = Field(default=None, primary_key=True)
    day_label: str = Field(max_length=64)
    log_date: dt_date = Field(index=True)
    split_name: str = Field(index=True, max_length=128)
    exercise_name: str = Field(index=True, max_length=255)
    target_sets: int = Field(default=3, ge=1)
    target_reps: str = Field(default="8-12", max_length=32)
    coach_command: str = Field(default="MAINTAIN 🛑", max_length=64)
    notes: Optional[str] = Field(default=None, max_length=500)
    total_tonnage_kg: float = Field(default=0.0, ge=0.0)
    estimated_1rm_kg: float = Field(default=0.0, ge=0.0)

    @field_validator("target_reps", mode="before")
    @classmethod
    def validate_reps(cls, v: object) -> str:
        return recover_rep_range(str(v))


class WorkoutLogSet(SQLModel, table=True):
    __tablename__ = "workout_log_sets"
    __table_args__ = (
        UniqueConstraint("workout_log_id", "set_number", name="uq_workout_log_set_num"),
    )

    id: Optional[int] = Field(default=None, primary_key=True)
    workout_log_id: int = Field(foreign_key="workout_logs.id", index=True)
    set_number: int = Field(ge=1, le=12)
    weight_kg: float = Field(ge=0.0)
    reps: int = Field(ge=0)
    input_unit: str = Field(default=LoadUnit.LBS.value, max_length=8)
