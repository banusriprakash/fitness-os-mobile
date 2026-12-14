"""Canonical domain enums matching specs/01_schema.md and specs/03_validations.md."""

from __future__ import annotations

from enum import Enum


class DayType(str, Enum):
    TRAINING = "TRAINING"
    REST = "REST"
    ACTIVE_RECOVERY = "ACTIVE_RECOVERY"


class SplitTemplateId(str, Enum):
    PPL = "PPL"
    BRO_SPLIT = "BRO_SPLIT"
    UPPER_LOWER = "UPPER_LOWER"
    FULL_BODY = "FULL_BODY"
    ARNOLD = "ARNOLD"
    PHUL = "PHUL"
    PHAT = "PHAT"
    CUSTOM = "CUSTOM"


class FoodPrepState(str, Enum):
    RAW_READY = "RAW / READY"
    RAW = "RAW"
    COOKED = "COOKED"
    READY = "READY"
    DEEP_FRIED = "DEEP FRIED"
    PAN_FRIED = "PAN FRIED"
    ROASTED_BAKED = "ROASTED / BAKED"
    SYRUP_SOAKED = "SYRUP SOAKED"


class VerificationStatus(str, Enum):
    VERIFIED = "VERIFIED"
    VERIFIED_REF = "VERIFIED_REF"
    ESTIMATED_RESTAURANT = "ESTIMATED_RESTAURANT"
    ESTIMATED_HOMEMADE = "ESTIMATED_HOMEMADE"


class IntensityType(str, Enum):
    RPE = "RPE"
    RIR = "RIR"
    PCT_1RM = "PCT_1RM"


class LoadUnit(str, Enum):
    LBS = "LBS"
    KG = "KG"


class MealSlot(str, Enum):
    PRE_WORKOUT = "Pre-Workout"
    BREAKFAST = "Breakfast"
    LUNCH = "Lunch"
    SNACK = "Snack"
    DINNER = "Dinner"


class WorkoutStatus(str, Enum):
    COMPLETED = "Completed"
    REST = "Rest"
    SKIPPED = "Skipped"


class DigestionStatus(str, Enum):
    GOOD = "Good"
    FAIR = "Fair"
    BAD = "Bad"
    BLOATED = "Bloated"


class BudgetCategory(str, Enum):
    CHICKEN = "Chicken (₹)"
    EGGS = "Eggs (₹)"
    OATS_RICE = "Oats/Rice (₹)"
    WHEY = "Whey (₹)"
    MISC = "Misc (₹)"


MUSCLE_GROUPS: tuple[str, ...] = (
    "Chest",
    "Back",
    "Shoulders",
    "Biceps",
    "Triceps",
    "Quads",
    "Hamstrings",
    "Glutes",
    "Calves",
    "Core",
)
