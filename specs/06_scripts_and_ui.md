### Access Notice: Apps Script Source Files (`.gs` / `.html`)

I **cannot directly inspect the `.gs` or `.html` files** in your bound Google Apps Script project—my tools only have access to the Google Sheets API (cell data, formulas, metadata) and the interactive Canvas, not the Apps Script project source (`script.google.com`).

Below is the technical specification derived from:

1.  The **spreadsheet structure and live data** (`Split_Templates`, `User_Workout_Config`, `User_Workout_Exercises`, `Food DB`, `Food_Synonyms`, `Food_Units`, `Macro Calculator`, `Daily Log`).
2.  The **`FoodSearchEngine` and Canvas specifications** established earlier in this session.

Any behavior living exclusively inside `.gs` or `.html` files that is not observable from the sheet is explicitly marked as **Requires `.gs`/`.html` Source**. If you paste your `.gs` / `.html` files here, I can extract those exact functions line-by-line.

-----

### 1\. Search Algorithm Specification (`FoodSearchEngine`)

*(Based on the multi-stage `FoodSearchEngine` specification wired into the Food Library, Macro Builder, and meal pickers)*

  * **Normalization & Morphological Folding:**
      * Lowercase, strip apostrophes/punctuation, collapse whitespace, and split alphanumeric boundaries (`"chicken65"` $\\rightarrow$ `["chicken", "65"]`, `"100g"` $\\rightarrow$ quantity hint).
      * Singularize plurals safely (`ies` $\\rightarrow$ `y`, `ches/shes/xes/zes/sses` $\\rightarrow$ `-es`, trailing `s` $\\rightarrow$ stripped) while protecting mass nouns (`oats`, `peas`, `hummus`, `chips`, `fries`, `noodles`, `beans`, `lentils`, `sprouts`, `greens`, `poha`, `samosa`, `dosa`, `idli`, `vada`, `upma`, `halwa`, `raita`, etc.).
  * **Indic Phonetic Folding (Flipkart Pattern):**
      * Collapse aspirated consonants: `chh -> ch`, `bh -> b`, `dh -> d`, `gh -> g`, `kh -> k`, `ph -> f`, `th -> t`, `zh -> z`, `sh -> s`, `q -> k`, `w -> v`.
      * Collapse vowel-length drift: `aa -> a`, `ee/ii/ei/ie -> i`, `oo/uu -> u`, `iy -> y`, `ya+ -> ya`, medial `e -> i` (for length $\> 3$).
      * Collapse consecutive duplicate letters (`nn -> n`, `tt -> t`, `ll -> l`, `rr -> r`) and `biriyani`/`briyani`/`biryani` clusters.
  * **Consonant Skeleton Prefixing (Layer 3):**
      * Retain first character, strip vowels (`a, e, i, o, u, y`) from the remainder, and collapse consecutive duplicate consonants (`biryani -> brn`, `chicken -> chkn`, `paneer -> pnr`, `masala -> msl`, `chapati -> chpt`, `tandoori -> tndr`).
      * Matches when `q.length >= 3` and `consonantSkeleton(docToken).startsWith(consonantSkeleton(q))` (score `0.80`).
  * **Prefix Damerau-Levenshtein Thresholds (Layer 2):**
      * Optimal String Alignment (adjacent transpositions cost `1` edit) computed against **prefix slices** $d\[0..k\]$ for $k \\in {L-1, L, L+1}$ where $L = \\text{q.length}$.
      * Length-gated edit tolerance $\\tau(L)$:
          * $L \\le 2 \\implies 0$ edits
          * $3 \\le L \\le 5 \\implies 1$ edit
          * $6 \\le L \\le 10 \\implies 2$ edits
          * $L \\ge 11 \\implies 3$ edits
      * Requires `q[0]` to match `d[0]` or `d[1]` to prevent mid-word collisions on 3-letter queries.
      * **Transposition Bonus:** `d_prefix === 1` with identical sorted characters scores `0.84` (outranking single-letter substitutions at `0.72`).
  * **Ordered Subsequence Fallback (Layer 4):**
      * For `q.length >= 3`, matches if all characters of `q` appear in order inside `d` starting at `d[0]` within total span $\\le \\text{q.length} + 3$ (score `0.68`).
  * **Synonym Resolution:**
      * Reads `Food_Synonyms` (`DISH_ID` aliases like `murgh makhani -> IND_CHK_004` and `TOKEN` aliases like `kozhi -> chicken`, `daal -> dal`) plus built-in Indian culinary dictionary (`dahi/thayir -> curd`, `bhindi/vendakkai -> okra`, `baingan -> brinjal`, `chole -> chana`, `phulka -> roti`, `sadam/chawal -> rice`).
      * Original query tokens carry weight `1.0`; expanded synonyms carry weight `0.92`.
  * **Tier Weights & Hybrid Scoring:**
      * Exact `titleCore` match: `+1000`
      * Exact `Food_Synonyms` / parenthetical alias match: `+940`
      * Prefix match on `titleCore`: `+760 - 5 * extraTokens` (or `+860` in unified matcher)
      * Contiguous phrase match: `+680 - 5 * extraTokens`
      * All query tokens matched (any order): `+420`
      * **Field-Weighted BM25F** ($k\_1 = 1.2$, $b = 0.75$): `titleCore = 3.0`, `aliases = 2.4`, `titleQualifiers = 1.6`, `attributes = 1.0`, scaled by smoothed $\\text{IDF}(t)$.
      * **Proximity & Missing Penalty:** `+35` in-order bonus, `+25` per contiguous bigram, `-180` per unmatched token.
      * **Behavioral Personalization:** 30-day half-life decay on `Nutrition History` logs, strictly capped at `+60`.
      * **Attribute & Quality:** `+45` for matching `state`/`prep_method`, `+6` for `VERIFIED` / `VERIFIED_REF`.
      * **Pruning:** Drops candidates missing $\> \\lfloor \\text{qLen}/2 \\rfloor$ tokens or scoring $\< 240$.
  * **Sort & Category Fallback Rules:**
      * Non-empty queries sort by **Search Relevance** first (with user-selected sort like `Highest Protein Density (P/kcal)` as secondary tie-breaker).
      * If a category pill filter yields `0` results for a non-empty query, UI automatically falls back to **All Foods** with banner: `"No matches in [Category] — showing matches across All Foods"`.

