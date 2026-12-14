# Mobile App Screen & Workflow Blueprint (`Banusriprakash_tracker_D365`)

**Target Architecture:** Mobile Client (React Native / Flutter / PWA) backed by **Python FastAPI + SQLite/PostgreSQL**  
**Source Mapping:** Synthesized from `Mobile Hub`, `Lifetime Dashboard`, `Macro Calculator`, `Diet Matrix`, `Meal Tracker`, `Daily Log`, `Workout_Plan`, `Workout Log`, `Calc_Workout_Volume`, `Weekly Progress`, `Body Measurements`, `Strength Benchmarks`, `Strength Hub`, `Budget Tracker`, `Monthly Budget Audit`, `Global_Config`, and the two embedded Canvas views (`Fitness & Workout Tracker: Workout Log` & `Fitness & Strength Hub Performance Dashboard`).

-----

## 1\. Module & Screen Inventory

| \#    | Module / Screen Name                 | Source Sheet / Canvas                                                                   | Primary User Goal                                                                                                                               | Screen Type                                              |
| :---: | :----------------------------------- | :-------------------------------------------------------------------------------------- | :---------------------------------------------------------------------------------------------------------------------------------------------- | :------------------------------------------------------- |
| **1** | **Home / Daily Hub**                 | `Mobile Hub` + `Fitness & Workout Tracker: Workout Log` (Top & Center)                  | At-a-glance daily readiness, macro rings, active program day, and one-tap quick logging for check-in, meals, and spend.                         | **Daily Action**                                         |
| **2** | **Morning Check-In & Vitals**        | `Mobile Hub` (Sec 3) + `Daily Log`                                                      | Log daily weight, steps, sleep, water, soreness, digestion, resting HR, and journal notes.                                                      | **Daily Action**                                         |
| **3** | **Nutrition & Macro Builder**        | `Macro Calculator` + `Meal Tracker` + `Diet Matrix` + `Food DB`                         | Search 1,300+ foods via `FoodSearchEngine`, scale portions by food-specific units, toggle meal slots, and log intake.                           | **Daily Action**                                         |
| **4** | **Workout Logger & Session View**    | `Workout Log` + `Fitness & Workout Tracker: Workout Log` (Lower)                        | Execute today's split, log set-by-set weight & reps, view previous 1RM, and follow `UP WEIGHT` / `MAINTAIN` coach commands.                     | **Daily Action**                                         |
| **5** | **Workout Split & Volume Planner**   | `Workout_Plan` + `Calc_Workout_Volume` + `Split_Templates` + `User_Workout_Config`      | Customize weekly split templates (`PPL`, `UPPER_LOWER`, etc.), reorder exercises, and audit RP/Israetel hypertrophy volume (`MEV`/`MAV`/`MRV`). | **Analytics / Config**                                   |
| **6** | **Strength Hub & Benchmarks**        | `Strength Hub` + `Strength Benchmarks` + `Fitness & Strength Hub Performance Dashboard` | Track lifetime tonnage, peak Epley 1RM leaderboard, BW strength ratios, and 28-day milestone tiers.                                             | **Analytics / Config**                                   |
| **7** | **Biometrics & Weekly Progress**     | `Lifetime Dashboard` + `Weekly Progress` + `Body Measurements`                          | Monitor 28-day OLS weight trend, 7-day rolling macro averages, weekly check-in rollups, V-taper ratio, and Est. Body Fat %.                     | **Analytics / Config**                                   |
| **8** | **Grocery & Supplement Budget**      | `Mobile Hub` (Sec 1–2) + `Budget Tracker` + `Monthly Budget Audit`                      | Log weekly food/supplement expenses, auto-detect program week, and track ₹6,000/mo non-supplement grocery utilization.                          | **Daily Action** *(Quick Log)* / **Analytics** *(Audit)* |
| **9** | **Global Settings & Program Config** | `Global_Config` + `Lifetime Dashboard` (`E1:F8`)                                        | Set **First Day (Day 1)** calendar anchor, toggle `kg`/`lbs`, set macro/weight targets, and enforce dietary caps (e.g., Soya Chunks ≤ 50g).     | **Analytics / Config**                                   |

