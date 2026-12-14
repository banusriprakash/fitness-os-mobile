# Business Rules, Constraints & Validation Specification (`Banusriprakash_tracker_D365`)

This specification documents all enums, constants, thresholds, conditional formatting signals, and edge-case protections present in the workbook for implementation as **Pydantic validators** and **UI rules** in your Python FastAPI + mobile application.

-----

## 1\. All Enum / Dropdown Values

### Nutrition & Food Enums

| Domain                             | Field / Source                              | Allowed Values                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                           | Notes / Validators                                                                                                                                                                                   |
| :--------------------------------- | :------------------------------------------ | :------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | :--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Meal Slots**                     | `Meal Tracker!B1:F1` / `Macro Calculator!F` | `Pre-Workout`, `Breakfast`, `Lunch`, `Snack`, `Dinner`                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   | `Meal Tracker` uses wildcard matching `"Pre*"` and `"Snack*"` against `Macro Calculator!F`; checklist flags are `"Y"` / `"N"` (case-insensitive).                                                    |
| **Food Units (`unit_key`)**        | `Food_Units!C2:C175`                        | `piece`, `piece_large`, `half_piece`, `quarter`, `serving`, `plate`, `bowl`, `katori`, `katori_small`, `cup`, `cup_dry`, `fillet`, `cube`, `tbsp`                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        | `Macro Calculator` also accepts regex-matched units: `g`/`gram`, `ml`, `kg`/`kilogram`, `scoop`, `tsp`/`teaspoon`, `slice`, `portion`, `count`, `standard` (plus `davara`/`tumbler` in legacy rows). |
| **Food Prep / State (`Prep Tag`)** | `Food DB!I2:I1303`                          | `RAW / READY`, `COOKED`, `RAW`, `DEEP FRIED`, `PAN FRIED`, `ROASTED / BAKED`, `SYRUP SOAKED`                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                             | *Quirk:* Contains mixed-case `"Cooked"` on 1 row; normalize with `.upper()`. `Diet Matrix!D` uses `Food`, `Raw`, `Cooked`.                                                                           |
| **Food Region (`State`)**          | `Food DB!K2:K1303`                          | `North India`, `South India`, `West India`, `Pan-India`                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                  | *Schema Note:* Column is named `State` in `Food DB`, but stores **culinary region** rather than cooking state.                                                                                       |
| **Verification Badges**            | `Food DB!J2:J1303`                          | `VERIFIED`, `VERIFIED_REF`, `ESTIMATED_RESTAURANT`, `ESTIMATED_HOMEMADE`                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                 | *Quirk:* Contains mixed-case `"Verified"` on 25 rows; normalize with `.upper()`.                                                                                                                     |
| **Data Sources**                   | `Food DB!N2:N1303`                          | `RECIPE_CALC`, `IFCT_2017`, `USDA_FDC`, `LABEL`                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          | Optional attribution enum.                                                                                                                                                                           |
| **Food Categories**                | `Food DB!H2:H1303`                          | `Meats, Eggs & Fish`, `Staples & Grains`, `Dairy & Fats`, `Lentils & Dals`, `Fruits & Vegetables`, `Whey & Supplements`, `Cereals & Chocos`, `South Indian Tiffins`, `Sweets, Chocos & Snacks`, `Teas & Beverages`, `Mandi & Arabian`, `Cooking Oils & Fats`, `Spices & Masalas`, `Regional Breads`, `Sabzis & Curries`, `Millets & Grains`, `Snacks & Chaats`, `Seafood`, `Lean Meats`, `Eggs & Dairy`, `Plant Protein`, `Complex Carbs`, `Fruits & Berries`, `Vegetables`, `Nuts & Healthy Fats`, `Whey & Casein`, `Indo-Chinese`, `Andhra`, `Tamil Nadu`, `Chicken`, `Vegetarian`, `Rice`, `Bread`, `South Indian`, `Regional`, `Protein`, `Chettinad & Madurai Non-Veg`, `Tamil Millets`, `Tamil Snacks & Sweets`, `Street & Fried Snacks`, `Indian Sweets & Mithai`, `Indian Namkeen`, `Beverages`, `Roasted & Healthy Snacks`, `Bakery & Tea-Time` | Contains overlapping legacy & regional categories; recommended to normalize into parent categories + cuisine tags in PostgreSQL/SQLite.                                                              |

