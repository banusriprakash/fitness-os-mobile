# Calculation Engine Specification (`Banusriprakash_tracker_D365`)

**Audit Scope:** All active formula-driven tabs (`Lifetime Dashboard`, `Macro Calculator`, `Diet Matrix`, `Meal Tracker`, `Daily Log`, `Weekly Progress`, `Body Measurements`, `Workout Log`, `Workout_Plan`, `Calc_Workout_Volume`, `Workout Routine`, `Strength Benchmarks`, `Strength Hub`, `Budget Tracker`, `Monthly Budget Audit`, `Mobile Hub`, and `DB_Audit_Report`).  
**Audit Note:** Dragged/copied row formulas are deduplicated into one canonical rule per pattern. Live cell-level bugs (such as `#N/A` on empty `FILTER`s, unit mismatches, and escaped text-formulas) are flagged explicitly under **Edge-Case & Bug-Fix Behavior**.

-----

## (A) Nutrition & Unit Scaling

### A1. Macro Calculator — Dynamic Unit-Scaled Calories & Protein (`D2:E18`)

1.  **Metric Name & Location:** `Macro Calculator!D2:D18` (`Calories 🔥 (Auto)`), `Macro Calculator!E2:E18` (`Protein (g) 🥩 (Auto)`)
2.  **Exact Sheet Formula:**
      * **Calories (`D2`):**
        ``` excel
        
        =IF(OR(ISBLANK(A2), ISBLANK(B2)), "", IFERROR(LET(food, A2, qty, VALUE(B2), u_str, LOWER(TRIM(TO_TEXT(C2))), unit_str, LOWER(TO_TEXT(VLOOKUP(food, 'Food DB'!$A:$G, 2, FALSE))), kcal_100, VALUE(VLOOKUP(food, 'Food DB'!$A:$G, 6, FALSE)), base_g, VALUE(VLOOKUP(food, 'Food DB'!$A:$G, 7, FALSE)), denom, IF(REGEXMATCH(unit_str, "^100\s*(g|ml)"), 100, IF(base_g > 0, base_g, 100)), food_unit_match, IFERROR(INDEX(FILTER(Food_Units!$E$2:$E, Food_Units!$B$2:$B = food, (LOWER(Food_Units!$C$2:$C) = u_str) + (LOWER(Food_Units!$D$2:$D) = u_str) + (REGEXMATCH(u_str, LOWER(Food_Units!$C$2:$C)))), 1), 0), grams_per_unit, IFS(REGEXMATCH(u_str, "gram|^g\b|scale|^ml\b"), 1, REGEXMATCH(u_str, "kg|kilogram"), 1000, food_unit_match > 0, food_unit_match, REGEXMATCH(u_str, "piece|pcs|count|standard|serving|plate|slice|cube|fillet|portion"), IF(base_g > 0, base_g, 100), REGEXMATCH(u_str, "scoop"), IF(AND(base_g >= 20, base_g <= 50), base_g, 30), REGEXMATCH(u_str, "tbsp|tablespoon"), IF(AND(base_g >= 10, base_g <= 25), base_g, 14), REGEXMATCH(u_str, "tsp|teaspoon"), 5, REGEXMATCH(u_str, "katori|bowl|cup"), IF(base_g > 50, base_g, 150), TRUE, IF(base_g > 0, base_g, 100)), ROUND((kcal_100 / denom) * (qty * grams_per_unit), 0)), 0))
        
        ```
      * **Protein (`E2`):** Identical structure, substituting `VLOOKUP(food, 'Food DB'!$A:$G, 5, FALSE)` (`p_100`) and `ROUND(..., 1)`.
3.  **Mathematical Equation & Plain-English Logic:**
    $$\\text{Nutrient}*{\\text{total}} = \\text{round}*p\!\\left(\\frac{N*{\\text{ref}}}{D*{\\text{base}}} \\times \\left(q \\times g\_{\\text{unit}}\\right)\\right)$$
      * $N\_{\\text{ref}}$: Reference calories (`col 6`) or protein (`col 5`) from `Food DB`.
      * $D\_{\\text{base}}$: `100` if `Food DB` default unit string matches `^100\s*(g|ml)`, otherwise `Base Gram Weight` (`col 7`, fallback `100`).
      * $g\_{\\text{unit}}$: Resolved gram multiplier in priority order: `1` (`g`/`ml`), `1000` (`kg`), exact/regex match in `Food_Units!E2:E`, `base_g` (`piece`/`serving`/`plate`/etc.), `30` (`scoop` unless $20 \\le \\text{base\_g} \\le 50$), `14` (`tbsp` unless $10 \\le \\text{base\_g} \\le 25$), `5` (`tsp`), `150` (`katori`/`bowl`/`cup` unless $\\text{base\_g} \> 50$), fallback `base_g` or `100`.
4.  **Input Dependencies:** `Macro Calculator!A2:C18`, `Food DB!A:G`, `Food_Units!B2:E`.
5.  **Precision & Display Formatting Rule:**
      * Calories (`D2:D18`): `ROUND(..., 0)` (integer), custom format `#,##0" kcal"`.
      * Protein (`E2:E18`): `ROUND(..., 1)` (1 decimal place, trailing zeros dropped), custom format `0.#" g"`.
6.  **Edge-Case & Bug-Fix Behavior:**
      * Blank `A` or `B` returns `""`; lookup or `VALUE()` failure returns `0` via `IFERROR`.
      * **Legacy Drift (`D19:E20`):** Rows 19–20 omit `LET` and `Food_Units` lookup, rounding Calories to `1` decimal instead of `0`.
      * **Text-Escaped Bug (`D114:E173`):** Cells contain a leading apostrophe (`'=IF(...)`), causing Google Sheets to treat them as plain text strings rather than evaluating them; they also hardcode `/ 100` instead of checking `denom`.

-----

### A2. Diet Matrix — Planned Meal Macro Scaling (`E2:F8`)