-----

## 2\. Per-Screen Specification

### Screen 1: Home / Daily Hub

  * **KPI Cards / Header Metrics:**
      * **Program Day Pill (`Day N`):** `MATCH(TODAY(), Daily Log!B2:B366)` (anchored to `Daily Log!B2` First Day selector).
      * **Daily Nutrition Rings (4 Rings):**
          * *Calories:* `Cal. Taken` vs `Cal. Target` (`2,100 kcal`), remaining = `Cal. Target - Cal. Taken` (`Daily Log!J, I, K`).
          * *Protein:* `Protein Taken` vs `Protein Target` (`130g`), remaining = `Protein Target - Protein Taken` (`Daily Log!G, F, H`).
          * *Carbs / Fats:* Aggregated from logged `Nutrition_History` items vs `Global_Config` (`265g C`, `58g F`).
      * **Budget Health Pill:** Current Month Spend (`SUMIFS(Budget Tracker!G, Month Key)`) vs `₹6,000.00` cap, badge = `UPCOMING` / `ON TRACK` / `OVER BUDGET` (`Monthly Budget Audit!M`).
  * **Interactive Inputs & Quick Actions:**
      * **Top Header Bar:** `First Day` date picker (`Daily Log!B2`), `Day -1 / +1` stepper, `Today` jump button, `KG / LBS` unit toggle, and theme switcher.
      * **Quick Action Chips:** `+ Log Meal`, `+ Morning Check-In`, `+ Log Expense`, `Start Workout`.
  * **Charts & Visuals:**
      * **Daily Nutrition Rings:** 4 radial progress rings (`Calories`, `Protein`, `Carbs`, `Fats`) with % completion and remaining grams/kcal.
      * **Budget Utilization Bar:** Horizontal progress bar (`Current Month Spend / ₹6,000`), `#10B981` (emerald) if `<= 100%`, `#EF4444` (red) if `> 100%` (`Mobile Hub!B11`).
  * **State Persistence Rules:**
      * Changing `First Day` updates `Global_Config.program_start_date` (`Daily Log!B2`) and cascades date recalculation across all 365 `Daily_Log` rows, 52 `Budget_Tracker` weeks, and 13 `Monthly_Budget_Audit` periods.

-----

### Screen 2: Morning Check-In & Vitals

  * **KPI Cards / Header Metrics:**
      * **Latest Weight (`kg`/`lbs`):** Most recent non-zero `Daily Log!C` (`Lifetime Dashboard!B4`).
      * **Net Weight Change:** `Latest Weight - Starting Weight` (`Lifetime Dashboard!B5`, formatted `+0.## kg`).
      * **Readiness & Compliance Badge:** Composite indicator from Sleep, Soreness, Resting HR, and previous day's macro compliance (`Daily Log!Q:U`).
  * **Interactive Inputs & Quick Actions:**
      * `Log Date` (default: `TODAY()`).
      * `Weight (kg)` (numeric decimal input; auto-converts if `lbs` mode is active).
      * `Steps` (integer input).
      * `Workout Status` (segmented control / dropdown: `Completed` \[default\], `Rest`, `Skipped`).
      * `Sleep (hrs)` (decimal stepper, e.g., `7.5`).
      * `Water (L)` (decimal stepper, e.g., `3.5`).
      * `Soreness (1-10)` (1–10 slider/chips, default: `1`).
      * `Digestion` (dropdown chips: `Good` \[default\], `Fair`, `Bad`, `Bloated`).
      * `Resting HR (bpm)` (optional integer) & `Daily Notes / Journal` (text area).
      * **Primary CTA:** `Log Daily Check-In` button.
  * **Charts & Visuals:**
      * **7-Day Recovery Mini-Sparklines:** Sleep hours & Soreness trend over the last 7 logged days.
  * **State Persistence Rules:**
      * **Upsert** row in `Daily_Log` keyed by `Date` (updates `Weight`, `Steps`, `Workout`, `Sleep`, `Water`, `Soreness`, `Digestion`, `Resting HR`, `Daily Notes`).
      * Recalculates `Lifetime Dashboard` weight KPIs and `Weekly Progress` rollups.

