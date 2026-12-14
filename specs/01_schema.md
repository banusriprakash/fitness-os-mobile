# Database Schema Specification & Mobile App Migration Plan**Target Architecture:** Python FastAPI + SQLite / PostgreSQL  
**Role:** Staff Database Architect Analysis-----## 1\. System Data Architecture & Tab Classifications


| Tab / Table Name                          | Classification      | Primary Entity / Purpose                                                                          |
| :---------------------------------------- | :------------------ | :------------------------------------------------------------------------------------------------ |
| **`Food_DB`**                             | `STATIC_REFERENCE`  | Master food item catalog containing base weights, macros, calories, and metadata tags.            |
| **`Food_Units`**                          | `STATIC_REFERENCE`  | Serving unit sizes and gram conversion rules for canonical food items.                            |
| **`Food_Synonyms`**                       | `STATIC_REFERENCE`  | Alternate/regional names and dish lookup terms mapped to canonical food IDs.                      |
| **`User_Workout_Config`**                 | `USER_CONFIG`       | Master routine split template configuration (e.g., Push/Pull/Legs day order and muscle targets).  |
| **`User_Workout_Exercises`**              | `USER_CONFIG`       | Target exercise configuration per workout day, including prescribed target sets, reps, and loads. |
| **`Daily_Log`**                           | `TRANSACTIONAL_LOG` | Daily macro, body weight, sleep, readiness, recovery, and wellness metrics tracking.              |
| **`Workout_Log`**                         | `TRANSACTIONAL_LOG` | Recorded workout execution logs detailing sets, reps, load, tonnage, and coaching commands.       |
| **`Nutrition_History`**                   | `TRANSACTIONAL_LOG` | Granular per-meal food logging history with timestamps and portion quantities.                    |
| **`Fitness_Workout_Tracker_Workout_Log`** | `TRANSACTIONAL_LOG` | Uninitialized / staging template tab (identical schema to `Workout_Log`).                         |



-----## 2\. Key Data Discrepancies & Refactoring Flags1.  **Mixed Load Units Discrepancy (`KG` vs `LBS`)**:
    
      - **Body weight & Logged workout weight**: `Daily_Log.Weight (kg)` and `Workout_Log.Set X Weight (kg)` store values in **Kilograms (KG)**.
      - **Target exercise load**: `User_Workout_Exercises.target_load_lbs` and `load_unit` explicitly define loads in **Pounds (LBS)**.
      - *Backend Recommendation:* Standardize all weight entries in the database to a single float representation in `kg` or store an explicit `load_unit` column per entry with automated API conversion.

2.  **Text-Formatted Numeric Rep Ranges**:
    
      - `User_Workout_Exercises.target_reps` and `Workout_Log.Target Reps` store hyphenated text ranges (e.g., `"6-8"`, `"8-10"`, `"12-15"`).
      - *Backend Recommendation:* Refactor into two separate integer columns: `target_reps_min` (INT) and `target_reps_max` (INT) for database validation and querying.

3.  **String Null Placeholders in Numeric Columns**:
    
      - `Workout_Log` uses hyphen strings (`"-"`) for missing numerical values (e.g., `Previous Weight (kg)`, `Previous Est 1RM (kg)`).
      - *Backend Recommendation:* Map `"-"` to SQL `NULL` (`None` in Pydantic models).

4.  **Wide Table Set Storage vs. Normalized Relational Schema**:
    
      - `Workout_Log` stores sets flat across columns (`Set 1 Weight`, `Set 1 Reps` ... `Set 4 Reps`).
      - *Backend Recommendation:* Normalize in PostgreSQL/SQLite into a child table `workout_log_sets` (`log_id`, `set_number`, `weight_kg`, `reps`).-----## 3\. Global Relationship Map``` text
[Food_Synonyms]
   └── target_canonical  ──>  [Food_Units.food_id]
                                     │
                                canonical_name
                                     │
                                     ▼
                                [Food_DB] (Food Name)
                                     ▲
                                     │
                             Food (canonical name)
                                     │
                           [Nutrition_History] ── Date ──┐
                                                         │
                                                         ▼
[User_Workout_Config] ── day_id ──> [User_Workout_Exercises]  [Daily_Log] (Date)
       │                                     │               ▲
   day_label                           exercise_name         │
       │                                     │              Date
       ▼                                     ▼               │