-----

### 2\. Workout Split Engine

*(Verified from `Split_Templates!A1:G57`, `User_Workout_Config!A1:G8`, `User_Workout_Exercises`, and `Calc_Workout_Volume`)*

  * **Supported Split Methodologies (`Split_Templates`):**
    1.  `PPL` — Push / Pull / Legs (Default: `6` training days)
    2.  `BRO_SPLIT` — Bro Split (Default: `5` training days)
    3.  `UPPER_LOWER` — Upper / Lower Split (Default: `4` training days)
    4.  `FULL_BODY` — Full Body Workout (Default: `3` training days)
    5.  `ARNOLD` — Arnold Split (Default: `6` training days)
    6.  `PHUL` — Power Hypertrophy Upper Lower (Default: `4` training days)
    7.  `PHAT` — Power Hypertrophy Adaptive Training (Default: `5` training days)
    8.  `CUSTOM` — Custom Workout Split (Default: `4` training days)
  * **Day-Count Scaling Algorithm (1–7 Days):**
      * `Split_Templates` always defines **7 rows (`day_order` 1..7)** per `template_id` using `day_type` values `TRAINING`, `ACTIVE_RECOVERY`, and `REST`.
      * In `User_Workout_Config`, `DAY_6` (`Legs B (Posterior Bias) (Rest)`) has `day_type = REST`, showing how a 6-day `PPL` template is scaled down to 5 training days by toggling `day_type` to `REST` without deleting the row.
      * *Any programmatic `.gs` function that dynamically redistributes muscles when changing target training days (1–7) lives outside the grid — **Requires `.gs` Source**.*
  * **Day / Exercise CRUD Rules:**
      * `User_Workout_Config` stores 7 fixed day slots (`DAY_1`..`DAY_7`) with `plan_status = PLAN_INIT`.
      * `User_Workout_Exercises` links exercises to `day_id` (`EX_1`..`EX_N`) with `exercise_order`, `primary_muscle`, `secondary_muscle`, `target_sets`, `target_reps`, `target_load_lbs`, `intensity_type` (`RPE`/`RIR`), `intensity_target`, `load_unit`.
      * *Server-side Apps Script CRUD handlers (e.g., `saveWorkoutSplit`, `addExercise`, `reorderExercises`) — **Requires `.gs` Source**.*
  * **Volume Calculation Logic:**
      * Executed natively in `Calc_Workout_Volume!A2` (not just `.gs`): filters `User_Workout_Config` for `day_type == "TRAINING"`, sums `target_sets` at `1.0x` for `primary_muscle` and `0.5x` for `secondary_muscle`, and classifies against RP/Israetel landmarks (`0` = No Volume, `< 6` = Below MEV, `6–9.5` = MEV, `10–20` = MAV, `> 20` = MRV).

-----

### 3\. Automated Triggers & Background Jobs

  * **`onEdit` Trigger:** **Requires `.gs` Source.** (Cannot inspect `.gs` trigger handlers from the Sheets API; note that `Daily Log`, `Workout Log`, `Budget Tracker`, and `Monthly Budget Audit` already rely heavily on live cell formulas for date cascades, macro totals, tonnage/1RM, and budget rollups.)
  * **Daily Archiving (`Nutrition History` / `Daily Log`):** **Requires `.gs` Source.** (The `Nutrition History` tab currently has headers `A1:G1` and 0 data rows; whatever `.gs` function appends/archives daily `Macro Calculator` rows into `Nutrition History` cannot be seen without the `.gs` code.)
  * **Readiness Overrides (`Daily Log!Q:U`):** **Requires `.gs` Source.** (Columns `Readiness`, `Compliance`, `AI Action`, `Abs Weeks`, and `Alert` in `Daily Log` have no cell formulas, indicating they are either populated by `.gs` background jobs or computed in the UI layer.)
  * **Scheduled Briefs / Time-Driven Triggers:** **Requires `.gs` Source.**