-----

### Screen 3: Nutrition & Macro Builder

  * **KPI Cards / Header Metrics:**
      * **Meal Slot Totals:** Live `Calories (kcal)` (`ROUND(..., 0)`) and `Protein (g)` (`ROUND(..., 1)`) per slot (`Pre-Workout`, `Breakfast`, `Lunch`, `Snack`, `Dinner`).
      * **Day Total (Checklist-Gated):** Sum of `Macro Calculator` rows where `Meal Tracker` slot flag `== "Y"` (`Meal Tracker!G:H`).
      * **Dietary Cap Alert:** Warning badge if daily `Soya Chunks` intake exceeds `Global_Config!B8` (`50g`).
  * **Interactive Inputs & Quick Actions:**
      * **Unified `FoodSearchEngine` Bar:** Debounced (`85ms`) client-side search across `Food DB` (1,300+ rows) + `Food_Synonyms` (`murgh makhani` $\\rightarrow$ `Butter Chicken`, `bri` $\\rightarrow$ `Biryani`, `chkn` $\\rightarrow$ `Chicken`). Shows *"Did you mean..."* when fuzzy/phonetic correction triggers.
      * **Category Filter Pills & Sort Toggle:** Filter by `Category Tag` (with automatic fallback banner to `All Foods` if 0 hits in selected category); sort by `Search Relevance` (default when query non-empty) or `Highest Protein Density (P/kcal)`.
      * **Portion & Unit Picker:**
          * `Meal Slot` (default: `Breakfast`).
          * `Quantity` (numeric input).
          * `Unit` (dynamically populated from `Food_Units` for selected food—e.g., `Piece (120g)`, `Quarter (240g)`—plus universal `Grams (g)`, `ml`, `kg`, `scoop`, `tbsp`, `tsp`, `katori`/`bowl`, `cup`).
          * **Live Macro Preview:** `Effective Weight (g)`, `Est. Protein (g)`, `Est. Calories (kcal)`, `Est. Carbs / Fat (g)` computed via `Macro Calculator!D2:E18` scaling logic.
      * **Meal Checklist Toggles (`Y`/`N`):** Toggle planned `Diet Matrix` meals or custom logged slots on/off (`Meal Tracker!B:F`).
      * **Quick Actions:** `+ Log Food Item`, `Swap Food` (uses `Diet Matrix!G` `Alternative Swap Idea`), `Delete Entry`.
  * **Charts & Visuals:**
      * **Macro Split Bar:** Stacked horizontal bar showing Protein (`4 kcal/g`), Carbs (`4 kcal/g`), and Fat (`9 kcal/g`) % of daily calories.
  * **State Persistence Rules:**
      * **Insert** into `Nutrition_History` (`Timestamp`, `Date`, `Slot`, `Food`, `Quantity`, `Protein (g)`, `Calories`).
      * **Update** `Daily_Log.Protein_Taken`, `Daily_Log.Cal_Taken`, `Protein_Gap`, and `Cal_Diff` (suppressing `0` as `null`).
      * **Delete** removes row from `Nutrition_History` and recomputes `Daily_Log` totals.

-----