1.  **Metric Name & Location:** `Diet Matrix!E2:E8` (`Protein (g)`), `Diet Matrix!F2:F8` (`Calories`)
2.  **Exact Sheet Formula:**
      * **Standard Rows (`E2:F5`, `E7:F8`):**
        ``` excel
        =IFERROR(ROUND((VLOOKUP(B2, 'Food DB'!$A$2:$I$300, 5, FALSE) / IF(REGEXMATCH(LOWER(TO_TEXT(VLOOKUP(B2, 'Food DB'!$A$2:$I$300, 2, FALSE))), "^100\s*(g|ml)"), 100, VLOOKUP(B2, 'Food DB'!$A$2:$I$300, 7, FALSE))) * (VALUE(REGEXEXTRACT(TO_TEXT(C2), "[0-9.]+")) * IF(REGEXMATCH(TO_TEXT(C2), "(?i)g|ml"), 1, VLOOKUP(B2, 'Food DB'!$A$2:$I$300, 7, FALSE))) * IF(AND(D2="Cooked", NOT(REGEXMATCH(B2, "(?i)\(Cooked\)|Egg")), IFERROR(VLOOKUP(B2, 'Food DB'!$A$2:$I$300, 9, FALSE), "")<>"COOKED"), 0.4, 1), 1), 0)
        
        ```
        *(Calories in `F` uses column index `6` instead of `5`.)*
      * **Row 6 Variant (`E6:F6`):** Uses `'Food DB'!$A$2:$G$400`, divides by fixed `100`, parses `kg`/`katori`/`bowl`/`cup`/`glass` (`250`)/`tbsp`/`tsp`/`scoop`, and applies the `0.4` cooked-yield factor only to dry grains/legumes (`^(oats|moong dal|...|rava)`).
3.  **Mathematical Equation & Plain-English Logic:**
    $$\\text{Macro} = \\text{round}*1\!\\left(\\frac{N*{\\text{ref}}}{D\_{\\text{base}}} \\times q\_{\\text{num}} \\times m\_{\\text{unit}} \\times \\gamma\_{\\text{cook}}\\right)$$
    where $q\_{\\text{num}}$ is extracted via `[0-9.]+` from `Quantity` (`C2`), $m\_{\\text{unit}} = 1$ if `g`/`ml` else `Base Gram Weight`, and $\\gamma\_{\\text{cook}} = 0.4$ (2.5× water absorption yield adjustment) when a raw dry food is logged with cooked weight (`D2="Cooked"` and `Food DB` `Prep Tag` $\\ne$ `"COOKED"`).
4.  **Input Dependencies:** `Diet Matrix!B2:D8`, `Food DB!A2:I300` (or `A2:G400` in row 6).
5.  **Precision & Display Formatting Rule:** `ROUND(..., 1)` (unformatted general number, e.g., `6`, `150`).
6.  **Edge-Case & Bug-Fix Behavior:**
      * **Truncation Bug:** `VLOOKUP` only scans `'Food DB'!$A$2:$I$300` (or `$G$400`), missing rows `301–1303` of `Food DB` (returning `0` via `IFERROR`).
      * **Missing Formula (`E9:F9`):** Row 9 (`Sukhiyan`) has no formula in `E9:F9`.

-----

### A3. Meal Tracker — Daily Meal Checklist Aggregation (`G2:H366`)

1.  **Metric Name & Location:** `Meal Tracker!G2:G366` (`Total Protein`), `Meal Tracker!H2:H366` (`Total Calories`)
2.  **Exact Sheet Formula:**
    ``` excel
    =IF(UPPER(B2)="Y", SUMIFS('Macro Calculator'!$E:$E, 'Macro Calculator'!$G:$G, $A2, 'Macro Calculator'!$F:$F, "Pre*"), 0) + IF(UPPER(C2)="Y", SUMIFS('Macro Calculator'!$E:$E, 'Macro Calculator'!$G:$G, $A2, 'Macro Calculator'!$F:$F, "Breakfast"), 0) + IF(UPPER(D2)="Y", SUMIFS('Macro Calculator'!$E:$E, 'Macro Calculator'!$G:$G, $A2, 'Macro Calculator'!$F:$F, "Lunch"), 0) + IF(UPPER(E2)="Y", SUMIFS('Macro Calculator'!$E:$E, 'Macro Calculator'!$G:$G, $A2, 'Macro Calculator'!$F:$F, "Snack*"), 0) + IF(UPPER(F2)="Y", SUMIFS('Macro Calculator'!$E:$E, 'Macro Calculator'!$G:$G, $A2, 'Macro Calculator'!$F:$F, "Dinner"), 0)
    
    ```
    *(Calories in `H` sums `'Macro Calculator'!$D:$D`.)*
3.  **Mathematical Equation & Plain-English Logic:**
    $$\\text{DailyTotal}*d = \\sum*{m \\in \\text{Meals}} \\mathbb{I}(\\text{Check}*{d,m} = \\text{"Y"}) \\cdot \\sum*{i \\in \\text{MacroCalc}} \\text{Val}\_i \\cdot \\mathbb{I}(\\text{Day}\_i = d \\land \\text{Meal}\_i \\sim m)$$
4.  **Input Dependencies:** `Meal Tracker!A2:F366`, `Macro Calculator!D:G`.
5.  **Precision & Display Formatting Rule:** Inherits numeric precision from `Macro Calculator` (0 decimals for kcal, 1 for protein).
6.  **Edge-Case & Bug-Fix Behavior:** Blank or `"N"` meal flags evaluate to `0`.

-----

### A4. Daily Log — Consumed Macros & Target Gaps (`G2:H366`, `J2:K366`)

1.  **Metric Name & Location:** `Daily Log!G2:G366` (`Protein Taken`), `H2:H366` (`Protein Gap`), `J2:J366` (`Cal. Taken`), `K2:K366` (`Cal. Diff`)
2.  **Exact Sheet Formula:**
      * `G2`: `=IF('Meal Tracker'!G2=0, "", 'Meal Tracker'!G2)`
      * `H2`: `=IF(G2="", "", F2-G2)`
      * `J2`: `=IF('Meal Tracker'!H2=0, "", 'Meal Tracker'!H2)`
      * `K2`: `=IF(J2="", "", I2-J2)`
