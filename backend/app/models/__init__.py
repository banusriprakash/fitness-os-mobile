"""Export all SQLModel table models for metadata creation."""

from app.models.logs import (
    BodyMeasurement,
    BudgetEntry,
    DailyLog,
    DietMatrixItem,
    MealChecklistDay,
    NutritionLog,
    StrengthBenchmark,
)
from app.models.reference import (
    Food,
    FoodSynonym,
    FoodUnit,
    GlobalConfig,
    SplitTemplate,
)
from app.models.workout import (
    UserWorkoutDay,
    UserWorkoutExercise,
    WorkoutLog,
    WorkoutLogSet,
)

__all__ = [
    "Food",
    "FoodUnit",
    "FoodSynonym",
    "SplitTemplate",
    "GlobalConfig",
    "UserWorkoutDay",
    "UserWorkoutExercise",
    "WorkoutLog",
    "WorkoutLogSet",
    "DailyLog",
    "DietMatrixItem",
    "MealChecklistDay",
    "NutritionLog",
    "BodyMeasurement",
    "StrengthBenchmark",
    "BudgetEntry",
]