### Workout & Biometric Enums

| Domain                | Field / Source                                         | Allowed Values                                                                                       | Notes / Validators                                                                                                |
| :-------------------- | :----------------------------------------------------- | :--------------------------------------------------------------------------------------------------- | :---------------------------------------------------------------------------------------------------------------- |
| **Workout Split IDs** | `Split_Templates!A` / `User_Workout_Config!C`          | `PPL`, `BRO_SPLIT`, `UPPER_LOWER`, `FULL_BODY`, `ARNOLD`, `PHUL`, `PHAT`, `CUSTOM`                   | Default active split is `PPL`.                                                                                    |
| **Day Types**         | `Split_Templates!F` / `User_Workout_Config!F`          | `TRAINING`, `REST`, `ACTIVE_RECOVERY`                                                                | Only `TRAINING` days count toward weekly muscle volume.                                                           |
| **Muscle Groups**     | `Calc_Workout_Volume!A` / `User_Workout_Exercises!E:F` | `Chest`, `Back`, `Shoulders`, `Biceps`, `Triceps`, `Quads`, `Hamstrings`, `Glutes`, `Calves`, `Core` | `Split_Templates` also uses `Mobility / Cardio` for `REST` / `ACTIVE_RECOVERY` days.                              |
| **Intensity Types**   | `User_Workout_Exercises!J`                             | `RPE`, `RIR`                                                                                         | `%1RM` is not currently used in `User_Workout_Exercises`; `Workout Log` computes `Estimated 1RM (kg)` separately. |
| **Workout Status**    | `Daily Log!E` (Data Validation)                        | `Completed`, `Rest`, `Skipped`                                                                       | Dropdown with arrow UI.                                                                                           |
| **Soreness Scale**    | `Daily Log!N` (Data Validation)                        | `1`, `2`, `3`, `4`, `5`, `6`, `7`, `8`, `9`, `10`                                                    | Integer `1–10` dropdown.                                                                                          |
| **Digestion Status**  | `Daily Log!O` (Data Validation)                        | `Good`, `Fair`, `Bad`, `Bloated`                                                                     | Dropdown with arrow UI.                                                                                           |
| **Plan Status**       | `User_Workout_Config!B`                                | `PLAN_INIT`                                                                                          | Initialization state flag.                                                                                        |

### Budget Enums

| Domain                | Field / Source                                            | Allowed Values                                                     | Notes / Validators                                                                       |
| :-------------------- | :-------------------------------------------------------- | :----------------------------------------------------------------- | :--------------------------------------------------------------------------------------- |
| **Budget Categories** | `Mobile Hub!B16` (Chip Dropdown) / `Budget Tracker!B1:F1` | `Chicken (₹)`, `Eggs (₹)`, `Oats/Rice (₹)`, `Whey (₹)`, `Misc (₹)` | `Monthly Budget Audit` uses `Oats / Rice (₹)` and `Whey / Supps (₹)` as display headers. |

-----

## 2\. Global Constants & User Targets

### `Global_Config` (`A2:D9`) & `Lifetime Dashboard` (`D2:F8`)

