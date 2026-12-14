# Golden Test Vectors Specification

Derived deterministically from `specs/02_formulas.md` and `specs/03_validations.md` as the single cross-platform parity contract for both the Python (`backend/`) and Dart (`mobile/`) domain engines.

---

## 1. Precision Rounding & Display Formatting (`CalcEngine`)

| Vector ID | Function | Inputs | Expected Output |
| :--- | :--- | :--- | :--- |
| `RND-01` | `round_exact` | `val=80.7 - 80.0`, `decimals=1` | `0.7` (no `0.7000000000000028`) |
| `RND-02` | `round_exact` | `val=1e-13`, `decimals=2` | `0.0` (epsilon snap) |
| `RND-03` | `round_exact` | `val=-1e-13`, `decimals=2` | `0.0` (no `-0.0`) |
| `RND-04` | `round_exact` | `val=2.5`, `decimals=0` | `3.0` (half-up) |
| `RND-05` | `round_exact` | `val=2.35`, `decimals=1` | `2.4` (half-up) |
| `RND-06` | `round_exact` | `val=1.235`, `decimals=2` | `1.24` (half-up) |
| `RND-07` | `round_exact` | `val=-0.004`, `decimals=2` | `0.0` (no `-0.0`) |
| `FMT-01` | `format_metric` | `val=80.0`, `metric_type="weight"` | `"80 kg"` |
| `FMT-02` | `format_metric` | `val=79.44`, `metric_type="weight"` | `"79.4 kg"` |
| `FMT-03` | `format_metric` | `val=79.45`, `metric_type="weight"` | `"79.5 kg"` |
| `FMT-04` | `format_metric` | `val=0.0`, `metric_type="weekly_trend"` | `"0 kg/wk"` |
| `FMT-05` | `format_metric` | `val=-0.5`, `metric_type="weekly_trend"` | `"-0.5 kg/wk"` |
| `FMT-06` | `format_metric` | `val=0.555`, `metric_type="weekly_trend"` | `"+0.56 kg/wk"` |
| `FMT-07` | `format_metric` | `val=2099.5`, `metric_type="calories"` | `"2100 kcal"` |
| `FMT-08` | `format_metric` | `val=25.0`, `metric_type="macro"` | `"25 g"` |
| `FMT-09` | `format_metric` | `val=24.94`, `metric_type="macro"` | `"24.9 g"` |

---

## 2. Food Macro Scaling & Meal Aggregation

Reference food `Chicken`: `base_gram_weight=100.0`, `default_unit="100g"`, `carbs=0.0`, `fat=3.6`, `protein=25.0`, `calories=132.0`.  
Reference food `Tandoori Chicken (Skinless Edible)` (`IND_CHK_001`): `base_gram_weight=100.0`, `default_unit="100g"`, `carbs=2.0`, `fat=6.0`, `protein=24.0`, `calories=158.0`, with `unit_map={"piece": 120.0, "quarter": 240.0}`.

| Vector ID | Scenario | Inputs | Expected Output |
| :--- | :--- | :--- | :--- |
| `MAC-01` | Grams scaling | `Chicken`, `qty=150`, `unit="g"` | `grams=150.0, kcal=198, protein=37.5, carbs=0.0, fat=5.4` |
| `MAC-02` | Kilograms scaling | `Chicken`, `qty=0.25`, `unit="kg"` | `grams=250.0, kcal=330, protein=62.5, carbs=0.0, fat=9.0` |
| `MAC-03` | Fractional food unit | `IND_CHK_001`, `qty=1.5`, `unit="piece"` | `grams=180.0, kcal=284, protein=43.2, carbs=3.6, fat=10.8` |
| `MAC-04` | Half food unit | `IND_CHK_001`, `qty=0.5`, `unit="quarter"` | `grams=120.0, kcal=190, protein=28.8, carbs=2.4, fat=7.2` |
| `MAC-05` | Unmapped volume unit | `Chicken`, `qty=1`, `unit="katori"`, `unit_map={}` | Raises explicit error (`ValueError` / `ArgumentError`) |
| `MAC-06` | Unmapped bowl/cup | `Chicken`, `qty=1`, `unit="cup"`, `unit_map={}` | Raises explicit error (`ValueError` / `ArgumentError`) |
| `AGG-01` | Sum raw then round | 3 items each raw `protein=0.34, kcal=10.4` | `total_protein=1.0` (not `0.9`), `total_calories=31` (not `30`) |

---

## 3. Weight Progress, OLS Regression & Nutrition Averages

| Vector ID | Function | Inputs | Expected Output |
| :--- | :--- | :--- | :--- |
| `WGT-01` | `calculate_weight_progress` | `[]` | `latest_weight=None, net_progress=0.0, weekly_trend_ols=0.0, lifetime_avg_weekly=0.0` |
| `WGT-02` | `calculate_weight_progress` | `[(1, 80.0)]` | `latest_weight=80.0, net_progress=0.0, weekly_trend_ols=0.0, lifetime_avg_weekly=0.0` |
| `WGT-03` | `calculate_weight_progress` | `[(1, 80.0), (4, 79.4)]` (elapsed `< 7` days) | `latest_weight=79.4, net_progress=-0.6, lifetime_avg_weekly=0.0, weekly_trend_ols=-1.4` |
| `WGT-04` | `calculate_weight_progress` | `[(1, 80.0), (2, 0.0), (3, None), (8, 79.3)]` | `latest_weight=79.3, net_progress=-0.7, lifetime_avg_weekly=-0.7, weekly_trend_ols=-0.7` |
| `WGT-05` | `calculate_weight_progress` | 35 entries: days 1..7 rising `+0.2/day` (80.0..81.2), days 8..35 falling `-0.1/day` (81.0..78.3), `window_days=28` | `weekly_trend_ols=-0.7` (strictly last 28 valid entries) |
| `NUT-01` | `calculate_nutrition_averages` | `[(c=0, p=0), (c=2100, p=130), (c=0, p=0), (c=1900, p=120)]`, `window_days=7` | `avg_calories=2000, avg_protein=125.0, logged_days=2` |
| `NUT-02` | `calculate_nutrition_averages` | 10 positive days: first 3 at `(3000 kcal, 180g)`, last 7 at `(2100 kcal, 130g)` | `avg_calories=2100, avg_protein=130.0, logged_days=7` |
| `NUT-03` | `calculate_nutrition_averages` | All 0 / unlogged | `avg_calories=0, avg_protein=0.0, logged_days=0` |