┌────────────────────────────────────────────────────────────┘
└──────────────────────────> [Workout_Log]

```  - `Food_Units.canonical_name` $\\rightarrow$ `Food_DB.Food Name` *(1:N - Each canonical food in Food DB has multiple standard serving unit conversions)*
  - `Food_Synonyms.target_canonical` $\\rightarrow$ `Food_Units.food_id` / `Food_DB.Food Name` *(N:1 - Maps regional dish terms to canonical food entries)*
  - `Nutrition_History.Food` $\\rightarrow$ `Food_DB.Food Name` *(N:1 - Connects logged food intake entries to master food data)*
  - `Nutrition_History.Date` $\\rightarrow$ `Daily_Log.Date` *(N:1 - Aggregates daily nutritional logs to daily tracking summary)*
  - `User_Workout_Exercises.day_id` $\\rightarrow$ `User_Workout_Config.day_id` *(N:1 - Connects exercises to routine workout days)*
  - `Workout_Log.Date` $\\rightarrow$ `Daily_Log.Date` *(N:1 - Links workout execution to daily log summary)*
  - `Workout_Log.Split` $\\rightarrow$ `User_Workout_Config.day_label` *(N:1 - Links workout session to planned day config)*
  - `Workout_Log.Exercise` $\\rightarrow$ `User_Workout_Exercises.exercise_name` *(N:1 - Tracks logged exercise against routine specification)*-----## 4\. Tab Specifications & Markdown Schemas### 4.1 Tab: `Food_DB`  - **Classification:** `STATIC_REFERENCE`


| Column Letter | Exact Header              | Inferred Data Type | Unit     | Nullable? | Primary/Foreign Key Link                                              | Description                                                            |
| :-----------: | :------------------------ | :----------------- | :------: | :-------: | :-------------------------------------------------------------------- | :--------------------------------------------------------------------- |
| **A**         | `Food Name`               | `text`             | \-       | **No**    | **PK** / FK -\> `Food_Units.canonical_name`, `Nutrition_History.Food` | Primary canonical name of the food item                                |
| **B**         | `Default Unit (g/ml/pcs)` | `text`             | g/ml/pcs | **No**    | \-                                                                    | Default portion descriptor string (e.g. `100g`, `100g (1 unit = 30g)`) |
| **C**         | `Carbs (g)`               | `float`            | g        | **No**    | \-                                                                    | Carbohydrates per base weight                                          |
| **D**         | `Fat (g)`                 | `float`            | g        | **No**    | \-                                                                    | Fat content per base weight                                            |
| **E**         | `Protein (g)`             | `float`            | g        | **No**    | \-                                                                    | Protein content per base weight                                        |
| **F**         | `Calories (kcal)`         | `float`            | kcal     | **No**    | \-                                                                    | Total calories per base weight                                         |
| **G**         | `Base Gram Weight`        | `float`            | g        | **No**    | \-                                                                    | Reference base weight in grams or milliliters                          |
| **H**         | `Category Tag`            | `enum`             | \-       | **No**    | \-                                                                    | Food category (`Meats, Eggs & Fish`, `Staples & Grains`, etc.)         |
| **I**         | `Prep Tag`                | `enum`             | \-       | **No**    | \-                                                                    | Preparation state (`RAW / READY`, `COOKED`, `DEEP FRIED`, etc.)        |
| **J**         | `Verification Status`     | `enum`             | \-       | **No**    | \-                                                                    | Quality status (`VERIFIED`, `ESTIMATED_RESTAURANT`, etc.)              |
| **K**         | `State`                   | `enum`             | \-       | **Yes**   | \-                                                                    | Regional Indian origin (`North India`, `South India`, `Pan-India`)     |
| **L**         | `Prep_Method`             | `text`             | \-       | **Yes**   | \-                                                                    | Specific cooking method (`Tandoor`, `Restaurant Gravy`)                |
| **M**         | `Fiber_100g`              | `float`            | g        | **Yes**   | \-                                                                    | Dietary fiber per 100g                                                 |
| **N**         | `Data_Source`             | `enum`             | \-       | **Yes**   | \-                                                                    | Source dataset code (`RECIPE_CALC`, `IFCT_2017`, `USDA_FDC`)           |
| **O**         | `Is_Zero_Cal_Mineral`     | `bool`             | \-       | **Yes**   | \-                                                                    | Flag for zero-calorie water/mineral entries                            |



#### Representative Sample Rows (2 Rows)``` json
[
  {"Food Name": "Chicken", "Default Unit (g/ml/pcs)": "100g", "Carbs (g)": 0.0, "Fat (g)": 3.6, "Protein (g)": 25.0, "Calories (kcal)": 132.0, "Base Gram Weight": 100.0, "Category Tag": "Meats, Eggs & Fish", "Prep Tag": "RAW / READY", "Verification Status": "VERIFIED", "State": null, "Prep_Method": null, "Fiber_100g": null, "Data_Source": null, "Is_Zero_Cal_Mineral": null},
  {"Food Name": "Rice (Cooked)", "Default Unit (g/ml/pcs)": "100g", "Carbs (g)": 28.2, "Fat (g)": 0.3, "Protein (g)": 4.0, "Calories (kcal)": 150.0, "Base Gram Weight": 100.0, "Category Tag": "Staples & Grains", "Prep Tag": "COOKED", "Verification Status": "VERIFIED", "State": null, "Prep_Method": null, "Fiber_100g": null, "Data_Source": null, "Is_Zero_Cal_Mineral": null}
]

