"""Pydantic v2 request and response schemas for /api/v1 endpoints."""

from __future__ import annotations

from datetime import date, datetime
from typing import Any, Optional

from pydantic import BaseModel, Field, field_validator, model_validator

from app.models.enums import (
    BudgetCategory,
    DayType,
    DigestionStatus,
    FoodPrepState,
    IntensityType,
    LoadUnit,
    MealSlot,
    SplitTemplateId,
    VerificationStatus,
    WorkoutStatus,
)
from app.models.validators import audit_food_nutrition, recover_rep_range


class FoodOut(BaseModel):
    food_id: str
    food_name: str
    default_unit: str
    carbs_g: float
    fat_g: float
    protein_g: float
    calories_kcal: float
    base_gram_weight: float
    category_tag: str
    prep_tag: str
    verification_status: str
    state: Optional[str] = None
    prep_method: Optional[str] = None
    fiber_100g: Optional[float] = None
    data_source: Optional[str] = None
    is_zero_cal_mineral: bool = False


class FoodUnitOut(BaseModel):
    food_id: str
    canonical_name: str
    unit_key: str
    unit_label: str
    grams_per_unit: float
    prep_method: str


class FoodCreate(BaseModel):
    food_id: Optional[str] = None
    food_name: str = Field(min_length=1, max_length=255)
    default_unit: str = "100g"
    carbs_g: float = Field(ge=0.0)
    fat_g: float = Field(ge=0.0)
    protein_g: float = Field(ge=0.0)
    calories_kcal: float = Field(ge=0.0)
    base_gram_weight: float = Field(default=100.0, gt=0.0)
    category_tag: str = Field(min_length=1, max_length=128)
    prep_tag: str = FoodPrepState.RAW_READY.value
    verification_status: str = VerificationStatus.ESTIMATED_HOMEMADE.value
    state: Optional[str] = None
    prep_method: Optional[str] = None
    fiber_100g: Optional[float] = Field(default=None, ge=0.0)
    data_source: Optional[str] = "RECIPE_CALC"
    is_zero_cal_mineral: bool = False

    @field_validator("prep_tag", mode="before")
    @classmethod
    def check_prep(cls, v: str) -> str:
        norm = str(v).strip().upper()
        allowed = {e.value for e in FoodPrepState}
        if norm not in allowed:
            raise ValueError(f"Invalid prep_tag '{v}'")
        return norm

    @field_validator("verification_status", mode="before")
    @classmethod
    def check_verif(cls, v: str) -> str:
        norm = str(v).strip().upper()
        allowed = {e.value for e in VerificationStatus}
        if norm not in allowed:
            raise ValueError(f"Invalid verification_status '{v}'")
        return norm

    @model_validator(mode="after")
    def check_bounds(self) -> "FoodCreate":
        ok, msg = audit_food_nutrition(
            food_name=self.food_name,
            carbs_g=self.carbs_g,
            fat_g=self.fat_g,
            protein_g=self.protein_g,
            calories_kcal=self.calories_kcal,
            base_gram_weight=self.base_gram_weight,
            fiber_100g=self.fiber_100g,
            is_zero_cal_mineral=self.is_zero_cal_mineral,
        )
        if not ok:
            raise ValueError(msg)
        return self


class NutritionLogCreate(BaseModel):
    client_entry_id: Optional[str] = None
    log_date: date
    slot: str = MealSlot.BREAKFAST.value
    food_id: str
    quantity: float = Field(gt=0.0)
    unit_key: str = "g"
    logged_at: Optional[datetime] = None

    @field_validator("slot", mode="before")
    @classmethod
    def check_slot(cls, v: str) -> str:
        low = str(v or MealSlot.BREAKFAST.value).strip().lower()
        if low.startswith("pre"):
            return MealSlot.PRE_WORKOUT.value
        if low.startswith("snack"):
            return MealSlot.SNACK.value
        for s in MealSlot:
            if s.value.lower() == low:
                return s.value
        raise ValueError(f"Invalid meal slot '{v}'")


class WorkoutDayIn(BaseModel):
    day_id: str
    day_order: int = Field(ge=1, le=7)
    day_label: str = Field(min_length=1, max_length=128)
    day_type: DayType = DayType.TRAINING
    template_id: str = SplitTemplateId.PPL.value
    muscle_groups_csv: str = ""


class WorkoutExerciseIn(BaseModel):
    exercise_id: str
    day_id: str
    exercise_order: int = Field(ge=1)
    exercise_name: str = Field(min_length=1, max_length=255)
    primary_muscle: str
    secondary_muscle: Optional[str] = None
    target_sets: int = Field(ge=1, le=20)
    target_reps: str = "8-12"
    target_load_lbs: float = Field(default=0.0, ge=0.0)
    intensity_type: IntensityType = IntensityType.RPE
    intensity_target: float = Field(default=8.0, ge=0.0, le=100.0)
    load_unit: LoadUnit = LoadUnit.LBS

    @field_validator("target_reps", mode="before")
    @classmethod
    def check_reps(cls, v: object) -> str:
        return recover_rep_range(str(v))


class WorkoutPlanUpdate(BaseModel):
    days: list[WorkoutDayIn]
    exercises: list[WorkoutExerciseIn]


class ApplySplitRequest(BaseModel):
    template_id: SplitTemplateId
    target_training_days: Optional[int] = Field(default=None, ge=1, le=7)


class WorkoutSetIn(BaseModel):
    set_number: int = Field(ge=1, le=12)
    weight: float = Field(ge=0.0)
    reps: int = Field(ge=0)
    unit: LoadUnit = LoadUnit.LBS


class WorkoutLogCreate(BaseModel):
    day_label: str = "Day 1"
    log_date: date
    split_name: str
    exercise_name: str
    target_sets: int = Field(default=3, ge=1)
    target_reps: str = "8-12"
    sets: list[WorkoutSetIn]
    notes: Optional[str] = None

    @field_validator("target_reps", mode="before")
    @classmethod
    def check_reps(cls, v: object) -> str:
        return recover_rep_range(str(v))


class DailyLogUpsert(BaseModel):
    log_date: date
    weight_kg: Optional[float] = Field(default=None, gt=0.0)
    steps: Optional[int] = Field(default=None, ge=0)
    workout_status: Optional[WorkoutStatus] = None
    sleep_hrs: Optional[float] = Field(default=None, ge=0.0, le=24.0)
    water_l: Optional[float] = Field(default=None, ge=0.0, le=20.0)
    soreness: Optional[int] = Field(default=None, ge=1, le=10)
    digestion: Optional[DigestionStatus] = None
    resting_hr: Optional[int] = Field(default=None, ge=25, le=220)
    notes: Optional[str] = None


class BodyMeasurementCreate(BaseModel):
    measured_date: date
    week_number: Optional[int] = Field(default=None, ge=0)
    weight_kg: Optional[float] = Field(default=None, gt=0.0)
    navel_in: Optional[float] = Field(default=None, gt=0.0)
    chest_in: Optional[float] = Field(default=None, gt=0.0)
    right_bicep_in: Optional[float] = Field(default=None, gt=0.0)
    right_thigh_in: Optional[float] = Field(default=None, gt=0.0)


class BudgetEntryCreate(BaseModel):
    client_entry_id: Optional[str] = None
    entry_date: date
    category: BudgetCategory
    amount_inr: float = Field(gt=0.0)
    note: Optional[str] = None


class ConfigUpdateRequest(BaseModel):
    settings: dict[str, Any]