| Constant / Setting Key       | Value                        | Unit      | Source                                          | Pydantic / App Rule                                                                                                                                                                         |
| :--------------------------- | :--------------------------- | :-------- | :---------------------------------------------- | :------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `start_weight_kg`            | `80`                         | `kg`      | `Global_Config!B2`                              | Fallback starting weight is `80` (if `kg`) or `175` (if `lbs`) in `Lifetime Dashboard!B3`.                                                                                                  |
| `target_weight_kg`           | `70`                         | `kg`      | `Global_Config!B3`                              | Goal bodyweight.                                                                                                                                                                            |
| `kcal_target`                | `2100`                       | `kcal`    | `Global_Config!B4`                              | Also displayed in `Mobile Hub!B7`.                                                                                                                                                          |
| `protein_target_g`           | `130`                        | `g`       | `Global_Config!B5`                              | Also displayed in `Mobile Hub!B7`.                                                                                                                                                          |
| `carbs_target_g`             | `265`                        | `g`       | `Global_Config!B6`                              | Daily carbohydrate target.                                                                                                                                                                  |
| `fat_target_g`               | `58`                         | `g`       | `Global_Config!B7`                              | Daily fat target.                                                                                                                                                                           |
| `soya_chunks_max_g`          | `50`                         | `g`       | `Global_Config!B8`                              | **Dietary Cap:** Maximum recommended daily soya chunks intake (`<= 50g/day`).                                                                                                               |
| `lifting_unit`               | `LBS`                        | `unit`    | `Global_Config!B9`                              | **Conflict Flag:** `Global_Config!B9` specifies `LBS` (and `User_Workout_Exercises` stores `LBS`), whereas `Lifetime Dashboard!F5` (`Lift Unit`) shows `kg` and `Workout Log` logs in `kg`. |
| `Weight Unit` / `Unit Mode`  | `kg` / `Metric (kg)`         | `unit`    | `Lifetime Dashboard!F2:F3`                      | Toggles `Metric (kg)` vs `Imperial (lbs)`.                                                                                                                                                  |
| `Gender` / `Height` / `Age`  | `male` / `169` cm / `23` yrs | \-        | `Lifetime Dashboard!D2`, `F6:F7`                | Athlete profile constants.                                                                                                                                                                  |
| `Program Start Date (Day 1)` | `2026-12-12`                 | `date`    | `Daily Log!B2` / `Lifetime Dashboard!D3`        | Anchors all 365 days, 52 budget weeks, and 13 monthly audit periods.                                                                                                                        |
| `Monthly Grocery Budget Cap` | `6000.00`                    | `INR (₹)` | `Budget Tracker!H2` / `Monthly Budget Audit!A5` | Resets on the 1st of each calendar month (`Annual Cap: ₹78,000` over 13 rows). Applies to non-supplement groceries (`Whey (₹)` is added back).                                              |

-----

## 3\. Threshold & Trigger Rules

### A. Workout & Hypertrophy Rules

1.  **Workout Log Coach Command (`Workout Log!P2:P1660`):**
      - If `Estimated 1RM (kg) == 0`: `"MAINTAIN 🛑"`
      - Else if `Previous Est 1RM (kg)` is numeric:
          - `Estimated 1RM > Previous Est 1RM` $\\rightarrow$ **`"UP WEIGHT 🚀"`**
          - Otherwise $\\rightarrow$ **`"MAINTAIN 🛑"`**
      - Else (first-ever logged session for exercise):
          - `MAX(Set 1..4 Reps) >= 8` $\\rightarrow$ **`"UP WEIGHT 🚀"`**
          - Otherwise $\\rightarrow$ **`"MAINTAIN 🛑"`**
2.  **Effective Weekly Volume & RP/Israetel Landmarks (`Calc_Workout_Volume!A2:F11`):**
      - $\\text{Effective Sets} = \\text{Direct Sets} \\times 1.0 + \\text{Indirect Sets} \\times 0.5$ (only `day_type == "TRAINING"` days).
      - `eff_sets == 0` $\\rightarrow$ `"No Volume Logged"`
      - `0 < eff_sets < 6` $\\rightarrow$ `"Below MEV (Maintenance)"`
      - `6 <= eff_sets < 10` $\\rightarrow$ `"MEV (Minimum Effective)"`
      - `10 <= eff_sets <= 20` $\\rightarrow$ `"MAV (Optimal Hypertrophy)"` *(Target Landmark)*
      - `eff_sets > 20` $\\rightarrow$ `"MRV (High Fatigue / Overreaching)"`
3.  **Legacy Weekly Volume Thresholds (`Workout Routine!E3:E8`):**
      - `Weekly Sets < 10` $\\rightarrow$ `"Sub-optimal / Low Volume ⚠️"`
      - `10 <= Weekly Sets <= 20` $\\rightarrow$ `"Optimal Hypertrophy Zone 🟢"`
      - `Weekly Sets > 20` $\\rightarrow$ `"High / Maximum Volume 🟡"`