```-----### 4.2 Tab: `Food_Units`  - **Classification:** `STATIC_REFERENCE`


| Column Letter | Exact Header     | Inferred Data Type | Unit | Nullable? | Primary/Foreign Key Link                                     | Description                                                    |
| :-----------: | :--------------- | :----------------- | :--: | :-------: | :----------------------------------------------------------- | :------------------------------------------------------------- |
| **A**         | `food_id`        | `text`             | \-   | **No**    | **PK** (Composite) / FK -\> `Food_Synonyms.target_canonical` | Unique standard food code identifier (e.g. `IND_CHK_001`)      |
| **B**         | `canonical_name` | `text`             | \-   | **No**    | FK -\> `Food_DB.Food Name`                                   | Exact matching food name in master Food DB                     |
| **C**         | `unit_key`       | `enum`             | \-   | **No**    | **PK** (Composite)                                           | Portion key identifier (`piece`, `quarter`, `serving`, `bowl`) |
| **D**         | `unit_label`     | `text`             | \-   | **No**    | \-                                                           | Human readable unit label with mass (`Piece (120g)`)           |
| **E**         | `grams_per_unit` | `float`            | g    | **No**    | \-                                                           | Equivalent mass in grams for 1 unit                            |
| **F**         | `prep_method`    | `text`             | \-   | **No**    | \-                                                           | Cooking/preparation style                                      |



#### Representative Sample Rows (2 Rows)``` json
[
  {"food_id": "IND_CHK_001", "canonical_name": "Tandoori Chicken (Skinless Edible)", "unit_key": "piece", "unit_label": "Piece (120g)", "grams_per_unit": 120.0, "prep_method": "Tandoor"},
  {"food_id": "IND_CHK_001", "canonical_name": "Tandoori Chicken (Skinless Edible)", "unit_key": "quarter", "unit_label": "Quarter (240g)", "grams_per_unit": 240.0, "prep_method": "Tandoor"}
]

```-----### 4.3 Tab: `Food_Synonyms`  - **Classification:** `STATIC_REFERENCE`


| Column Letter | Exact Header       | Inferred Data Type | Unit | Nullable? | Primary/Foreign Key Link                          | Description                                                         |
| :-----------: | :----------------- | :----------------- | :--: | :-------: | :------------------------------------------------ | :------------------------------------------------------------------ |
| **A**         | `synonym_term`     | `text`             | \-   | **No**    | **PK**                                            | Alternate, regional, or colloquial search term                      |
| **B**         | `target_canonical` | `text`             | \-   | **No**    | FK -\> `Food_Units.food_id` / `Food_DB.Food Name` | Target canonical identifier or food name reference                  |
| **C**         | `scope`            | `enum`             | \-   | **No**    | \-                                                | Match resolution scope (`DISH_ID`, `TOKEN`)                         |
| **D**         | `region`           | `enum`             | \-   | **No**    | \-                                                | Cultural/regional origin (`North India`, `Tamil Nadu`, `Karnataka`) |



#### Representative Sample Rows (2 Rows)``` json
[
  {"synonym_term": "murgh makhani", "target_canonical": "IND_CHK_004", "scope": "DISH_ID", "region": "North India"},
  {"synonym_term": "thayir sadam", "target_canonical": "IND_RCE_006", "scope": "DISH_ID", "region": "Tamil Nadu"}
]