### Screen 4: Workout Logger & Session View

  * **KPI Cards / Header Metrics:**
      * **Active Split Header:** `Split` name (e.g., `Push A (Chest Focus)`) + `Estimated Session Time` (`ROUND(TotalSets * 3.2 + ExCount * 2, 0)` min).
      * **Live Session Tonnage (`kg`):** $\\sum\_{s=1}^{4} W\_s \\cdot R\_s$ (`Workout Log!R`).
      * **Session Peak Est. 1RM (`kg`):** $\\max\_s \[W\_s \\cdot (1 + R\_s / 30)\]$ rounded to 1 decimal (`Workout Log!S`).
  * **Interactive Inputs & Quick Actions:**
      * **Exercise Search / Filter Bar:** Quick-filter exercises in today's routine or swap/add exercise.
      * **Per-Exercise Card:**
          * Displays `Target Sets x Target Reps` (e.g., `4 x 8-10`), `Previous Weight (kg)` (`Workout Log!G`), `Previous Est 1RM (kg)` (`Workout Log!T`), and **Coach Command Badge** (`UP WEIGHT 🚀` if `Est 1RM > Prev Est 1RM` or first session `max(reps) >= 8`, else `MAINTAIN 🛑`).
          * **Set 1–4 Input Grid:** `Weight (kg)` and `Reps` numeric steppers (pre-filled with `Previous Weight` as ghost placeholder) + `Notes` field.
      * **Quick Action:** `Complete Set` / `Save Session`.
  * **Charts & Visuals:**
      * **Exercise 1RM Mini-Sparkline:** Historical Epley 1RM progression for the expanded exercise.
  * **State Persistence Rules:**
      * **Upsert** rows in `Workout_Log` (or normalized `workout_log_sets` table) for `(Date, Split, Exercise)`.
      * **Update** `Daily_Log.Workout` status (`Completed`) when at least 1 set is logged.

-----

### Screen 5: Workout Split & Volume Planner

  * **KPI Cards / Header Metrics:**
      * **Weekly Training Days:** Count of `User_Workout_Config` days where `day_type == "TRAINING"`.
      * **Total Planned Weekly Sets & Est. Weekly Time:** Sum of `Workout_Plan!F2:G8`.
  * **Interactive Inputs & Quick Actions:**
      * **Split Template Selector:** Switch between `Split_Templates` (`PPL`, `BRO_SPLIT`, `UPPER_LOWER`, `FULL_BODY`, `ARNOLD`, `PHUL`, `PHAT`, `CUSTOM`).
      * **Day Config Editor:** Toggle `day_type` (`TRAINING`, `REST`, `ACTIVE_RECOVERY`), edit `day_label` and `muscle_groups_csv`.
      * **Exercise Builder (`User_Workout_Exercises`):** Add/remove/reorder exercises, set `primary_muscle`, `secondary_muscle`, `target_sets`, `target_reps` (min–max), `target_load` (normalized to `kg`/`lbs`), and `intensity_type` (`RPE` / `RIR`) + `intensity_target`.
  * **Charts & Visuals:**
      * **Muscle Volume Landmark Bar Chart (`Calc_Workout_Volume!A2:F11`):**
          * *X-Axis:* Muscle Group (`Chest`, `Back`, `Shoulders`, `Biceps`, `Triceps`, `Quads`, `Hamstrings`, `Glutes`, `Calves`, `Core`).
          * *Y-Axis:* Effective Weekly Sets (`Direct * 1.0 + Indirect * 0.5`, excluding `REST` days).
          * *Series:* Stacked bar (`Direct Sets` + `Indirect Sets`) overlaid with RP/Israetel threshold bands (`<6` Below MEV, `6–9.5` MEV, `10–20` MAV Optimal Zone, `>20` MRV High Fatigue).
  * **State Persistence Rules:**
      * **Update** `User_Workout_Config` and `User_Workout_Exercises`.
      * Regenerates future unlogged `Workout_Log` schedule templates; **never** overwrites historical logged sessions.

-----

### Screen 6: Strength Hub & Benchmarks

  * **KPI Cards / Header Metrics (`Strength Hub!B4:M6`):**
      * **Total Sessions Logged:** `COUNTA(UNIQUE(FILTER(Workout Log!B, Tonnage > 0)))` (guarded against empty `#N/A`).
      * **Lifetime Tonnage Lifted (`kg`):** `SUM(Workout Log!R)`.
      * **Peak Estimated 1RM (`kg`):** `MAX(Workout Log!S)`.
      * **Avg Tonnage / Session (`kg`):** `ROUND(Lifetime Tonnage / Total Sessions, 0)`.
  * **Interactive Inputs & Quick Actions:**
      * **Split Filter Chips:** `All`, `Push`, `Pull`, `Legs` (filters `Recent Workout Sessions` table).
      * **Log Session Shortcut:** Opens Screen 4 pre-selected to the chosen split.
  * **Charts & Visuals:**
      * **1RM Progressive Overload Leaderboard (`Strength Hub!H8:M18`):** Ranked table of key lifts showing `Top Weight`, `Est. 1RM`, `Ratio (1RM / BW)`, and `Overload Status`.
      * **28-Day Strength Milestones (`Strength Benchmarks!A1:K14`):** Multi-line chart (*X-Axis:* Milestone Date every 28 days; *Y-Axis:* Max Epley 1RM in `kg`; *Series:* `DB Goblet Squat`, `Flat DB Bench Press`, `One-Arm DB Row`) with Relative Strength Tier badges (`Novice <0.75x`, `Intermediate 0.75–0.99x`, `Advanced 1.00–1.24x`, `Elite >=1.25x`).
  * **State Persistence Rules:** Read-only analytics screen (writes only via Screen 4 `Log Session`).