4.  **Relative Strength Tiers (`Strength Benchmarks!J2:J14`):**
      - Evaluates **Flat DB Bench Press 1RM / Bodyweight (kg)** when both are `> 0`:
          - `Ratio >= 1.25` $\\rightarrow$ `"Elite 🏆"`
          - `Ratio >= 1.00` $\\rightarrow$ `"Advanced 🥇"`
          - `Ratio >= 0.75` $\\rightarrow$ `"Intermediate 🟢"`
          - `Ratio < 0.75` $\\rightarrow$ `"Novice 🟡"`
          - Missing logs $\\rightarrow$ `"Pending Logs ⏳"`
5.  **Estimated Session Time (`Workout_Plan!G2:G8`):**
      - `day_type == "REST"` $\\rightarrow$ `0` min
      - `day_type == "ACTIVE_RECOVERY"` $\\rightarrow$ `30` min
      - `day_type == "TRAINING"` $\\rightarrow$ `round(TotalSets * 3.2 + ExerciseCount * 2)` min

### B. Readiness & Compliance Rules (`Daily Log!Q:U`)

  - **Sheet-Side Status:** Columns `Readiness`, `Compliance`, `AI Action`, `Abs Weeks`, and `Alert` (`Daily Log!Q1:U1`) have **no active spreadsheet formulas** in `Q2:U366` (they are reserved for the app/UI layer).
  - **Recommended Backend Implementation:** Implement CNS Readiness / Deload alerts in FastAPI using `Sleep (hrs)`, `Soreness (1-10)`, `Resting HR`, and `Digestion`, and Compliance % from `Cal. Diff` / `Protein Gap` / `Workout`.

### C. Nutrition & `Food DB` Integrity Rules (`DB_Audit_Report!A2:F2`)

1.  **Physical Mass Conservation:** `Carbs + Fat + Protein <= 100.5 g` per 100g reference; otherwise flags `"Failed physical bounds (Sum=Xg > 100.5g)"`.
2.  **Atwater Energy Tolerance:** $\\text{Expected kcal} = 4C + 9F + 4P$. Flags `"Atwater energy mismatch"` if $|\\text{kcal} - \\text{Expected}| \> \\max(45,; 0.35 \\times \\text{Expected})$ (skipped when `kcal == 0` and `macro_sum == 0`).
3.  **Zero-Calorie Mineral Exemption:** Entries with `macro_sum == 0` and `kcal == 0` fail unless `Is_Zero_Cal_Mineral == TRUE` OR name matches regex `salt|water|namak|zero sugar|diet|sugarfree|black \(zero`.
4.  **Unit Resolution Fallback Bounds (`Macro Calculator!D2:E18`):**
      - `scoop`: uses `Base Gram Weight` if `20 <= base_g <= 50`, else `30g`.
      - `tbsp`: uses `Base Gram Weight` if `10 <= base_g <= 25`, else `14g`.
      - `katori` / `bowl` / `cup`: uses `Base Gram Weight` if `base_g > 50`, else `150g`.
      - `tsp`: fixed `5g`; `kg`: `1000g`; `g`/`ml`: `1g`.
5.  **Cooked Yield Multiplier (`Diet Matrix!E2:F8`):** Applies a `0.4x` factor when `Type == "Cooked"` is logged against a raw dry food (`Food DB` `Prep Tag != "COOKED"`).

### D. Budget Status Triggers (`Monthly Budget Audit!M9:M21` & `Mobile Hub!B11`)

  - `Total Spend == 0` $\\rightarrow$ `"UPCOMING"`
  - `0 < Total Spend <= Baseline Budget (₹6,000)` $\\rightarrow$ `"ON TRACK"`
  - `Total Spend > Baseline Budget (₹6,000)` $\\rightarrow$ `"OVER BUDGET"`

-----

## 4\. Conditional Formatting Signals

### Active Sheet Conditional Formatting (`Monthly Budget Audit!M9:M22`)

| Status Value      | Background Color       | Text Color & Style               | Meaning                                                 |
| :---------------- | :--------------------- | :------------------------------- | :------------------------------------------------------ |
| **`ON TRACK`**    | Soft Green (`#D4E8D1`) | Dark Green (`#1D461F`), **Bold** | Monthly non-supplement spend is `> ₹0` and `<= ₹6,000`. |
| **`OVER BUDGET`** | Soft Red (`#FBE8E6`)   | Dark Red (`#C4211F`), **Bold**   | Monthly spend exceeded `₹6,000`.                        |
| **`UPCOMING`**    | Light Gray (`#F0F2F4`) | Muted Gray (`#5E6267`), *Italic* | Future or zero-spend month (`Total Spend == ₹0`).       |