3.  **Mathematical Equation & Plain-English Logic:** Suppresses `0`s from `Meal Tracker` as `""` so unlogged days do not pollute averages; computes $\\text{Gap} = \\text{Target} - \\text{Taken}$ (positive = remaining allowance; negative = surplus).
4.  **Input Dependencies:** `Meal Tracker!G2:H366`, `Daily Log!F2:F366`, `Daily Log!I2:I366`.
5.  **Precision & Display Formatting Rule:** General numeric.
6.  **Edge-Case & Bug-Fix Behavior:** Blank `Taken` returns `""` for `Gap`/`Diff`.

-----

### A5. Lifetime Dashboard — 7-Day Rolling Macro Averages (`B7:B8`)

1.  **Metric Name & Location:** `Lifetime Dashboard!B7` (`7-Day Avg Calories`), `B8` (`7-Day Avg Protein`)
2.  **Exact Sheet Formula:**
      * `B7`: `=LET(cals, FILTER('Daily Log'!J2:J366, ISNUMBER('Daily Log'!J2:J366), 'Daily Log'!J2:J366 > 0), n, ROWS(cals), subset, IF(n <= 7, cals, CHOOSEROWS(cals, SEQUENCE(7, 1, n - 6, 1))), IF(n = 0, 0, ROUND(AVERAGE(subset), 0)))`
      * `B8`: Same logic on `'Daily Log'!G2:G366` with `ROUND(AVERAGE(subset), 1)`.
3.  **Mathematical Equation & Plain-English Logic:** Filters strictly positive numeric days ($\> 0$), slices the last $\\min(n, 7)$ logged entries, and computes the arithmetic mean.
4.  **Input Dependencies:** `Daily Log!G2:G366`, `Daily Log!J2:J366`.
5.  **Precision & Display Formatting Rule:** `B7`: `#,##0" kcal"` (`ROUND(..., 0)`); `B8`: `0.#" g"` (`ROUND(..., 1)`).
6.  **Edge-Case & Bug-Fix Behavior:** **Live `#N/A` Bug:** When zero days are logged, `FILTER(...)` throws `#N/A` *before* `n = 0` is evaluated because `FILTER` is not wrapped in `IFERROR`.

-----

## (B) Biometrics & Weekly Trends

### B1. Daily Log — Program Calendar Sequence (`B2:B366`)

1.  **Metric Name & Location:** `Daily Log!B3:B366` (`Date`)
2.  **Exact Sheet Formula:** `=IF(ISBLANK(B2), "", B2+1)` *(incremented `+1`, `+2`, ..., `+364` anchored to `B2`)*.
3.  **Mathematical Equation & Plain-English Logic:** $\\text{Date}\_d = \\text{Date}\_1 + (d - 1)$ for $d \\in {2, \\dots, 365}$.
4.  **Input Dependencies:** `Daily Log!B2` (First Day / Day 1).
5.  **Precision & Display Formatting Rule:** Date format `D-MMM-YY` (e.g., `12-Dec-26`).
6.  **Edge-Case & Bug-Fix Behavior:** Returns `""` if `B2` is cleared.

-----

### B2. Lifetime Dashboard — Weight & Trend KPIs (`B2:B6`, `F3`, `D3`)

1.  **Metric Name & Location:** `Lifetime Dashboard!B2:B6`, `D3`, `F3`
2.  **Exact Sheet Formula:**
      * `B2` (`Total Days Tracked`): `=COUNT('Daily Log'!C:C)`
      * `B3` (`Starting Weight`): `=IF(ISNUMBER('Daily Log'!C2), 'Daily Log'!C2, IF($F$2="lbs", 175, 80))`
      * `B4` (`Latest Weight`): `=LET(weights, FILTER('Daily Log'!C2:C366, ISNUMBER('Daily Log'!C2:C366), 'Daily Log'!C2:C366 > 0), IFERROR(ROUND(CHOOSEROWS(weights, -1), 1), B3))`
      * `B5` (`Total Weight Changed`): `=IF(AND(ISNUMBER(B3), ISNUMBER(B4)), ROUND(B4 - B3, 2), 0)`
      * `B6` (`Current Weekly Trend`): `=LET(valid_rows, FILTER(HSTACK('Daily Log'!A2:A366, 'Daily Log'!C2:C366), ISNUMBER('Daily Log'!C2:C366), 'Daily Log'!C2:C366 > 0), n, ROWS(valid_rows), subset, IF(n <= 28, valid_rows, CHOOSEROWS(valid_rows, SEQUENCE(28, 1, n - 27, 1))), t, INDEX(subset, , 1), w, INDEX(subset, , 2), IF(ROWS(subset) < 2, 0, ROUND(SLOPE(w, t) * 7, 2)))`
      * `D3` (Start Date): `='Daily Log'!B2`
      * `F3` (Unit Mode): `=IF(F2="lbs","Imperial (lbs)","Metric (kg)")`
3.  **Mathematical Equation & Plain-English Logic:**
      * `B6` computes ordinary least squares (OLS) linear regression slope over the most recent $\\min(n, 28)$ valid weigh-ins $(t\_i, w\_i)$ and scales daily rate to weekly rate:
        $$\\text{Trend}\_{\\text{wk}} = 7 \\times \\frac{\\sum (t\_i - \\bar{t})(w\_i - \\bar{w})}{\\sum (t\_i - \\bar{t})^2}$$
4.  **Input Dependencies:** `Daily Log!A2:C366`, `Lifetime Dashboard!F2` (`kg`/`lbs`).
5.  **Precision & Display Formatting Rule:**
      * `B3`, `B4`: `0.#" kg"` (e.g., `80. kg`).
      * `B5`: `+0.##" kg";-0.##" kg";"0 kg"`.
      * `B6`: `+0.##" kg/wk";-0.##" kg/wk";"0 kg/wk"`.