-----

### Screen 7: Biometrics & Weekly Progress

  * **KPI Cards / Header Metrics (`Lifetime Dashboard!B2:B8`):**
      * **Total Days Tracked:** `COUNT(Daily Log!C:C)`.
      * **Current Weekly Weight Trend:** `ROUND(SLOPE(w, t) * 7, 2)` over **last 28 valid weigh-ins** (`+0.## kg/wk`, requires $\\ge 2$ weigh-ins).
      * **7-Day Avg Calories & Protein:** `ROUND(AVERAGE(last 7 non-zero days), 0)` kcal / `ROUND(..., 1)` g.
  * **Interactive Inputs & Quick Actions:**
      * **Biweekly Body Measurement Form (`Body Measurements!A1:I28`):** Log `Navel (in)`, `Chest (in)`, `Right Bicep (in)`, `Right Thigh (in)` every 14 days.
      * **Computed Fields:** `V-Taper Ratio` (`Chest / Navel`, 2 decimals) and `Est. Body Fat %` (YMCA formula with `Weight_kg * 2.20462` conversion fix).
  * **Charts & Visuals:**
      * **Weight & Trend Line Chart:** *X-Axis:* Date (`Daily Log!B`); *Y-Axis:* Weight (`kg`/`lbs`); *Series:* Daily Weight + 28-day OLS linear trendline.
      * **Weekly Progress Rollup Chart (`Weekly Progress!A1:F53`):** *X-Axis:* Week 1–52; *Y-Axis (Dual):* Avg Weight & Workouts Done (`COUNTIF(..., "Completed")`) / Avg Sleep / Avg Soreness.
      * **Body Composition Trend:** *X-Axis:* Biweekly Date; *Y-Axis:* `V-Taper Ratio` & `Est. Body Fat %`.
  * **State Persistence Rules:**
      * **Upsert** row in `Body_Measurements` keyed by `Week` / `Date` (pulls `Weight` from `Daily_Log` / `Weekly_Progress`).

-----