### Formula-Driven Visual & Emoji Signals

| Location                           | Signal / Hex                           | Trigger Condition                                                                                   |
| :--------------------------------- | :------------------------------------- | :-------------------------------------------------------------------------------------------------- |
| **`Mobile Hub!B11` Sparkline**     | Emerald (`#10B981`) vs Red (`#EF4444`) | Bar turns `#EF4444` when `Current Month Spend > ₹6,000`, otherwise `#10B981`.                       |
| **`Workout Log!P` (Coach)**        | `UP WEIGHT 🚀` / `MAINTAIN 🛑`           | Signals progressive overload readiness vs hold weight.                                              |
| **`Workout Routine!E` (Volume)**   | `🟢` / `🟡` / `⚠️`                       | `10–20` sets (`🟢`), `>20` sets (`🟡`), `<10` sets (`⚠️`).                                            |
| **`Strength Benchmarks!J` (Tier)** | `🏆` / `🥇` / `🟢` / `🟡` / `⏳`            | Elite (`>=1.25x`), Advanced (`>=1.0x`), Intermediate (`>=0.75x`), Novice (`<0.75x`), Pending (`⏳`). |

-----

## 5\. Known Data Quirks Fixed in Prototype (Preserve in Mobile App)

1.  **Text-Formatted Rep Ranges (`"6-8"`, `"8-10"`, `"12-15"`):**
      - `Workout Log!F2` wraps `Target Reps` in `TO_TEXT(...)` so Google Sheets does not auto-parse `"6-8"` or `"10-12"` as calendar dates (e.g., June 8 or Oct 12).
      - **App Rule:** Store as `target_reps_min: int` and `target_reps_max: int` (or string with explicit regex `^\d+(-\d+)?$`).
2.  **Excluding `REST` & `ACTIVE_RECOVERY` Days from Weekly Volume:**
      - `Calc_Workout_Volume` filters `User_Workout_Config` strictly on `day_type == "TRAINING"` before summing `User_Workout_Exercises` sets, ensuring exercises assigned to `DAY_6` (marked `REST` in `User_Workout_Config`) do not inflate weekly volume.
3.  **Excluding `0 kcal` / Unlogged Days from Averages & Trends:**
      - `Daily Log!G` and `J` convert `0` totals from `Meal Tracker` into `""` (`null`), and `Lifetime Dashboard!B4, B6, B7, B8` explicitly filter `> 0` and `ISNUMBER(...)` so unlogged future days do not drag averages toward zero.
4.  **Single Weigh-In Regression Guard:**
      - `Lifetime Dashboard!B6` checks `ROWS(subset) < 2` before calling `SLOPE(w, t)` to prevent `#DIV/0!` when only 1 weigh-in exists. *(Note: `FILTER` should also be wrapped in `IFERROR` when 0 weigh-ins exist.)*
5.  **Rolling Window Caps:**
      - `Lifetime Dashboard!B6` caps weekly weight-trend regression to the **last 28 valid weigh-ins**, and `B7:B8` cap rolling macro averages to the **last 7 non-zero days**.
6.  **Non-Supplement Grocery Isolation (`Budget Tracker!H2`):**
      - `Whey (₹)` (`col E`) is added back into `Monthly Rem.` (`6000 + N(E2) - G2`) so supplement purchases do not eat into the `₹6,000/month` whole-food grocery cap.
7.  **Legacy Text-Escaped Formulas & Mixed Units to Fix During Migration:**
      - `Macro Calculator!D114:E173` have leading apostrophes (`'=IF(...)`) preventing evaluation.
      - `Body Measurements!I2:I28` applies the **Imperial (lbs)** YMCA body-fat formula directly to `Daily Log!C` (**kg**); convert `kg * 2.20462` in the backend.
      - `User_Workout_Exercises` stores `target_load_lbs` (`LBS`) while `Workout Log` records `Weight (kg)` (`KG`); standardize unit conversion in the API layer.