6.  **Edge-Case & Bug-Fix Behavior:**
      * **Single Weigh-In:** `B6` checks `IF(ROWS(subset) < 2, 0, ...)` to avoid `#DIV/0!` on `SLOPE`.
      * **Live `#N/A` Bug (`B6`):** When `Daily Log!C2:C366` has zero valid weigh-ins, `FILTER(...)` throws `#N/A` before `ROWS(subset) < 2` is reached (unlike `B4`, which wraps `IFERROR` around `CHOOSEROWS`).

-----

### B3. Weekly Progress — 7-Day Biometric & Workout Rollups (`B2:F53`)

1.  **Metric Name & Location:** `Weekly Progress!B2:F53`
2.  **Exact Sheet Formula:** *(Example for Week 2, row 3, covering `Daily Log` rows `9:15`)*
      * `B3` (`Avg Weight`): `=IFERROR(AVERAGE('Daily Log'!C9:C15), "")`
      * `C3` (`Trend`): `=IF(OR(B3="", B2=""), "", B3-B2)` *(Row `C2` is literal `"Baseline"`)*
      * `D3` (`Workouts Done`): `=COUNTIF('Daily Log'!E9:E15, "Completed")`
      * `E3` (`Avg Sleep`): `=IFERROR(AVERAGE('Daily Log'!L9:L15), "")`
      * `F3` (`Avg Soreness`): `=IFERROR(AVERAGE('Daily Log'!N9:N15), "")`
3.  **Mathematical Equation & Plain-English Logic:** Fixed 7-row window averages and `"Completed"` counts per week, with week-over-week weight delta $\\Delta W\_k = \\bar{W}*k - \\bar{W}*{k-1}$.
4.  **Input Dependencies:** `Daily Log!C2:N366`.
5.  **Precision & Display Formatting Rule:** Unrounded floats (`NUMBER` format).
6.  **Edge-Case & Bug-Fix Behavior:**
      * `IFERROR(..., "")` prevents `#DIV/0!` on unlogged weeks.
      * **Header Unit Drift:** Headers `B1:C1` read `(lbs)` even when `Lifetime Dashboard!F2 = "kg"` and `Daily Log!C1` dynamically reads `Weight (kg)`.

-----

### B4. Body Measurements — Biweekly Ratios & Body Fat % (`B2:I28`)

1.  **Metric Name & Location:** `Body Measurements!B2:C28`, `H2:I28`
2.  **Exact Sheet Formula:**
      * `B2`: `=IF(ISBLANK('Daily Log'!B2), "", 'Daily Log'!B2)` *(subsequent biweekly rows add `+14`, `+28`, ...)*
      * `C2`: `=IF('Daily Log'!C2="", "", 'Daily Log'!C2)`; `C3+`: `=IFERROR(VLOOKUP(A3, 'Weekly Progress'!A:B, 2, FALSE), "")`
      * `H2` (`V-Taper Ratio`): `=IF(AND(ISNUMBER(D2), D2>0, ISNUMBER(E2), E2>0), ROUND(E2/D2, 2), "")`
      * `I2` (`Est. Body Fat %`): `=IF(AND(ISNUMBER(C2), C2>0, ISNUMBER(D2), D2>0), ROUND((-98.42 + 4.15 * D2 - 0.082 * C2) / C2, 3), "")`
3.  **Mathematical Equation & Plain-English Logic:**
      * $\\text{V-Taper} = \\frac{\\text{Chest (in)}}{\\text{Navel (in)}}$
      * $\\text{BF%} = \\frac{-98.42 + 4.15 \\cdot \\text{Navel}\_{\\text{in}} - 0.082 \\cdot \\text{Weight}}{ \\text{Weight} }$ (YMCA male body-fat equation).
4.  **Input Dependencies:** `Daily Log!B2:C2`, `Weekly Progress!A:B`, `Body Measurements!C2:E28`.
5.  **Precision & Display Formatting Rule:** `B`: `D-MMM-YY`; `H`: `0.00`; `I`: `0.0%` (`ROUND(..., 3)`).
6.  **Edge-Case & Bug-Fix Behavior:**
      * **Unit Mismatch Bug (`I2:I28`):** The YMCA constants (`-98.42`, `4.15`, `0.082`) strictly require **Weight in `lbs`**, but `C2` pulls `Daily Log!C2` directly (which is in **`kg`** when `Lifetime Dashboard!F2="kg"`), causing severe overestimation of body fat % unless converted by $\\div 0.45359237$.

-----

## (C) Workout Volume, Tonnage & 1RM

### C1. Workout Log — Session Scheduling, Tonnage, Epley 1RM & Coach Command (`B2:T1660`)

1.  **Metric Name & Location:** `Workout Log!B2:F1660`, `G2:G1660`, `P2:P1660`, `R2:T1660`
2.  **Exact Sheet Formula:**
      * `B2` (`Date`): `=IF(ISBLANK('Daily Log'!B2), "", 'Daily Log'!B2)` *(increments `+1` per day)*
      * `C2:F2` (`Split`, `Exercise`, `Target Sets`, `Target Reps`): `=INDEX('Workout Routine'!$B$11:$B$42, MOD(ROW()-2, 32)+1)` *(cols `B`, `C`, `D`, `E`; `Target Reps` wrapped in `TO_TEXT(...)`)*
      * `G3` (`Previous Weight`): `=IF(MAXIFS(H$2:H2, D$2:D2, D3)=0, "-", MAXIFS(H$2:H2, D$2:D2, D3))` *(Row 2 is `"-"`)*
      * `R2` (`Total Tonnage`): `=(N(H2)*N(I2) + N(J2)*N(K2) + N(L2)*N(M2) + N(N2)*N(O2))`
      * `S2` (`Estimated 1RM`): `=ROUND(MAX(IF((ISNUMBER(H2))*(I2>0), H2*(1+I2/30), 0), IF((ISNUMBER(J2))*(K2>0), J2*(1+K2/30), 0), IF((ISNUMBER(L2))*(M2>0), L2*(1+M2/30), 0), IF((ISNUMBER(N2))*(O2>0), N2*(1+O2/30), 0)), 1)`
      * `T3` (`Previous Est 1RM`): `=IF(MAXIFS(S$2:S2, D$2:D2, D3)=0, "-", ROUND(MAXIFS(S$2:S2, D$2:D2, D3), 1))` *(Row 2 is `"-"`)*
      * `P2` (`Coach Command`): `=IF(S2=0, "MAINTAIN 🛑", IF(ISNUMBER(T2), IF(S2>T2, "UP WEIGHT 🚀", "MAINTAIN 🛑"), IF(MAX(I2, K2, M2, O2)>=8, "UP WEIGHT 🚀", "MAINTAIN 🛑")))`