```-----### 4.4 Tab: `User_Workout_Config`  - **Classification:** `USER_CONFIG`


| Column Letter | Exact Header        | Inferred Data Type | Unit | Nullable? | Primary/Foreign Key Link                        | Description                                       |
| :-----------: | :------------------ | :----------------- | :--: | :-------: | :---------------------------------------------- | :------------------------------------------------ |
| **A**         | `day_id`            | `text`             | \-   | **No**    | **PK** / FK -\> `User_Workout_Exercises.day_id` | Master workout day key (e.g. `DAY_1`)             |
| **B**         | `plan_status`       | `enum`             | \-   | **No**    | \-                                              | Routine status code (`PLAN_INIT`)                 |
| **C**         | `template_id`       | `enum`             | \-   | **No**    | \-                                              | Routine split template identifier (`PPL`)         |
| **D**         | `day_order`         | `int`              | \-   | **No**    | \-                                              | Day sequence order (1..7)                         |
| **E**         | `day_label`         | `text`             | \-   | **No**    | FK -\> `Daily_Log.Workout`, `Workout_Log.Split` | Workout split title (e.g. `Push A (Chest Focus)`) |
| **F**         | `day_type`          | `enum`             | \-   | **No**    | \-                                              | Day category (`TRAINING`, `REST`)                 |
| **G**         | `muscle_groups_csv` | `text`             | \-   | **No**    | \-                                              | Targeted muscle groups comma-separated list       |



#### Representative Sample Rows (2 Rows)``` json
[
  {"day_id": "DAY_1", "plan_status": "PLAN_INIT", "template_id": "PPL", "day_order": 1, "day_label": "Push A (Chest Focus)", "day_type": "TRAINING", "muscle_groups_csv": "Chest, Shoulders, Triceps"},
  {"day_id": "DAY_2", "plan_status": "PLAN_INIT", "template_id": "PPL", "day_order": 2, "day_label": "Pull A (Width & Rear Delt)", "day_type": "TRAINING", "muscle_groups_csv": "Back, Biceps, Shoulders"}
]

```-----### 4.5 Tab: `User_Workout_Exercises`  - **Classification:** `USER_CONFIG`


| Column Letter | Exact Header       | Inferred Data Type | Unit  | Nullable? | Primary/Foreign Key Link            | Description                                             |
| :-----------: | :----------------- | :----------------- | :---: | :-------: | :---------------------------------- | :------------------------------------------------------ |
| **A**         | `exercise_id`      | `text`             | \-    | **No**    | **PK**                              | Planned exercise identifier (e.g. `EX_1`)               |
| **B**         | `day_id`           | `text`             | \-    | **No**    | FK -\> `User_Workout_Config.day_id` | Assigned workout day key                                |
| **C**         | `exercise_order`   | `int`              | \-    | **No**    | \-                                  | Order index within the workout session                  |
| **D**         | `exercise_name`    | `text`             | \-    | **No**    | FK -\> `Workout_Log.Exercise`       | Standard exercise name                                  |
| **E**         | `primary_muscle`   | `enum`             | \-    | **No**    | \-                                  | Primary targeted muscle group                           |
| **F**         | `secondary_muscle` | `enum`             | \-    | **Yes**   | \-                                  | Secondary muscle group involved                         |
| **G**         | `target_sets`      | `int`              | sets  | **No**    | \-                                  | Target set count                                        |
| **H**         | `target_reps`      | `text`             | reps  | **No**    | \-                                  | *Range Flag:* Rep range string (e.g. `"6-8"`, `"8-10"`) |
| **I**         | `target_load_lbs`  | `float`            | lbs   | **No**    | \-                                  | *Unit Flag:* Target exercise weight explicitly in LBS   |
| **J**         | `intensity_type`   | `enum`             | \-    | **No**    | \-                                  | Intensity prescription metric (`RPE`, `RIR`)            |
| **K**         | `intensity_target` | `float`            | scale | **No**    | \-                                  | Target RPE/RIR numerical value (e.g. `8.5`, `1.0`)      |
| **L**         | `load_unit`        | `enum`             | unit  | **No**    | \-                                  | Weight unit marker (`LBS`)                              |



#### Representative Sample Rows (2 Rows)``` json
[
  {"exercise_id": "EX_1", "day_id": "DAY_1", "exercise_order": 1, "exercise_name": "Smith Machine Chest Press", "primary_muscle": "Chest", "secondary_muscle": "Triceps", "target_sets": 4, "target_reps": "6-8", "target_load_lbs": 150.0, "intensity_type": "RPE", "intensity_target": 8.5, "load_unit": "LBS"},
  {"exercise_id": "EX_2", "day_id": "DAY_1", "exercise_order": 2, "exercise_name": "Seated Smith Overhead Press", "primary_muscle": "Shoulders", "secondary_muscle": "Triceps", "target_sets": 3, "target_reps": "8-10", "target_load_lbs": 120.0, "intensity_type": "RPE", "intensity_target": 8.0, "load_unit": "LBS"}
]

