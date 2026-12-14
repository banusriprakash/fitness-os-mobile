"""Static reference SQLModel tables: Food, FoodUnit, FoodSynonym, SplitTemplate, GlobalConfig."""

from __future__ import annotations

from typing import Optional

from pydantic import field_validator, model_validator
from sqlmodel import Field, SQLModel, UniqueConstraint

from app.models.enums import DayType, FoodPrepState, SplitTemplateId, VerificationStatus
from app.models.validators import audit_food_nutrition


class FoodBase(SQLModel):
    food_id: str = Field(index=True, unique=True, max_length=64)
    food_name: str = Field(index=True, unique=True, max_length=255)
    default_unit: str = Field(default="100g", max_length=128)
    carbs_g: float = Field(ge=0.0)
    fat_g: float = Field(ge=0.0)
    protein_g: float = Field(ge=0.0)
    calories_kcal: float = Field(ge=0.0)
    base_gram_weight: float = Field(default=100.0, gt=0.0)
    category_tag: str = Field(index=True, max_length=128)
    prep_tag: str = Field(default=FoodPrepState.RAW_READY.value, max_length=64)
    verification_status: str = Field(default=VerificationStatus.VERIFIED.value, max_length=64)
    state: Optional[str] = Field(default=None, max_length=64)
    prep_method: Optional[str] = Field(default=None, max_length=128)
    fiber_100g: Optional[float] = Field(default=None, ge=0.0)
    data_source: Optional[str] = Field(default=None, max_length=64)
    is_zero_cal_mineral: bool = Field(default=False)

    @field_validator("prep_tag", mode="before")
    @classmethod
    def normalize_prep_tag(cls, v: str) -> str:
        norm = str(v or FoodPrepState.RAW_READY.value).strip().upper()
        allowed = {e.value for e in FoodPrepState}
        if norm not in allowed:
            raise ValueError(f"Invalid prep_tag '{v}'; allowed={sorted(allowed)}")
        return norm

    @field_validator("verification_status", mode="before")
    @classmethod
    def normalize_verification_status(cls, v: str) -> str:
        norm = str(v or VerificationStatus.VERIFIED.value).strip().upper()
        allowed = {e.value for e in VerificationStatus}
        if norm not in allowed:
            raise ValueError(f"Invalid verification_status '{v}'; allowed={sorted(allowed)}")
        return norm

    @model_validator(mode="after")
    def validate_physical_and_atwater(self) -> "FoodBase":
        passed, msg = audit_food_nutrition(
            food_name=self.food_name,
            carbs_g=self.carbs_g,
            fat_g=self.fat_g,
            protein_g=self.protein_g,
            calories_kcal=self.calories_kcal,
            base_gram_weight=self.base_gram_weight,
            fiber_100g=self.fiber_100g,
            is_zero_cal_mineral=self.is_zero_cal_mineral,
        )
        if not passed:
            raise ValueError(msg)
        return self


class Food(FoodBase, table=True):
    __tablename__ = "foods"
    id: Optional[int] = Field(default=None, primary_key=True)


class FoodUnit(SQLModel, table=True):
    __tablename__ = "food_units"
    __table_args__ = (UniqueConstraint("food_id", "unit_key", name="uq_food_unit_key"),)

    id: Optional[int] = Field(default=None, primary_key=True)
    food_id: str = Field(foreign_key="foods.food_id", index=True, max_length=64)
    canonical_name: str = Field(index=True, max_length=255)
    unit_key: str = Field(index=True, max_length=64)
    unit_label: str = Field(max_length=128)
    grams_per_unit: float = Field(gt=0.0)
    prep_method: str = Field(default="Standard", max_length=128)


class FoodSynonym(SQLModel, table=True):
    __tablename__ = "food_synonyms"
    __table_args__ = (
        UniqueConstraint("synonym_term", "target_canonical", name="uq_synonym_target"),
    )

    id: Optional[int] = Field(default=None, primary_key=True)
    synonym_term: str = Field(index=True, max_length=128)
    target_canonical: str = Field(index=True, max_length=255)
    scope: str = Field(default="DISH_ID", max_length=32)
    region: str = Field(default="Pan-India", max_length=64)


class SplitTemplate(SQLModel, table=True):
    __tablename__ = "split_templates"
    __table_args__ = (
        UniqueConstraint("template_id", "day_order", name="uq_split_template_day"),
    )

    id: Optional[int] = Field(default=None, primary_key=True)
    template_id: str = Field(index=True, max_length=32)
    split_name: str = Field(max_length=128)
    default_days: int = Field(ge=1, le=7)
    day_order: int = Field(ge=1, le=7)
    day_label: str = Field(max_length=128)
    day_type: str = Field(default=DayType.TRAINING.value, max_length=32)
    muscle_groups_csv: str = Field(default="", max_length=255)

    @field_validator("template_id", mode="before")
    @classmethod
    def validate_template_id(cls, v: str) -> str:
        norm = str(v).strip().upper()
        allowed = {e.value for e in SplitTemplateId}
        if norm not in allowed:
            raise ValueError(f"Invalid template_id '{v}'")
        return norm

    @field_validator("day_type", mode="before")
    @classmethod
    def validate_day_type(cls, v: str) -> str:
        norm = str(v).strip().upper()
        allowed = {e.value for e in DayType}
        if norm not in allowed:
            raise ValueError(f"Invalid day_type '{v}'")
        return norm


class GlobalConfig(SQLModel, table=True):
    __tablename__ = "global_config"

    id: Optional[int] = Field(default=None, primary_key=True)
    setting_key: str = Field(index=True, unique=True, max_length=64)
    setting_value: str = Field(max_length=255)
    description: str = Field(default="", max_length=255)
    unit: str = Field(default="", max_length=32)