3.  **Mathematical Equation & Plain-English Logic:**
      * **Total Tonnage:** $\\sum\_{s=1}^{4} W\_s \\cdot R\_s$
      * **Epley 1RM:** $\\text{1RM} = \\max\_{s \\in {1..4}} \\left\[ W\_s \\cdot \\left(1 + \\frac{R\_s}{30}\\right) \\cdot \\mathbb{I}(W\_s \\in \\mathbb{R} \\land R\_s \> 0) \\right\]$
      * **Progression Rule:** Recommends `"UP WEIGHT 🚀"` if current 1RM beats historical peak 1RM (`S > T`), or on first-ever log if any set reached $\\ge 8$ reps; otherwise `"MAINTAIN 🛑"`.
4.  **Input Dependencies:** `Daily Log!B2`, `Workout Routine!B11:E42`, `Workout Log!H2:O1660`.
5.  **Precision & Display Formatting Rule:** `S` and `T` rounded to 1 decimal place (`ROUND(..., 1)`); `R` general numeric. Null history renders as `"-"`.
6.  **Edge-Case & Bug-Fix Behavior:** `N()` coerces blank set inputs to `0`; `G3` only checks `Set 1 Weight` (`H$2:H2`) rather than `MAX` across Sets 1–4.

-----

### C2. Calc\_Workout\_Volume — Effective Weekly Sets & RP Landmarks (`A2:F11`)

1.  **Metric Name & Location:** `Calc_Workout_Volume!A2:F11` (single dynamic array spill formula in `A2`)
2.  **Exact Sheet Formula:**
    ``` excel
    =LET(muscles, {"Chest"; "Back"; "Shoulders"; "Biceps"; "Triceps"; "Quads"; "Hamstrings"; "Glutes"; "Calves"; "Core"}, train_days, FILTER(User_Workout_Config!$A$2:$A$8, User_Workout_Config!$F$2:$F$8="TRAINING"), BYROW(muscles, LAMBDA(m, LET(direct_sets, SUM(IFERROR(FILTER(User_Workout_Exercises!$G$2:$G$30, User_Workout_Exercises!$E$2:$E$30 = m, ISNUMBER(MATCH(User_Workout_Exercises!$B$2:$B$30, train_days, 0))), 0)), indirect_sets, 0.5 * SUM(IFERROR(FILTER(User_Workout_Exercises!$G$2:$G$30, User_Workout_Exercises!$F$2:$F$30 = m, ISNUMBER(MATCH(User_Workout_Exercises!$B$2:$B$30, train_days, 0))), 0)), eff_sets, direct_sets + indirect_sets, landmark, "10 - 20 sets (MAV)", status, IFS(eff_sets = 0, "No Volume Logged", eff_sets < 6, "Below MEV (Maintenance)", eff_sets < 10, "MEV (Minimum Effective)", eff_sets <= 20, "MAV (Optimal Hypertrophy)", TRUE, "MRV (High Fatigue / Overreaching)"), HSTACK(m, direct_sets, indirect_sets, eff_sets, landmark, status)))))
    
    ```
3.  **Mathematical Equation & Plain-English Logic:**
    $$\\text{EffectiveSets}*m = \\sum*{e \\in \\text{TrainDays}} \\text{Sets}\_e \\cdot \\mathbb{I}(\\text{Primary}*e = m) + 0.5 \\sum*{e \\in \\text{TrainDays}} \\text{Sets}\_e \\cdot \\mathbb{I}(\\text{Secondary}\_e = m)$$
    Classifies against Renaissance Periodization (RP/Israetel) volume landmarks: `0` = No Volume, `< 6` = Below MEV, `6–9.5` = MEV, `10–20` = MAV (Optimal), `> 20` = MRV.
4.  **Input Dependencies:** `User_Workout_Config!A2:F8`, `User_Workout_Exercises!B2:G30`.
5.  **Precision & Display Formatting Rule:** Direct sets integer; Indirect/Effective sets allow `.5` increments.
6.  **Edge-Case & Bug-Fix Behavior:** `IFERROR(FILTER(...), 0)` safely handles muscle groups with zero exercises; `REST` days are excluded via `train_days`.

-----

### C3. Workout\_Plan — Dynamic Split Summary & Exercise Schedule (`A2:G8`, `A11:I31`)