```-----### 4.6 Tab: `Daily_Log`  - **Classification:** `TRANSACTIONAL_LOG`


| Column Letter | Exact Header            | Inferred Data Type | Unit  | Nullable? | Primary/Foreign Key Link                                     | Description                             |
| :-----------: | :---------------------- | :----------------- | :---: | :-------: | :----------------------------------------------------------- | :-------------------------------------- |
| **A**         | `Day`                   | `int`              | day   | **No**    | \-                                                           | Program day sequence index (1..365)     |
| **B**         | `Date`                  | `date`             | \-    | **No**    | **PK** / FK -\> `Workout_Log.Date`, `Nutrition_History.Date` | Calendar date (`YYYY-MM-DD`)            |
| **C**         | `Weight (kg)`           | `float`            | kg    | **Yes**   | \-                                                           | *Unit Flag:* Measured body weight in KG |
| **D**         | `Steps`                 | `int`              | steps | **Yes**   | \-                                                           | Total step count                        |
| **E**         | `Workout`               | `text`             | \-    | **Yes**   | FK -\> `User_Workout_Config.day_label`                       | Workout routine label executed          |
| **F**         | `Protein Target`        | `float`            | g     | **Yes**   | \-                                                           | Prescribed target daily protein intake  |
| **G**         | `Protein Taken`         | `float`            | g     | **Yes**   | \-                                                           | Actual protein consumed                 |
| **H**         | `Protein Gap`           | `float`            | g     | **Yes**   | \-                                                           | Protein difference (`Target - Taken`)   |
| **I**         | `Cal. Target`           | `float`            | kcal  | **Yes**   | \-                                                           | Prescribed target daily calories        |
| **J**         | `Cal. Taken`            | `float`            | kcal  | **Yes**   | \-                                                           | Actual calories consumed                |
| **K**         | `Cal. Diff`             | `float`            | kcal  | **Yes**   | \-                                                           | Calorie differential (`Target - Taken`) |
| **L**         | `Sleep (hrs)`           | `float`            | hrs   | **Yes**   | \-                                                           | Total sleep hours recorded              |
| **M**         | `Water (L)`             | `float`            | L     | **Yes**   | \-                                                           | Daily water intake in Liters            |
| **N**         | `Soreness (1-10)`       | `int`              | 1-10  | **Yes**   | \-                                                           | Self-reported muscle soreness rating    |
| **O**         | `Digestion`             | `text`             | scale | **Yes**   | \-                                                           | Digestion status/quality rating         |
| **P**         | `Resting HR`            | `int`              | bpm   | **Yes**   | \-                                                           | Resting heart rate in beats per minute  |
| **Q**         | `Readiness`             | `float`            | score | **Yes**   | \-                                                           | Readiness for training score            |
| **R**         | `Compliance`            | `float`            | %     | **Yes**   | \-                                                           | Program compliance percentage           |
| **S**         | `AI Action`             | `text`             | \-    | **Yes**   | \-                                                           | Automated decision / advice text        |
| **T**         | `Abs Weeks`             | `float`            | weeks | **Yes**   | \-                                                           | Abdominal progression index week        |
| **U**         | `Alert`                 | `text`             | \-    | **Yes**   | \-                                                           | Alert flag or milestone marker          |
| **V**         | `Daily Notes / Journal` | `text`             | \-    | **Yes**   | \-                                                           | Free-text daily athlete journal notes   |



#### Representative Sample Rows (2 Rows)``` json
[
  {"Day": 1, "Date": "2026-12-12", "Weight (kg)": null, "Steps": null, "Workout": null, "Protein Target": null, "Protein Taken": null, "Protein Gap": null, "Cal. Target": null, "Cal. Taken": null, "Cal. Diff": null, "Sleep (hrs)": null, "Water (L)": null, "Soreness (1-10)": null, "Digestion": null, "Resting HR": null, "Readiness": null, "Compliance": null, "AI Action": null, "Abs Weeks": null, "Alert": null, "Daily Notes / Journal": null},
  {"Day": 2, "Date": "2026-12-13", "Weight (kg)": null, "Steps": null, "Workout": null, "Protein Target": null, "Protein Taken": null, "Protein Gap": null, "Cal. Target": null, "Cal. Taken": null, "Cal. Diff": null, "Sleep (hrs)": null, "Water (L)": null, "Soreness (1-10)": null, "Digestion": null, "Resting HR": null, "Readiness": null, "Compliance": null, "AI Action": null, "Abs Weeks": null, "Alert": null, "Daily Notes / Journal": null}
]

