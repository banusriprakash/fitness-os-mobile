"""Transactional log SQLModel tables: DailyLog, NutritionLog, BodyMeasurement, StrengthBenchmark, BudgetEntry."""

from __future__ import annotations

from datetime import date as dt_date
from datetime import datetime, timezone
from typing import Optional

from pydantic import field_validator
from sqlmodel import Field, SQLModel

from app.models.enums import BudgetCategory, DigestionStatus, MealSlot, WorkoutStatus


class DailyLog(SQLModel, table=True):
    __tablename__ = "daily_logs"

    id: Optional[int] = Field(default=None, primary_key=True)
    day_number: int = Field(ge=1, le=366)
    log_date: dt_date = Field(index=True, unique=True)
    weight_kg: Optional[float] = Field(default=None, gt=0.0)
    steps: Optional[int] = Field(default=None, ge=0)
    workout_status: Optional[str] = Field(default=None, max_length=32)
    protein_target_g: Optional[float] = Field(default=None, ge=0.0)
    protein_taken_g: Optional[float] = Field(default=None, ge=0.0)
    cal_target: Optional[float] = Field(default=None, ge=0.0)
    cal_taken: Optional[float] = Field(default=None, ge=0.0)
    sleep_hrs: Optional[float] = Field(default=None, ge=0.0, le=24.0)
    water_l: Optional[float] = Field(default=None, ge=0.0, le=20.0)
    soreness: Optional[int] = Field(default=None, ge=1, le=10)
    digestion: Optional[str] = Field(default=None, max_length=32)
    resting_hr: Optional[int] = Field(default=None, ge=25, le=220)
    readiness_score: Optional[float] = Field(default=None)
    compliance_pct: Optional[float] = Field(default=None)
    ai_action: Optional[str] = Field(default=None, max_length=255)
    notes: Optional[str] = Field(default=None, max_length=1000)

    @field_validator("workout_status", mode="before")
    @classmethod
    def validate_workout_status(cls, v: Optional[str]) -> Optional[str]:
        if v is None or str(v).strip() == "":
            return None
        val = str(v).strip()
        allowed = {e.value for e in WorkoutStatus}
        if val not in allowed:
            raise ValueError(f"Invalid workout_status '{v}'; allowed={sorted(allowed)}")
        return val

    @field_validator("digestion", mode="before")
    @classmethod
    def validate_digestion(cls, v: Optional[str]) -> Optional[str]:
        if v is None or str(v).strip() == "":
            return None
        val = str(v).strip()
        allowed = {e.value for e in DigestionStatus}
        if val not in allowed:
            raise ValueError(f"Invalid digestion '{v}'; allowed={sorted(allowed)}")
        return val


class NutritionLog(SQLModel, table=True):
    __tablename__ = "nutrition_logs"

    id: Optional[int] = Field(default=None, primary_key=True)
    client_entry_id: Optional[str] = Field(default=None, index=True, unique=True, max_length=64)
    logged_at: datetime = Field(default_factory=lambda: datetime.now(timezone.utc), index=True)
    log_date: dt_date = Field(index=True)
    slot: str = Field(default=MealSlot.BREAKFAST.value, max_length=32)
    food_id: str = Field(foreign_key="foods.food_id", index=True, max_length=64)
    food_name: str = Field(max_length=255)
    quantity: float = Field(gt=0.0)
    unit_key: str = Field(default="g", max_length=64)
    grams_resolved: float = Field(gt=0.0)
    protein_g: float = Field(ge=0.0)
    carbs_g: float = Field(ge=0.0)
    fat_g: float = Field(ge=0.0)
    calories_kcal: float = Field(ge=0.0)

    @field_validator("slot", mode="before")
    @classmethod
    def normalize_slot(cls, v: str) -> str:
        raw = str(v or MealSlot.BREAKFAST.value).strip()
        low = raw.lower()
        if low.startswith("pre"):
            return MealSlot.PRE_WORKOUT.value
        if low.startswith("snack"):
            return MealSlot.SNACK.value
        for s in MealSlot:
            if s.value.lower() == low:
                return s.value
        raise ValueError(f"Invalid meal slot '{v}'")


class BodyMeasurement(SQLModel, table=True):
    __tablename__ = "body_measurements"

    id: Optional[int] = Field(default=None, primary_key=True)
    week_number: int = Field(index=True, ge=0)
    measured_date: dt_date = Field(index=True, unique=True)
    weight_kg: Optional[float] = Field(default=None, gt=0.0)
    navel_in: Optional[float] = Field(default=None, gt=0.0)
    chest_in: Optional[float] = Field(default=None, gt=0.0)
    right_bicep_in: Optional[float] = Field(default=None, gt=0.0)
    right_thigh_in: Optional[float] = Field(default=None, gt=0.0)


class StrengthBenchmark(SQLModel, table=True):
    __tablename__ = "strength_benchmarks"

    id: Optional[int] = Field(default=None, primary_key=True)
    milestone_label: str = Field(index=True, unique=True, max_length=64)
    milestone_date: dt_date = Field(index=True)
    goblet_squat_max_kg: Optional[float] = Field(default=None, ge=0.0)
    flat_bench_max_kg: Optional[float] = Field(default=None, ge=0.0)
    one_arm_row_max_kg: Optional[float] = Field(default=None, ge=0.0)


class BudgetEntry(SQLModel, table=True):
    __tablename__ = "budget_entries"

    id: Optional[int] = Field(default=None, primary_key=True)
    client_entry_id: Optional[str] = Field(default=None, index=True, unique=True, max_length=64)
    week_number: int = Field(index=True, ge=1)
    entry_date: dt_date = Field(index=True)
    month_key: str = Field(index=True, max_length=16)
    category: str = Field(max_length=64)
    amount_inr: float = Field(gt=0.0)
    note: Optional[str] = Field(default=None, max_length=255)

    @field_validator("category", mode="before")
    @classmethod
    def validate_category(cls, v: str) -> str:
        val = str(v).strip()
        allowed = {e.value for e in BudgetCategory}
        if val not in allowed:
            raise ValueError(f"Invalid budget category '{v}'; allowed={sorted(allowed)}")
        return val


class MealChecklistDay(SQLModel, table=True):
    __tablename__ = "meal_checklist_days"

    id: Optional[int] = Field(default=None, primary_key=True)
    day_number: int = Field(index=True, unique=True, ge=1, le=366)
    pre_workout: bool = Field(default=False)
    breakfast: bool = Field(default=False)
    lunch: bool = Field(default=False)
    snack: bool = Field(default=False)
    dinner: bool = Field(default=False)


class DietMatrixItem(SQLModel, table=True):
    __tablename__ = "diet_matrix_items"

    id: Optional[int] = Field(default=None, primary_key=True)
    item_order: int = Field(default=1, ge=1)
    meal_slot: str = Field(max_length=32)
    food_name: str = Field(max_length=255)
    quantity_label: str = Field(max_length=64)
    prep_type: str = Field(default="Raw", max_length=32)
    protein_g: float = Field(default=0.0, ge=0.0)
    calories_kcal: float = Field(default=0.0, ge=0.0)
    swap_idea: Optional[str] = Field(default=None, max_length=255)