1.  **Metric Name & Location:** `Workout_Plan!A2:G8` (Session Summary), `Workout_Plan!A11:I31` (Exercise Details)
2.  **Exact Sheet Formula:**
      * `A2`: `=LET(cfg, FILTER(User_Workout_Config!$A$2:$G$8, User_Workout_Config!$A$2:$A$8<>""), BYROW(cfg, LAMBDA(d, LET(day_id, INDEX(d, 1, 1), day_num, INDEX(d, 1, 4), day_name, INDEX(d, 1, 5), day_type, INDEX(d, 1, 6), muscles, INDEX(d, 1, 7), day_ex_count, COUNTIF(User_Workout_Exercises!$B$2:$B$30, day_id), day_sets, SUMIF(User_Workout_Exercises!$B$2:$B$30, day_id, User_Workout_Exercises!$G$2:$G$30), est_time, IF(day_type="REST", 0, IF(day_type="ACTIVE_RECOVERY", 30, ROUND(day_sets * 3.2 + day_ex_count * 2, 0))), HSTACK(day_num, day_name, day_type, muscles, day_ex_count, day_sets, est_time)))))`
      * `A11`: `=LET(cfg, FILTER(User_Workout_Config!A2:E8, User_Workout_Config!A2:A8<>""), ex, FILTER(User_Workout_Exercises!A2:L, User_Workout_Exercises!A2:A<>""), BYROW(ex, LAMBDA(r, LET(..., sets_reps, INDEX(r, 1, 7) & " x " & INDEX(r, 1, 8), tload, INDEX(r, 1, 9) & " " & INDEX(r, 1, 12), intensity, INDEX(r, 1, 10) & " " & INDEX(r, 1, 11), HSTACK(...)))))`
3.  **Mathematical Equation & Plain-English Logic:**
    $$\\text{EstTime (min)} = \\begin{cases} 0 & \\text{if REST} \\ 30 & \\text{if ACTIVE\_RECOVERY} \\ \\text{round}\_0(3.2 \\cdot \\text{TotalSets} + 2 \\cdot \\text{ExerciseCount}) & \\text{otherwise} \\end{cases}$$
4.  **Input Dependencies:** `User_Workout_Config!A2:G8`, `User_Workout_Exercises!A2:L30`.
5.  **Precision & Display Formatting Rule:** `est_time` rounded to integer minutes; `tload` concatenates `LBS` unit from `User_Workout_Exercises!L`.
6.  **Edge-Case & Bug-Fix Behavior:** Missing secondary muscle defaults to `"-"`.

-----

### C4. Workout Routine — Legacy Weekly Set Sums (`C3:E8`)

1.  **Metric Name & Location:** `Workout Routine!C3:C8` (`Weekly Sets`), `E3:E8` (`Volume Status Badge`)
2.  **Exact Sheet Formula:**
      * `C3`: `=SUMIF(C$11:C$42, "Incline DB Press", D$11:D$42) + SUMIF(C$11:C$42, "Seated Chest Press", D$11:D$42)` *(hardcoded exercise list per muscle row `C3:C8`)*
      * `E3`: `=IF(C3<10, "Sub-optimal / Low Volume ⚠️", IF(C3<=20, "Optimal Hypertrophy Zone 🟢", "High / Maximum Volume 🟡"))`
3.  **Mathematical Equation & Plain-English Logic:** Sums direct sets for hardcoded exercise names per muscle group and applies `10–20` optimal hypertrophy thresholds.
4.  **Input Dependencies:** `Workout Routine!C11:D42`.
5.  **Precision & Display Formatting Rule:** Integer sets.
6.  **Edge-Case & Bug-Fix Behavior:** Brittle to exercise renaming (unlike `Calc_Workout_Volume`, which joins dynamically on muscle group).

-----

### C5. Strength Benchmarks & Strength Hub (`B2:K14`, `B5:M35`)

1.  **Metric Name & Location:** `Strength Benchmarks!B2:K14`, `Strength Hub!B5:M25`
2.  **Exact Sheet Formula:**
      * `Strength Benchmarks!C2:E14` (Milestone 1RM Max): `=MAXIFS('Workout Log'!$S$2:$S$1660, 'Workout Log'!$D$2:$D$1660, "DB Goblet Squat", 'Workout Log'!$B$2:$B$1660, "<="&B2)` *(and Flat DB Bench Press / One-Arm DB Row)*
      * `Strength Benchmarks!G2:I14` (BW Ratio): `=IF(AND(ISNUMBER(C2), C2>0, ISNUMBER(F2), F2>0), ROUND(C2/F2, 2) & "x", "-")`
      * `Strength Benchmarks!J2:J14` (Tier): `=IF(AND(ISNUMBER(D2), D2>0, ISNUMBER(F2), F2>0), IF(D2/F2>=1.25, "Elite 🏆", IF(D2/F2>=1, "Advanced 🥇", IF(D2/F2>=0.75, "Intermediate 🟢", "Novice 🟡"))), "Pending Logs ⏳")`
      * `Strength Hub!B5` (Sessions): `=COUNTA(UNIQUE(FILTER('Workout Log'!B2:B, 'Workout Log'!R2:R>0))) & " Days Active"`
      * `Strength Hub!K5` (Avg Tonnage): `=IFERROR(ROUND(SUM('Workout Log'!R2:R)/MAX(1, COUNTA(UNIQUE(FILTER('Workout Log'!B2:B, 'Workout Log'!R2:R>0)))), 0), 0)`
      * `Strength Hub!L10:L18` (Leaderboard BW Ratio): `=IFERROR(K10/'Daily Log'!$C$2, 0)`
3.  **Mathematical Equation & Plain-English Logic:** Evaluates cumulative peak Epley 1RM up to each 28-day milestone date, normalizes by bodyweight ($\\text{1RM} / \\text{BW}$), and tiers Bench Press relative strength (`<0.75` Novice, `0.75–0.99` Intermediate, `1.00–1.24` Advanced, `>=1.25` Elite).
4.  **Input Dependencies:** `Workout Log!B2:S1660`, `Daily Log!B2:C366`.
5.  **Precision & Display Formatting Rule:** `Strength Benchmarks!C2:E14`: `#,##0.0 "kg";-#,##0.0 "kg";"-"`; Ratios `G:I`: `ROUND(..., 2) & "x"`.
6.  **Edge-Case & Bug-Fix Behavior:** `Strength Hub!B5` will display `"1 Days Active"` when `FILTER` returns `#N/A` because `COUNTA(#N/A)` evaluates to `1`\! Wrapping `FILTER` in `IFERROR(..., "")` or using `COUNTUNIQUEIFS` would fix this.

-----

## (D) Readiness & Compliance Alerts