```-----### 4.7 Tab: `Workout_Log`  - **Classification:** `TRANSACTIONAL_LOG`


| Column Letter | Exact Header            | Inferred Data Type | Unit | Nullable? | Primary/Foreign Key Link                      | Description                                                |
| :-----------: | :---------------------- | :----------------- | :--: | :-------: | :-------------------------------------------- | :--------------------------------------------------------- |
| **A**         | `Day #`                 | `text`             | \-   | **No**    | \-                                            | Session day label (e.g. `Day 1`)                           |
| **B**         | `Date`                  | `date`             | \-   | **No**    | FK -\> `Daily_Log.Date`                       | Scheduled calendar date (`YYYY-MM-DD`)                     |
| **C**         | `Split`                 | `text`             | \-   | **No**    | FK -\> `User_Workout_Config.day_label`        | Active workout split routine title                         |
| **D**         | `Exercise`              | `text`             | \-   | **No**    | FK -\> `User_Workout_Exercises.exercise_name` | Name of exercise performed                                 |
| **E**         | `Target Sets`           | `int`              | sets | **No**    | \-                                            | Planned target set count                                   |
| **F**         | `Target Reps`           | `text`             | reps | **No**    | \-                                            | *Range Flag:* Planned rep range (e.g. `"8-10"`, `"12-15"`) |
| **G**         | `Previous Weight (kg)`  | `float`            | kg   | **Yes**   | \-                                            | Weight from prior workout (contains `"-"` when null)       |
| **H**         | `Set 1 Weight (kg)`     | `float`            | kg   | **Yes**   | \-                                            | Logged weight for Set 1 in KG                              |
| **I**         | `Set 1 Reps`            | `int`              | reps | **Yes**   | \-                                            | Logged reps for Set 1                                      |
| **J**         | `Set 2 Weight (kg)`     | `float`            | kg   | **Yes**   | \-                                            | Logged weight for Set 2 in KG                              |
| **K**         | `Set 2 Reps`            | `int`              | reps | **Yes**   | \-                                            | Logged reps for Set 2                                      |
| **L**         | `Set 3 Weight (kg)`     | `float`            | kg   | **Yes**   | \-                                            | Logged weight for Set 3 in KG                              |
| **M**         | `Set 3 Reps`            | `int`              | reps | **Yes**   | \-                                            | Logged reps for Set 3                                      |
| **N**         | `Set 4 Weight (kg)`     | `float`            | kg   | **Yes**   | \-                                            | Logged weight for Set 4 in KG                              |
| **O**         | `Set 4 Reps`            | `int`              | reps | **Yes**   | \-                                            | Logged reps for Set 4                                      |
| **P**         | `Coach Command`         | `enum`             | \-   | **No**    | \-                                            | Automated progression command (e.g. `MAINTAIN 🛑`)          |
| **Q**         | `Notes`                 | `text`             | \-   | **Yes**   | \-                                            | Per-exercise athlete comments                              |
| **R**         | `Total Tonnage (kg)`    | `float`            | kg   | **No**    | \-                                            | Calculated workout volume tonnage (`Weight × Reps`)        |
| **S**         | `Estimated 1RM (kg)`    | `float`            | kg   | **No**    | \-                                            | Calculated 1-rep maximum in KG                             |
| **T**         | `Previous Est 1RM (kg)` | `float`            | kg   | **Yes**   | \-                                            | Prior session calculated 1RM (contains `"-"` when null)    |



