"""Integrity and idempotency tests for seed_db.py and SQLModel validators."""

from __future__ import annotations

import pytest
from pydantic import ValidationError
from sqlmodel import Session, select

from app.db import create_db_engine, init_db
from app.models import (
    BodyMeasurement,
    DailyLog,
    Food,
    FoodSynonym,
    FoodUnit,
    GlobalConfig,
    SplitTemplate,
    StrengthBenchmark,
    UserWorkoutDay,
    UserWorkoutExercise,
)
from app.models.reference import FoodBase
from app.models.validators import audit_food_nutrition, recover_rep_range
from scripts.seed_db import seed_all


def test_seed_idempotency_and_integrity(tmp_path):
    db_path = tmp_path / "test_seed.db"
    eng = create_db_engine(f"sqlite:///{db_path}")
    init_db(eng)

    with Session(eng) as session:
        counts_first = seed_all(session)
    with Session(eng) as session:
        counts_second = seed_all(session)

    # Idempotency: identical counts across two runs
    assert counts_first == counts_second

    # Populated reference, config, and historical schedule tables
    assert counts_first["foods"] == 1301
    assert counts_first["food_units"] == 174
    assert counts_first["food_synonyms"] == 16
    assert counts_first["split_templates"] == 56
    assert counts_first["global_config"] >= 8
    assert counts_first["user_workout_days"] == 7
    assert counts_first["user_workout_exercises"] == 21
    assert counts_first["daily_logs"] == 365
    assert counts_first["body_measurements"] == 27
    assert counts_first["strength_benchmarks"] == 13

    with Session(eng) as session:
        foods = session.exec(select(Food)).all()
        units = session.exec(select(FoodUnit)).all()
        exercises = session.exec(select(UserWorkoutExercise)).all()

        # Zero duplicate foods or food units
        assert len({f.food_name.lower() for f in foods}) == len(foods)
        assert len({f.food_id for f in foods}) == len(foods)
        assert len({(u.food_id, u.unit_key) for u in units}) == len(units)

        # Zero physical-bound or Atwater audit violations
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
                violations.append((f.food_name, msg))
        assert violations == []

        # Rep ranges strictly preserved as strings (never date-coerced)
        assert all(isinstance(ex.target_reps, str) and "-" in ex.target_reps for ex in exercises)


def test_rep_range_date_recovery():
    assert recover_rep_range("6-8") == "6-8"
    assert recover_rep_range("2026-06-08") == "6-8"
    assert recover_rep_range("8-Jun") == "6-8"
    assert recover_rep_range("Oct-12") == "10-12"
    with pytest.raises(ValueError):
        recover_rep_range("not-a-rep")


def test_pydantic_validators_reject_invalid_bounds():
    # Physical mass conservation failure (40+30+31 = 101 > 100.5)
    with pytest.raises(ValidationError):
        FoodBase.model_validate({
            "food_id": "BAD_1",
            "food_name": "Impossible Powder",
            "carbs_g": 40.0,
            "fat_g": 30.0,
            "protein_g": 31.0,
            "calories_kcal": 564.0,
            "base_gram_weight": 100.0,
            "category_tag": "Test",
        })

    # Atwater energy mismatch
    with pytest.raises(ValidationError):
        FoodBase.model_validate({
            "food_id": "BAD_2",
            "food_name": "Bad Energy",
            "carbs_g": 20.0,
            "fat_g": 10.0,
            "protein_g": 10.0,
            "calories_kcal": 400.0,
            "base_gram_weight": 100.0,
            "category_tag": "Test",
        })

    # Zero-cal without mineral exemption
    with pytest.raises(ValidationError):
        FoodBase.model_validate({
            "food_id": "BAD_3",
            "food_name": "Mystery Powder",
            "carbs_g": 0.0,
            "fat_g": 0.0,
            "protein_g": 0.0,
            "calories_kcal": 0.0,
            "base_gram_weight": 100.0,
            "category_tag": "Test",
            "is_zero_cal_mineral": False,
        })

    # Zero-cal WITH mineral exemption succeeds
    mineral = FoodBase.model_validate({
        "food_id": "GOOD_1",
        "food_name": "Mineral Water",
        "carbs_g": 0.0,
        "fat_g": 0.0,
        "protein_g": 0.0,
        "calories_kcal": 0.0,
        "base_gram_weight": 100.0,
        "category_tag": "Beverages",
        "is_zero_cal_mineral": True,
    })
    assert mineral.is_zero_cal_mineral is True