-----

### 4\. UI/UX State & Caching Details

  * **Canvas & Theme Preferences (`Canvas ID: 980795799`):**
      * The active Canvas (`Fitness & Workout Tracker: Workout Log`) exposes global settings in its top header for **First Day (Day 1)** calendar selection, **Day Stepper / Today shortcut**, **Measurement Units (`KG` / `LBS`)**, and **Theme Preferences**.
  * **Search Debounce:**
      * Client-side `FoodSearchEngine` search inputs are debounced at **`85 ms`** (`80–100 ms` range) with `< 3 ms` execution over the loaded 1,300+ `Food DB` array.
  * **Apps Script `HtmlService` / `CacheService` / `PropertiesService` / Keyboard Shortcuts / Offline Hydration:**
      * **Requires `.gs` / `.html` Source.** (Details like `localStorage` keys, `CacheService` TTLs, keyboard shortcuts, and any HTML-specific bug fixes cannot be verified without reading the `.html` and `.gs` files.)

-----

### 5\. Hidden Coupling Warnings (Replace with Relational IDs in FastAPI/SQL)

Even without the `.gs` source, inspecting the spreadsheet tabs reveals several brittle couplings that **must** be replaced with clean relational foreign keys in your mobile app:

1.  **`VLOOKUP` Positional Column-Index Dependencies (`Macro Calculator` & `Diet Matrix`):**
      * `Macro Calculator!D2:E18` uses hardcoded column indices on `'Food DB'!$A:$G` (`col 2` = unit, `col 5` = protein, `col 6` = kcal, `col 7` = base\_g).
      * `Diet Matrix!E2:F8` truncates `'Food DB'!$A$2:$I$300` (missing rows `301–1303`).
      * **Fix:** Reference `food_id` (UUID/INT PK) and named JSON/ORM fields instead of positional column indices or hardcoded row bounds.
2.  **`Food DB` Lacks a Primary `food_id` Column:**
      * `Food DB` uses `Food Name` (string) as its key, while `Food_Units` has `food_id` (`IND_CHK_001`) + `canonical_name`, and `Food_Synonyms` mixes `food_id` targets (`IND_CHK_004`) with string/token targets (`chicken`).
      * **Fix:** Make `food_id` the true Primary Key on `foods`, and store `food_synonyms.target_food_id` as an explicit Foreign Key (separate from token-level synonym expansion).
3.  **Hardcoded Row-Offset & Name Coupling in Workout Tabs:**
      * `Workout Log!C2:F1660` cycles through `'Workout Routine'!$B$11:$B$42` using `MOD(ROW()-2, 32)+1` (breaks if exercises are added/removed from `Workout Routine`).
      * `Workout Routine!C3:C8` sums sets using hardcoded exercise name strings (`"Incline DB Press"`, `"Seated Chest Press"`).
      * **Fix:** Link `workout_log_entries` directly to `user_workout_exercises.exercise_id` and `user_workout_config.day_id`.
4.  **Positional 7-Row Chunking in `Weekly Progress` & `Budget Tracker`:**
      * `Weekly Progress` hardcodes 7-row slices (`'Daily Log'!C2:C8`, `C9:C15`, ...) and `Budget Tracker!J` computes weekly protein using `INDEX('Daily Log'!$G$2:$G$366, (ROW()-2)*7+1)`.
      * **Fix:** Aggregate in SQL using `date_trunc('week', log_date)` or `program_day // 7` rather than sheet row numbers.
5.  **Unit Mismatch Across Tables:**
      * `User_Workout_Exercises` stores `target_load_lbs` (`LBS`), `Global_Config!B9` says `LBS`, while `Workout Log` and `Lifetime Dashboard!F5` use `kg`.
      * `Body Measurements!I` applies the imperial (`lbs`) YMCA body-fat formula directly to `Daily Log!C` (`kg`).
      * **Fix:** Store all weights canonically in `kg` in the database and convert to `lbs` strictly in the presentation layer.
6.  **Mixed-Case & String-Null Sentinel Values:**
      * `Food DB` has mixed-case `"Verified"` (25 rows) and `"Cooked"` (1 row); `Workout Log` uses `"-"` for null history; `Daily Log` uses `""` for `0`-kcal unlogged days.
      * **Fix:** Enforce strict `Enum` normalization and SQL `NULL` in Pydantic/FastAPI.

-----

If you paste the `.gs` and `.html` file contents into the chat, I will immediately extract the exact trigger logic, caching keys, keyboard shortcuts, and `onEdit` / archiving behaviors to complete Sections 2, 3, and 4.