#### Representative Sample Rows (2 Rows)``` json
[
  {"Day #": "Day 1", "Date": "2026-12-12", "Split": "Push (Chest + Shoulders + Triceps)", "Exercise": "Incline DB Press", "Target Sets": 4, "Target Reps": "8-10", "Previous Weight (kg)": "-", "Set 1 Weight (kg)": null, "Set 1 Reps": null, "Set 2 Weight (kg)": null, "Set 2 Reps": null, "Set 3 Weight (kg)": null, "Set 3 Reps": null, "Set 4 Weight (kg)": null, "Set 4 Reps": null, "Coach Command": "MAINTAIN 🛑", "Notes": null, "Total Tonnage (kg)": 0.0, "Estimated 1RM (kg)": 0.0, "Previous Est 1RM (kg)": "-"},
  {"Day #": "Day 1", "Date": "2026-12-12", "Split": "Push (Chest + Shoulders + Triceps)", "Exercise": "Seated Chest Press", "Target Sets": 4, "Target Reps": "8-10", "Previous Weight (kg)": "-", "Set 1 Weight (kg)": null, "Set 1 Reps": null, "Set 2 Weight (kg)": null, "Set 2 Reps": null, "Set 3 Weight (kg)": null, "Set 3 Reps": null, "Set 4 Weight (kg)": null, "Set 4 Reps": null, "Coach Command": "MAINTAIN 🛑", "Notes": null, "Total Tonnage (kg)": 0.0, "Estimated 1RM (kg)": 0.0, "Previous Est 1RM (kg)": "-"}
]

```-----### 4.8 Tab: `Nutrition_History`  - **Classification:** `TRANSACTIONAL_LOG`


| Column Letter | Exact Header  | Inferred Data Type | Unit   | Nullable? | Primary/Foreign Key Link                                 | Description                                              |
| :-----------: | :------------ | :----------------- | :----: | :-------: | :------------------------------------------------------- | :------------------------------------------------------- |
| **A**         | `Timestamp`   | `datetime`         | \-     | **No**    | **PK**                                                   | Timestamp of food logging event (`ISO 8601`)             |
| **B**         | `Date`        | `date`             | \-     | **No**    | FK -\> `Daily_Log.Date`                                  | Calendar date (`YYYY-MM-DD`)                             |
| **C**         | `Slot`        | `enum`             | \-     | **No**    | \-                                                       | Meal timing slot (`Meal 1`, `Breakfast`, `Dinner`, etc.) |
| **D**         | `Food`        | `text`             | \-     | **No**    | FK -\> `Food_DB.Food Name` / `Food_Units.canonical_name` | Name of food logged                                      |
| **E**         | `Quantity`    | `float`            | unit/g | **No**    | \-                                                       | Consumed quantity in base units or grams                 |
| **F**         | `Protein (g)` | `float`            | g      | **No**    | \-                                                       | Protein content of consumed portion                      |
| **G**         | `Calories`    | `float`            | kcal   | **No**    | \-                                                       | Caloric value of consumed portion                        |



#### Representative Sample Rows (2 Structure Placeholder Rows)``` json
[
  {"Timestamp": null, "Date": null, "Slot": null, "Food": null, "Quantity": null, "Protein (g)": null, "Calories": null},
  {"Timestamp": null, "Date": null, "Slot": null, "Food": null, "Quantity": null, "Protein (g)": null, "Calories": null}
]