### Screen 8: Grocery & Supplement Budget

  * **KPI Cards / Header Metrics (`Monthly Budget Audit!C5:L6` & `Mobile Hub!B8:B11`):**
      * **Current Month Spend (`₹`):** `SUMIFS(Budget Tracker!G, Month Key)`.
      * **Remaining Grocery Budget (`₹`):** `₹6,000.00 - Non-Supplement Spend` (`Budget Tracker!H` resets on the 1st of each month; `Whey (₹)` is added back so supplements don't consume the ₹6,000 whole-food cap).
      * **Protein Cost Efficiency:** `ROUND((Total Spent / Weekly Protein_g) * 100, 2)` (`₹ per 100g Protein`).
      * **Daily Food Cost:** `ROUND(Total Spent / 7, 2)` (`₹/day`).
  * **Interactive Inputs & Quick Actions (`Mobile Hub!A13:B20`):**
      * `Expense Date` (default: `TODAY()`).
      * `Auto-Detected Week` (read-only badge: `MAX(1, INT((ExpenseDate - Day1Date)/7) + 1)`).
      * `Category` (chip dropdown: `Chicken (₹)` \[default\], `Eggs (₹)`, `Oats/Rice (₹)`, `Whey (₹)`, `Misc (₹)`).
      * `Amount (₹)` (numeric currency input) + `Note (Optional)`.
      * **Primary CTA:** `Log Expense` button.
  * **Charts & Visuals:**
      * **Monthly Spend by Category (`Monthly Budget Audit!A8:M21`):** Stacked bar chart (*X-Axis:* Month `yyyy-mm`; *Y-Axis:* `INR (₹)`; *Series:* `Chicken`, `Eggs`, `Oats/Rice`, `Whey/Supps`, `Misc`) with `₹6,000` budget threshold line and status badges (`ON TRACK` `#D4E8D1`, `OVER BUDGET` `#FBE8E6`, `UPCOMING` `#F0F2F4`).
  * **State Persistence Rules:**
      * **Insert** expense into `Budget_Transactions` (or increment the corresponding category cell in `Budget_Tracker` for the auto-detected `Week` row) and recalculate `Total Spent`, `Monthly Rem.`, `Daily Food Cost`, and `Monthly Budget Audit`.

-----

### Screen 9: Global Settings & Program Config

  * **KPI Cards / Header Metrics:** Active `Unit Mode` (`Metric (kg)` / `Imperial (lbs)`), `Program Start Date`, `Daily Macro Targets`.
  * **Interactive Inputs & Quick Actions:**
      * `First Day (Day 1)` date picker (`Daily Log!B2` / `Lifetime Dashboard!D3`).
      * `Weight Unit` (`kg` / `lbs`), `Lift Unit` (`kg` / `lbs` — *resolves `Global_Config!B9` vs `Lifetime Dashboard!F5` conflict*).
      * `Start Weight`, `Target Weight`, `Calories Target`, `Protein Target`, `Carbs Target`, `Fat Target`, `Soya Chunks Max (g/day)`.
  * **Charts & Visuals:** None (Configuration form).
  * **State Persistence Rules:**
      * **Update** `Global_Config` key-value pairs; triggers recalculation of `Daily_Log` dates, targets, and UI unit conversions.

-----

## 3\. End-to-End Daily User Flows

### Flow (a): Morning Check-In

1.  **Trigger:** User opens **Home / Daily Hub** and taps **Morning Check-In** (or navigates to Screen 2).
2.  **Pre-fill:** App sets `Log Date = TODAY()`, calculates `Program Day = (TODAY() - FirstDay) + 1`, and defaults `Workout Status = "Completed"`, `Soreness = 1`, `Digestion = "Good"`.
3.  **Input:** User enters `Weight (kg)` (e.g., `79.4`), `Steps`, `Sleep (hrs)`, `Water (L)`, adjusts `Soreness`, and optionally adds a journal note.
4.  **Validation (Pydantic):** `Weight > 0`, `1 <= Soreness <= 10`, `Digestion in {"Good", "Fair", "Bad", "Bloated"}`, `Workout in {"Completed", "Rest", "Skipped"}`.
5.  **Persist & Cascade:**
      * Upserts `Daily_Log` row for `TODAY()`.
      * Recomputes `Lifetime Dashboard` (`Latest Weight`, `Total Weight Changed`, 28-day `SLOPE` `Current Weekly Trend`), `Weekly Progress` weekly average, and `Strength Benchmarks` BW ratios.
      * Returns updated readiness & weight trend cards to the UI.

### Flow (b): Searching & Logging a Meal with Food-Specific Units

1.  **Trigger:** User taps `+ Log Meal` on **Home / Daily Hub** or opens **Nutrition & Macro Builder** (Screen 3).
2.  **Search (`FoodSearchEngine`):** User types `"bri"` or `"tandori chiken"` into the search bar.
      * Client-side 5-layer engine runs in `< 3 ms`: normalizes, applies Indic phonetic folding + Prefix Damerau-Levenshtein + consonant skeleton + `Food_Synonyms` (`DISH_ID`/`TOKEN`) + personal `Nutrition_History` behavioral boost.
      * If a category filter is active with 0 hits, UI auto-expands to `All Foods` with the fallback banner.
3.  **Select & Scale Unit:** User selects `"Tandoori Chicken (Skinless Edible)"` (`IND_CHK_001`).
      * Unit dropdown loads food-specific units from `Food_Units` (`Piece (120g)`, `Quarter (240g)`) alongside `Grams (g)`.
      * User selects `Quarter (240g)` and `Quantity = 1`.
      * App computes `Effective Weight = 240g` and scales `kcal`, `protein`, `carbs`, `fat` from `Food DB` (`kcal_100g / denom * 240`).
      * App checks `Global_Config.soya_chunks_max_g` (`<= 50g`) if applicable.
4.  **Persist & Cascade:**
      * Inserts record into `Nutrition_History` (`Timestamp`, `Date`, `Slot`, `Food`, `Quantity`, `Protein (g)`, `Calories`).
      * Ensures `Meal Tracker` checklist flag for that `Slot` is `"Y"`.
      * Updates `Daily_Log.Protein_Taken`, `Daily_Log.Cal_Taken`, `Protein_Gap`, and `Cal_Diff`, and animates the **Daily Nutrition Rings** on Screen 1.

### Flow (c): Customizing a Workout Split & Logging Sets

1.  **Part 1 — Customize Split (Screen 5):**
      * User selects a template from `Split_Templates` (e.g., `PPL`) or edits `User_Workout_Config` (`day_type`: `TRAINING` / `REST`, `day_label`, `muscle_groups_csv`).
      * User adds/edits exercises in `User_Workout_Exercises` (`target_sets`, `target_reps_min`, `target_reps_max`, `target_load` converted to canonical unit, `RPE`/`RIR`).
      * Backend immediately runs `Calc_Workout_Volume` (filtering strictly `day_type == "TRAINING"`) and updates the **Muscle Volume Landmark** bar chart (`MEV` / `MAV` / `MRV`).
2.  **Part 2 — Log Sets (Screen 4):**
      * User opens today's workout (`Workout_Log` filtered by `Date == TODAY()`).
      * App displays each exercise with `Previous Weight (kg)` and `Previous Est 1RM (kg)`.
      * User logs `Set 1–4` `Weight (kg)` and `Reps`.
      * App computes `Total Tonnage` and `Estimated 1RM` (Epley) live, and evaluates **Coach Command** (`UP WEIGHT 🚀` vs `MAINTAIN 🛑`).
3.  **Persist & Cascade:**
      * Upserts `Workout_Log` (and `workout_log_sets`) for `(Date, Split, Exercise)`.
      * Marks `Daily_Log.Workout = "Completed"` if at least 1 set is logged.
      * Updates **Strength Hub** KPIs (`Total Sessions Logged`, `Lifetime Tonnage`, `Peak 1RM` leaderboard) and **Strength Benchmarks** milestone maxes.

### Flow (d): Logging Food / Supplement Spend

1.  **Trigger:** User taps `+ Log Expense` on **Home / Daily Hub** or opens **Grocery & Supplement Budget** (Screen 8).
2.  **Auto-Detection:** User picks `Expense Date` (default: `TODAY()`). App auto-computes `Week = MAX(1, INT((ExpenseDate - FirstDay)/7) + 1)` and `Month Key = YYYY-MM`.
3.  **Input:** User selects `Category` (`Chicken (₹)`, `Eggs (₹)`, `Oats/Rice (₹)`, `Whey (₹)`, or `Misc (₹)`), enters `Amount (₹)`, and optionally adds a `Note`.
4.  **Persist & Cascade:**
      * Inserts transaction / increments the selected category column on `Budget_Tracker` for the detected `Week`.
      * Recalculates `Total Spent`, `Daily Food Cost (₹/7)`, and `Protein Cost Efficiency` (`Total Spent / Weekly Protein_g * 100`).
      * Applies the **Non-Supplement Grocery Rule** (`Monthly Rem. = 6000 + Whey - Total Spent`) so `Whey (₹)` does not reduce the `₹6,000` whole-food cap.
      * Updates `Monthly Budget Audit` utilization %, status badge (`ON TRACK` / `OVER BUDGET`), and the Home Hub **Budget Utilization** bar.