### D1. Daily Log — Readiness, Compliance, AI Action, Abs Weeks, Alert (`Q1:U366`)

1.  **Metric Name & Location:** `Daily Log!Q1:U366` (`Readiness`, `Compliance`, `AI Action`, `Abs Weeks`, `Alert`)
2.  **Exact Sheet Formula:** **None present in grid** (headers exist in `Q1:U1`; data rows `Q2:U366` are currently unpopulated / handled externally in the interactive dashboard or Apps Script).
3.  **Edge-Case & Bug-Fix Behavior:** Mobile/backend implementations must define these explicitly (e.g., composite score of Sleep, Soreness, Resting HR, and Calorie/Protein compliance) rather than expecting sheet-side evaluation.

### D2. Mobile Hub — Live Tracker Day & Status (`B6:B11`)

1.  **Metric Name & Location:** `Mobile Hub!B6` (`Current Tracker Day`), `B11` (`Budget Utilization`)
2.  **Exact Sheet Formula:**
      * `B6`: `=IFERROR("Day " & INDEX('Daily Log'!$A$2:$A$366, MATCH(TODAY(), 'Daily Log'!$B$2:$B$366, 0)), "Day 11")`
      * `B11`: `=SPARKLINE('Monthly Budget Audit'!C5/'Monthly Budget Audit'!A5, {"charttype","bar";"max",1;"color1",IF('Monthly Budget Audit'!C5>'Monthly Budget Audit'!A5,"#EF4444","#10B981")})`
3.  **Mathematical Equation & Plain-English Logic:** Matches `TODAY()` to `Daily Log!B2:B366` to display current program day; renders a 0–100% progress bar turning red (`#EF4444`) if spend exceeds baseline, else emerald (`#10B981`).
4.  **Input Dependencies:** `Daily Log!A2:B366`, `Monthly Budget Audit!A5, C5`.
5.  **Precision & Display Formatting Rule:** Text day label (`"Day N"`) and bar sparkline.
6.  **Edge-Case & Bug-Fix Behavior:** If `TODAY()` falls outside the 365-day window, `B6` falls back to literal `"Day 11"`.

-----

## (E) Budget & Spend Tracking

### E1. Budget Tracker — Weekly Rollups, Monthly Reset & Protein Cost Efficiency (`G2:L53`)

1.  **Metric Name & Location:** `Budget Tracker!G2:L53`
2.  **Exact Sheet Formula:**
      * `G2` (`Total Spent`): `=SUM(B2:F2)`
      * `H2` (`Monthly Rem.`): `=IF(ROW()=2, 6000 + N(E2) - G2, IF(L2<>L1, 6000 + N(E2) - G2, H1 + N(E2) - G2))`
      * `I2` (`Daily Food Cost`): `=IF(G2>0, ROUND(G2/7, 2), 0)`
      * `J2` (`Protein Cost Efficiency`): `=IF(OR(G2<=0, SUM(INDEX('Daily Log'!$G$2:$G$366, (ROW()-2)*7+1):INDEX('Daily Log'!$G$2:$G$366, (ROW()-1)*7))<=0), "-", ROUND((G2 / SUM(INDEX('Daily Log'!$G$2:$G$366, (ROW()-2)*7+1):INDEX('Daily Log'!$G$2:$G$366, (ROW()-1)*7))) * 100, 2))`
      * `K2` (`Anchor Date`): `='Daily Log'!$B$2 + (ROW()-2)*7`
      * `L2` (`Month Key`): `=TEXT(K2, "yyyy-mm")`
3.  **Mathematical Equation & Plain-English Logic:**
      * `H2` resets grocery budget to `₹6,000` whenever `Month Key` (`L`) changes, and adds back Whey/Supplements (`N(E2)`) so `₹6,000` tracks **non-supplement groceries only**:
        $$\\text{Rem}\_w = \\text{StartOrPrev}\_w + \\text{Whey}\_w - \\text{TotalSpent}\_w$$
      * `J2` computes cost per 100g of consumed protein: $\\frac{\\text{TotalSpent}*w}{\\sum*{d \\in w} \\text{Protein}\_d} \\times 100$.
4.  **Input Dependencies:** `Budget Tracker!B2:F53`, `Daily Log!B2`, `Daily Log!G2:G366`.
5.  **Precision & Display Formatting Rule:** `I`: `₹#,##0.00`; `J`: `ROUND(..., 2)` or `"-"`; `K`: `yyyy-mm-dd`; `L`: `yyyy-mm`.
6.  **Edge-Case & Bug-Fix Behavior:** Zero spend or zero weekly protein safely returns `"-"` in `J` to prevent `#DIV/0!`.

-----

### E2. Monthly Budget Audit — Calendar-Month Aggregation (`A2`, `C5:L6`, `A9:M21`)

1.  **Metric Name & Location:** `Monthly Budget Audit!A9:M21` and KPI cards `C5`, `F5`, `I5`, `L5`
2.  **Exact Sheet Formula:**
      * `A9`: `=EOMONTH('Daily Log'!$B$2, -1) + 1`; `A10:A21`: `=EDATE(A9, 1)`
      * `B9:B21`: `=TEXT(A9, "yyyy-mm")`
      * `C9:C21` (`Weeks Included`): `=IFERROR(LET(wks, FILTER(ROW('Budget Tracker'!$L$2:$L$53)-1, 'Budget Tracker'!$L$2:$L$53=B9), IF(COUNTA(wks)=1, "Week " & MIN(wks) & " (1 wk)", "Weeks " & MIN(wks) & " – " & MAX(wks) & " (" & COUNTA(wks) & " wks)")), "No weeks")`
      * `E9:J21` (Category & Total Spend): `=SUMIFS('Budget Tracker'!$B$2:$B$53, 'Budget Tracker'!$L$2:$L$53, $B9)` *(cols `B`..`G`)*
      * `K9:K21` (`Remaining`): `=D9-J9`; `L9:L21` (`Utilization %`): `=IF(D9>0, J9/D9, 0)`
      * `M9:M21` (`Status`): `=IF(J9=0, "UPCOMING", IF(J9<=D9, "ON TRACK", "OVER BUDGET"))`
      * `C5` (Current Month Spend): `=SUMIFS('Budget Tracker'!$G$2:$G$53, 'Budget Tracker'!$L$2:$L$53, IF(COUNTIF('Budget Tracker'!$L$2:$L$53, TEXT(TODAY(), "yyyy-mm"))>0, TEXT(TODAY(), "yyyy-mm"), TEXT('Daily Log'!$B$2, "yyyy-mm")))`