```-----### 4.9 Tab: `Fitness_Workout_Tracker_Workout_Log`  - **Classification:** `TRANSACTIONAL_LOG` *(Uninitialized / Staging Template Tab)*
  - *Note:* Identical table layout to `Workout_Log`.


| Column Letter | Exact Header            | Inferred Data Type | Unit | Nullable? | Primary/Foreign Key Link                      | Description                       |
| :-----------: | :---------------------- | :----------------- | :--: | :-------: | :-------------------------------------------- | :-------------------------------- |
| **A**         | `Day #`                 | `text`             | \-   | **Yes**   | \-                                            | Session day label                 |
| **B**         | `Date`                  | `date`             | \-   | **Yes**   | FK -\> `Daily_Log.Date`                       | Scheduled date                    |
| **C**         | `Split`                 | `text`             | \-   | **Yes**   | FK -\> `User_Workout_Config.day_label`        | Routine split title               |
| **D**         | `Exercise`              | `text`             | \-   | **Yes**   | FK -\> `User_Workout_Exercises.exercise_name` | Exercise performed                |
| **E**         | `Target Sets`           | `int`              | sets | **Yes**   | \-                                            | Planned set count                 |
| **F**         | `Target Reps`           | `text`             | reps | **Yes**   | \-                                            | Rep range string                  |
| **G**         | `Previous Weight (kg)`  | `float`            | kg   | **Yes**   | \-                                            | Weight from prior session         |
| **H**         | `Set 1 Weight (kg)`     | `float`            | kg   | **Yes**   | \-                                            | Logged weight for Set 1           |
| **I**         | `Set 1 Reps`            | `int`              | reps | **Yes**   | \-                                            | Logged reps for Set 1             |
| **J**         | `Set 2 Weight (kg)`     | `float`            | kg   | **Yes**   | \-                                            | Logged weight for Set 2           |
| **K**         | `Set 2 Reps`            | `int`              | reps | **Yes**   | \-                                            | Logged reps for Set 2             |
| **L**         | `Set 3 Weight (kg)`     | `float`            | kg   | **Yes**   | \-                                            | Logged weight for Set 3           |
| **M**         | `Set 3 Reps`            | `int`              | reps | **Yes**   | \-                                            | Logged reps for Set 3             |
| **N**         | `Set 4 Weight (kg)`     | `float`            | kg   | **Yes**   | \-                                            | Logged weight for Set 4           |
| **O**         | `Set 4 Reps`            | `int`              | reps | **Yes**   | \-                                            | Logged reps for Set 4             |
| **P**         | `Coach Command`         | `enum`             | \-   | **Yes**   | \-                                            | Automated progression command     |
| **Q**         | `Notes`                 | `text`             | \-   | **Yes**   | \-                                            | Athlete notes                     |
| **R**         | `Total Tonnage (kg)`    | `float`            | kg   | **Yes**   | \-                                            | Calculated workout volume tonnage |
| **S**         | `Estimated 1RM (kg)`    | `float`            | kg   | **Yes**   | \-                                            | Calculated 1-rep maximum in KG    |
| **T**         | `Previous Est 1RM (kg)` | `float`            | kg   | **Yes**   | \-                                            | Prior session 1RM rating          |



#### Representative Sample Rows (2 Placeholder Rows)``` json
[
  {"Day #": null, "Date": null, "Split": null, "Exercise": null, "Target Sets": null, "Target Reps": null, "Previous Weight (kg)": null, "Set 1 Weight (kg)": null, "Set 1 Reps": null, "Set 2 Weight (kg)": null, "Set 2 Reps": null, "Set 3 Weight (kg)": null, "Set 3 Reps": null, "Set 4 Weight (kg)": null, "Set 4 Reps": null, "Coach Command": null, "Notes": null, "Total Tonnage (kg)": null, "Estimated 1RM (kg)": null, "Previous Est 1RM (kg)": null},
  {"Day #": null, "Date": null, "Split": null, "Exercise": null, "Target Sets": null, "Target Reps": null, "Previous Weight (kg)": null, "Set 1 Weight (kg)": null, "Set 1 Reps": null, "Set 2 Weight (kg)": null, "Set 2 Reps": null, "Set 3 Weight (kg)": null, "Set 3 Reps": null, "Set 4 Weight (kg)": null, "Set 4 Reps": null, "Coach Command": null, "Notes": null, "Total Tonnage (kg)": null, "Estimated 1RM (kg)": null, "Previous Est 1RM (kg)": null}
]

```