---

## 4. Strength (Epley 1RM, Tonnage, Coach Command), Readiness & Budget

| Vector ID | Function | Inputs | Expected Output |
| :--- | :--- | :--- | :--- |
| `STR-01` | `estimate_1rm` | `weight=100.0, reps=10` | `133.3` |
| `STR-02` | `estimate_1rm` | `weight=80.0, reps=0` | `0.0` |
| `STR-03` | `session_tonnage_kg` | `[(100, 8, "LBS"), (100, 8, "LBS")]` | `725.75` (`2 * 100 * 0.45359237 * 8` rounded to 2 dec) |
| `STR-04` | `session_tonnage_kg` | `[(60, 10, "KG"), (100, 5, "LBS")]` | `826.8` (`600 + 226.796185`) |
| `STR-05` | `evaluate_coach_command` | `current_1rm=120.0, prev_1rm=None, max_reps=8` | `"UP WEIGHT 🚀"` |
| `STR-06` | `evaluate_coach_command` | `current_1rm=120.0, prev_1rm=None, max_reps=6` | `"MAINTAIN 🛑"` |
| `STR-07` | `evaluate_coach_command` | `current_1rm=125.0, prev_1rm=120.0, max_reps=6` | `"UP WEIGHT 🚀"` |
| `STR-08` | `evaluate_coach_command` | `current_1rm=118.0, prev_1rm=120.0, max_reps=10` | `"MAINTAIN 🛑"` |
| `RDY-01` | `evaluate_readiness` | `sleep=7.5, soreness=3, rhr=58` | `status="OPTIMAL"`, `deload_recommended=False` |
| `RDY-02` | `evaluate_readiness` | `sleep=4.5, soreness=9, rhr=78` | `status="DELOAD_OVERRIDE"`, `deload_recommended=True` |
| `BDG-01` | `calculate_budget_summary` | `entries=[("Chicken (₹)", 2000), ("Whey (₹)", 1500)]`, `cap=6000` | `total_spent=3500.0, non_supp_spent=2000.0, whey_spent=1500.0, remaining=4000.0, utilization_pct=33.3, status="ON TRACK"` |
| `BDG-02` | `calculate_budget_summary` | `entries=[]`, `cap=6000` | `total_spent=0.0, remaining=6000.0, utilization_pct=0.0, status="UPCOMING"` |
| `BDG-03` | `calculate_budget_summary` | `entries=[("Chicken (₹)", 4500), ("Eggs (₹)", 2000)]`, `cap=6000` | `non_supp_spent=6500.0, remaining=-500.0, utilization_pct=108.3, status="OVER BUDGET"` |

---

## 5. Workout Split Volume & Body Composition

| Vector ID | Function | Inputs | Expected Output |
| :--- | :--- | :--- | :--- |
| `VOL-01` | `compute_weekly_volume` | `DAY_1 (TRAINING): 4 sets Chest/Triceps`, `DAY_6 (REST): 4 sets Chest/Triceps` | `Chest: direct=4, eff=4.0 (Below MEV)`, `Triceps: direct=0, indirect=2.0, eff=2.0` (`DAY_6` excluded) |
| `VOL-02` | `compute_weekly_volume` | `12 direct sets Quads`, `0 indirect` | `eff=12.0`, `status="MAV (Optimal Hypertrophy)"` |
| `VOL-03` | `compute_weekly_volume` | `22 direct sets Back` | `eff=22.0`, `status="MRV (High Fatigue / Overreaching)"` |
| `VOL-04` | `estimate_session_minutes` | `REST` / `ACTIVE_RECOVERY` / `TRAINING (4 ex, 14 sets)` | `0` / `30` / `53` |
| `BODY-01` | `ymca_body_fat_pct` | `weight_kg=80.0, navel_in=32.0, chest_in=42.0` | `v_taper=1.31`, `body_fat_pct=11.3` |

---

## 6. Physical Bounds & Atwater Food Validators

| Vector ID | Inputs | Expected Validation Result |
| :--- | :--- | :--- |
| `VAL-01` | `carbs=40, fat=30, protein=31, kcal=564` | **FAIL** (mass conservation `101.0 > 100.5`) |
| `VAL-02` | `carbs=20, fat=10, protein=10, kcal=400` | **FAIL** (Atwater mismatch: expected `210`, reported `400`, diff `190 > max(45, 73.5)`) |
| `VAL-03` | `carbs=0, fat=0, protein=0, kcal=0, is_zero_cal_mineral=False, name="Mystery Powder"` | **FAIL** (zero-cal without mineral exemption) |
| `VAL-04` | `carbs=0, fat=0, protein=0, kcal=0, is_zero_cal_mineral=True, name="Mineral Water"` | **PASS** |