3.  **Mathematical Equation & Plain-English Logic:** Groups 52 weekly `Budget Tracker` rows into calendar months via `yyyy-mm` keys anchored to `Daily Log!$B$2`.
4.  **Input Dependencies:** `Daily Log!B2`, `Daily Log!B366`, `Budget Tracker!B2:L53`.
5.  **Precision & Display Formatting Rule:** Dates: `mmm yyyy`; Currency: `₹#,##0.00`; Utilization: `0.0%`.
6.  **Edge-Case & Bug-Fix Behavior:** `IFERROR` handles months with 0 mapped weeks (`"No weeks"`); `J=0` shows `"UPCOMING"`.

-----

### E3. Mobile Hub — Quick Expense Week Auto-Detection (`B15`)

1.  **Metric Name & Location:** `Mobile Hub!B15` (`Auto-Detected Week`)
2.  **Exact Sheet Formula:** `=IFERROR(IF(ISBLANK(B14), "Week 1", "Week " & MAX(1, INT((B14 - 'Daily Log'!$B$2)/7) + 1)), "Week 1")`
3.  **Mathematical Equation & Plain-English Logic:** $\\text{Week} = \\max\!\\left(1, \\left\\lfloor \\frac{\\text{ExpenseDate} - \\text{Day1Date}}{7} \\right\\rfloor + 1\\right)$.
4.  **Input Dependencies:** `Mobile Hub!B14`, `Daily Log!B2`.
5.  **Precision & Display Formatting Rule:** Text `"Week N"`.
6.  **Edge-Case & Bug-Fix Behavior:** Clamps dates prior to Day 1 to `"Week 1"`.

-----

## (F) Database Integrity Audits

### F1. DB\_Audit\_Report — Physical Bounds & Atwater Energy Verification (`A2:F...`)

1.  **Metric Name & Location:** `DB_Audit_Report!A2:F2` (dynamic spill array across all `Food DB` rows)
2.  **Exact Sheet Formula:**
    ``` excel
    =LET(foods, FILTER('Food DB'!A2:O, 'Food DB'!A2:A<>""), rows, SEQUENCE(ROWS(foods), 1, 2, 1), issues, BYROW(foods, LAMBDA(r, LET(name, INDEX(r, 1, 1), c, IFERROR(VALUE(INDEX(r, 1, 3)), 0), f, IFERROR(VALUE(INDEX(r, 1, 4)), 0), p, IFERROR(VALUE(INDEX(r, 1, 5)), 0), kcal, IFERROR(VALUE(INDEX(r, 1, 6)), 0), is_mineral, INDEX(r, 1, 15), macro_sum, c + f + p, expected_kcal, (4 * c) + (9 * f) + (4 * p), is_zero_cal, AND(macro_sum = 0, kcal = 0), mineral_exempt, OR(is_mineral = TRUE, is_mineral = "TRUE", REGEXMATCH(LOWER(name), "salt|water|namak|zero sugar|diet|sugarfree|black \(zero")), mass_fail, macro_sum > 100.5, energy_fail, IF(is_zero_cal, FALSE, ABS(kcal - expected_kcal) > MAX(45, expected_kcal * 0.35)), zero_fail, AND(is_zero_cal, NOT(mineral_exempt)), IF(mass_fail, "Failed physical bounds (Sum=" & ROUND(macro_sum, 1) & "g > 100.5g)", IF(zero_fail, "Zero macro/cal without mineral exemption", IF(energy_fail, "Atwater energy mismatch (Reported=" & kcal & ", Expected=" & ROUND(expected_kcal, 0) & ")", "PASSED")))))), flagged_idx, IFERROR(FILTER(rows, issues<>"PASSED"), ""), IF(OR(ISERROR(flagged_idx), COUNTBLANK(flagged_idx)>0, INDEX(flagged_idx, 1, 1)=""), HSTACK("-", "All Food DB Items Passed Physical Bounds & Energy Audits", "None", "-", "-", "ALL_PASSED"), BYROW(flagged_idx, LAMBDA(rw, ...))))
    
    ```
3.  **Mathematical Equation & Plain-English Logic:**
      * **Physical Mass Conservation:** $C + F + P \\le 100.5\\text{ g}$ per $100\\text{ g}$ reference.
      * **Atwater General Energy Factor:** $E\_{\\text{expected}} = 4C + 9F + 4P$.
      * **Tolerance Gate:** Flags item if $|E\_{\\text{reported}} - E\_{\\text{expected}}| \> \\max(45\\text{ kcal},; 0.35 \\cdot E\_{\\text{expected}})$.
      * **Zero-Calorie Mineral Exemption:** Allows $C=F=P=E=0$ only when `Is_Zero_Cal_Mineral = TRUE` or name matches `salt|water|namak|zero sugar|diet|sugarfree|black (zero`.
4.  **Input Dependencies:** `Food DB!A2:O1303`.
5.  **Precision & Display Formatting Rule:** Diagnostic strings (`ROUND(macro_sum, 1)`, `ROUND(expected_kcal, 0)`); returns single summary row with `"ALL_PASSED"` when 0 violations exist.
6.  **Edge-Case & Bug-Fix Behavior:** Handles empty `Food DB` cells via `IFERROR(VALUE(...), 0)` and gracefully collapses to `"ALL_PASSED"` when `flagged_idx` is empty.
