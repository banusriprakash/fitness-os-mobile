import 'dart:convert';

import 'package:drift/drift.dart';

import '../../domain/models/domain_models.dart';
import 'db_executor.dart';

class SyncQueueItem {
  final int id;
  final String method;
  final String endpoint;
  final Map<String, dynamic> payload;
  final String createdAt;

  const SyncQueueItem({
    required this.id,
    required this.method,
    required this.endpoint,
    required this.payload,
    required this.createdAt,
  });
}

class AppDatabase extends GeneratedDatabase {
  AppDatabase(super.e);

  factory AppDatabase.memory() => AppDatabase(openMemoryExecutor());

  static Future<AppDatabase> openDefault() async {
    return AppDatabase(await openPersistentExecutor());
  }

  @override
  int get schemaVersion => 1;

  @override
  Iterable<TableInfo<Table, dynamic>> get allTables => const [];

  Future<void> ensureSchema() async {
    await customStatement('''
      CREATE TABLE IF NOT EXISTS foods (
        food_id TEXT PRIMARY KEY,
        food_name TEXT NOT NULL UNIQUE,
        default_unit TEXT NOT NULL,
        carbs_g REAL NOT NULL,
        fat_g REAL NOT NULL,
        protein_g REAL NOT NULL,
        calories_kcal REAL NOT NULL,
        base_gram_weight REAL NOT NULL,
        category_tag TEXT NOT NULL,
        prep_tag TEXT NOT NULL,
        verification_status TEXT NOT NULL,
        state TEXT,
        prep_method TEXT,
        fiber_100g REAL,
        data_source TEXT,
        is_zero_cal_mineral INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS food_units (
        food_id TEXT NOT NULL,
        canonical_name TEXT NOT NULL,
        unit_key TEXT NOT NULL,
        unit_label TEXT NOT NULL,
        grams_per_unit REAL NOT NULL,
        prep_method TEXT NOT NULL,
        PRIMARY KEY (food_id, unit_key)
      )
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS food_synonyms (
        synonym_term TEXT NOT NULL,
        target_canonical TEXT NOT NULL,
        scope TEXT NOT NULL,
        region TEXT NOT NULL,
        PRIMARY KEY (synonym_term, target_canonical)
      )
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS split_templates (
        template_id TEXT NOT NULL,
        split_name TEXT NOT NULL,
        default_days INTEGER NOT NULL,
        day_order INTEGER NOT NULL,
        day_label TEXT NOT NULL,
        day_type TEXT NOT NULL,
        muscle_groups_csv TEXT NOT NULL,
        PRIMARY KEY (template_id, day_order)
      )
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS global_config (
        setting_key TEXT PRIMARY KEY,
        setting_value TEXT NOT NULL
      )
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS user_workout_days (
        day_id TEXT PRIMARY KEY,
        plan_status TEXT NOT NULL,
        template_id TEXT NOT NULL,
        day_order INTEGER NOT NULL,
        day_label TEXT NOT NULL,
        day_type TEXT NOT NULL,
        muscle_groups_csv TEXT NOT NULL
      )
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS user_workout_exercises (
        exercise_id TEXT PRIMARY KEY,
        day_id TEXT NOT NULL,
        exercise_order INTEGER NOT NULL,
        exercise_name TEXT NOT NULL,
        primary_muscle TEXT NOT NULL,
        secondary_muscle TEXT,
        target_sets INTEGER NOT NULL,
        target_reps TEXT NOT NULL,
        target_load_lbs REAL NOT NULL,
        intensity_type TEXT NOT NULL,
        intensity_target REAL NOT NULL,
        load_unit TEXT NOT NULL
      )
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS daily_logs (
        day_number INTEGER NOT NULL,
        log_date TEXT PRIMARY KEY,
        weight_kg REAL,
        steps INTEGER,
        workout_status TEXT,
        protein_target_g REAL,
        protein_taken_g REAL,
        cal_target REAL,
        cal_taken REAL,
        sleep_hrs REAL,
        water_l REAL,
        soreness INTEGER,
        digestion TEXT,
        resting_hr INTEGER,
        readiness_score REAL,
        ai_action TEXT,
        notes TEXT
      )
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS nutrition_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        client_entry_id TEXT UNIQUE NOT NULL,
        logged_at TEXT NOT NULL,
        log_date TEXT NOT NULL,
        slot TEXT NOT NULL,
        food_id TEXT NOT NULL,
        food_name TEXT NOT NULL,
        quantity REAL NOT NULL,
        unit_key TEXT NOT NULL,
        grams_resolved REAL NOT NULL,
        protein_g REAL NOT NULL,
        carbs_g REAL NOT NULL,
        fat_g REAL NOT NULL,
        calories_kcal REAL NOT NULL
      )
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS workout_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        day_label TEXT NOT NULL,
        log_date TEXT NOT NULL,
        split_name TEXT NOT NULL,
        exercise_name TEXT NOT NULL,
        target_sets INTEGER NOT NULL,
        target_reps TEXT NOT NULL,
        coach_command TEXT NOT NULL,
        total_tonnage_kg REAL NOT NULL,
        estimated_1rm_kg REAL NOT NULL,
        notes TEXT,
        sets_json TEXT NOT NULL DEFAULT '[]',
        UNIQUE (log_date, split_name, exercise_name)
      )
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS body_measurements (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        week_number INTEGER NOT NULL,
        measured_date TEXT UNIQUE NOT NULL,
        weight_kg REAL,
        navel_in REAL,
        chest_in REAL,
        right_bicep_in REAL,
        right_thigh_in REAL
      )
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS budget_entries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        client_entry_id TEXT UNIQUE NOT NULL,
        week_number INTEGER NOT NULL,
        entry_date TEXT NOT NULL,
        month_key TEXT NOT NULL,
        category TEXT NOT NULL,
        amount_inr REAL NOT NULL,
        note TEXT
      )
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS sync_queue (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        method TEXT NOT NULL,
        endpoint TEXT NOT NULL,
        payload_json TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS meal_checklist_days (
        day_number INTEGER PRIMARY KEY,
        pre_workout INTEGER NOT NULL DEFAULT 0,
        breakfast INTEGER NOT NULL DEFAULT 0,
        lunch INTEGER NOT NULL DEFAULT 0,
        snack INTEGER NOT NULL DEFAULT 0,
        dinner INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS diet_matrix_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        item_order INTEGER NOT NULL,
        meal_slot TEXT NOT NULL,
        food_name TEXT NOT NULL,
        quantity_label TEXT NOT NULL,
        prep_type TEXT NOT NULL,
        protein_g REAL NOT NULL,
        calories_kcal REAL NOT NULL,
        swap_idea TEXT
      )
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS strength_benchmarks (
        milestone_label TEXT PRIMARY KEY,
        milestone_date TEXT NOT NULL,
        goblet_squat_max_kg REAL NOT NULL DEFAULT 0,
        flat_bench_max_kg REAL NOT NULL DEFAULT 0,
        one_arm_row_max_kg REAL NOT NULL DEFAULT 0
      )
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS wearable_daily_metrics (
        log_date TEXT PRIMARY KEY,
        steps INTEGER,
        active_calories_kcal REAL,
        distance_km REAL,
        avg_hr INTEGER,
        resting_hr INTEGER,
        sleep_hrs REAL,
        weight_kg REAL,
        workouts_json TEXT NOT NULL DEFAULT '[]',
        source TEXT NOT NULL DEFAULT 'manual',
        synced_at TEXT
      )
    ''');
  }

  // --- Reference Catalog ---
  Future<void> replaceCatalog({
    required List<FoodItem> foods,
    required List<FoodUnitItem> units,
    required List<FoodSynonymItem> synonyms,
    required List<SplitTemplateRow> templates,
  }) async {
    await transaction(() async {
      await customStatement('DELETE FROM food_units');
      await customStatement('DELETE FROM food_synonyms');
      await customStatement('DELETE FROM foods');
      await customStatement('DELETE FROM split_templates');

      for (final f in foods) {
        await customInsert(
          '''INSERT INTO foods (food_id, food_name, default_unit, carbs_g, fat_g, protein_g,
             calories_kcal, base_gram_weight, category_tag, prep_tag, verification_status,
             state, prep_method, fiber_100g, data_source, is_zero_cal_mineral)
             VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)''',
          variables: [
            Variable.withString(f.foodId),
            Variable.withString(f.foodName),
            Variable.withString(f.defaultUnit),
            Variable.withReal(f.carbsG),
            Variable.withReal(f.fatG),
            Variable.withReal(f.proteinG),
            Variable.withReal(f.caloriesKcal),
            Variable.withReal(f.baseGramWeight),
            Variable.withString(f.categoryTag),
            Variable.withString(f.prepTag),
            Variable.withString(f.verificationStatus),
            Variable(f.state),
            Variable(f.prepMethod),
            Variable(f.fiber100g),
            Variable(f.dataSource),
            Variable.withInt(f.isZeroCalMineral ? 1 : 0),
          ],
        );
      }

      for (final u in units) {
        await customInsert(
          '''INSERT INTO food_units (food_id, canonical_name, unit_key, unit_label, grams_per_unit, prep_method)
             VALUES (?, ?, ?, ?, ?, ?)''',
          variables: [
            Variable.withString(u.foodId),
            Variable.withString(u.canonicalName),
            Variable.withString(u.unitKey),
            Variable.withString(u.unitLabel),
            Variable.withReal(u.gramsPerUnit),
            Variable.withString(u.prepMethod),
          ],
        );
      }

      for (final s in synonyms) {
        await customInsert(
          '''INSERT INTO food_synonyms (synonym_term, target_canonical, scope, region)
             VALUES (?, ?, ?, ?)''',
          variables: [
            Variable.withString(s.synonymTerm),
            Variable.withString(s.targetCanonical),
            Variable.withString(s.scope),
            Variable.withString(s.region),
          ],
        );
      }

      for (final t in templates) {
        await customInsert(
          '''INSERT INTO split_templates (template_id, split_name, default_days, day_order, day_label, day_type, muscle_groups_csv)
             VALUES (?, ?, ?, ?, ?, ?, ?)''',
          variables: [
            Variable.withString(t.templateId),
            Variable.withString(t.splitName),
            Variable.withInt(t.defaultDays),
            Variable.withInt(t.dayOrder),
            Variable.withString(t.dayLabel),
            Variable.withString(t.dayType),
            Variable.withString(t.muscleGroupsCsv),
          ],
        );
      }
    });
  }

  Future<List<FoodItem>> loadFoods() async {
    final rows = await customSelect('SELECT * FROM foods ORDER BY food_name').get();
    return rows.map((r) => FoodItem(
          foodId: r.read<String>('food_id'),
          foodName: r.read<String>('food_name'),
          defaultUnit: r.read<String>('default_unit'),
          carbsG: r.read<double>('carbs_g'),
          fatG: r.read<double>('fat_g'),
          proteinG: r.read<double>('protein_g'),
          caloriesKcal: r.read<double>('calories_kcal'),
          baseGramWeight: r.read<double>('base_gram_weight'),
          categoryTag: r.read<String>('category_tag'),
          prepTag: r.read<String>('prep_tag'),
          verificationStatus: r.read<String>('verification_status'),
          state: r.readNullable<String>('state'),
          prepMethod: r.readNullable<String>('prep_method'),
          fiber100g: r.readNullable<double>('fiber_100g'),
          dataSource: r.readNullable<String>('data_source'),
          isZeroCalMineral: r.read<int>('is_zero_cal_mineral') == 1,
        )).toList();
  }

  Future<List<FoodUnitItem>> loadUnitsForFood(String foodId) async {
    final rows = await customSelect(
      'SELECT * FROM food_units WHERE food_id = ? ORDER BY unit_key',
      variables: [Variable.withString(foodId)],
    ).get();
    return rows.map((r) => FoodUnitItem(
          foodId: r.read<String>('food_id'),
          canonicalName: r.read<String>('canonical_name'),
          unitKey: r.read<String>('unit_key'),
          unitLabel: r.read<String>('unit_label'),
          gramsPerUnit: r.read<double>('grams_per_unit'),
          prepMethod: r.read<String>('prep_method'),
        )).toList();
  }

  Future<List<FoodUnitItem>> loadAllFoodUnits() async {
    final rows = await customSelect('SELECT * FROM food_units').get();
    return rows.map((r) => FoodUnitItem(
          foodId: r.read<String>('food_id'),
          canonicalName: r.read<String>('canonical_name'),
          unitKey: r.read<String>('unit_key'),
          unitLabel: r.read<String>('unit_label'),
          gramsPerUnit: r.read<double>('grams_per_unit'),
          prepMethod: r.read<String>('prep_method'),
        )).toList();
  }

  Future<List<FoodSynonymItem>> loadSynonyms() async {
    final rows = await customSelect('SELECT * FROM food_synonyms').get();
    return rows.map((r) => FoodSynonymItem(
          synonymTerm: r.read<String>('synonym_term'),
          targetCanonical: r.read<String>('target_canonical'),
          scope: r.read<String>('scope'),
          region: r.read<String>('region'),
        )).toList();
  }

  Future<List<SplitTemplateRow>> loadSplitTemplates() async {
    final rows = await customSelect(
      'SELECT * FROM split_templates ORDER BY template_id, day_order',
    ).get();
    return rows.map((r) => SplitTemplateRow(
          templateId: r.read<String>('template_id'),
          splitName: r.read<String>('split_name'),
          defaultDays: r.read<int>('default_days'),
          dayOrder: r.read<int>('day_order'),
          dayLabel: r.read<String>('day_label'),
          dayType: r.read<String>('day_type'),
          muscleGroupsCsv: r.read<String>('muscle_groups_csv'),
        )).toList();
  }

  // --- Config ---
  Future<void> saveConfigMap(Map<String, String> settings) async {
    await transaction(() async {
      for (final e in settings.entries) {
        await customInsert(
          'INSERT OR REPLACE INTO global_config (setting_key, setting_value) VALUES (?, ?)',
          variables: [Variable.withString(e.key), Variable.withString(e.value)],
        );
      }
    });
  }

  Future<Map<String, String>> loadConfigMap() async {
    final rows = await customSelect('SELECT * FROM global_config').get();
    return {
      for (final r in rows) r.read<String>('setting_key'): r.read<String>('setting_value'),
    };
  }

  // --- Workout Plan ---
  Future<void> saveWorkoutPlan(
    List<WorkoutDayConfig> days,
    List<WorkoutExerciseConfig> exercises,
  ) async {
    await transaction(() async {
      await customStatement('DELETE FROM user_workout_exercises');
      await customStatement('DELETE FROM user_workout_days');
      for (final d in days) {
        await customInsert(
          '''INSERT INTO user_workout_days (day_id, plan_status, template_id, day_order, day_label, day_type, muscle_groups_csv)
             VALUES (?, ?, ?, ?, ?, ?, ?)''',
          variables: [
            Variable.withString(d.dayId),
            Variable.withString(d.planStatus),
            Variable.withString(d.templateId),
            Variable.withInt(d.dayOrder),
            Variable.withString(d.dayLabel),
            Variable.withString(d.dayType),
            Variable.withString(d.muscleGroupsCsv),
          ],
        );
      }
      for (final ex in exercises) {
        await customInsert(
          '''INSERT INTO user_workout_exercises (exercise_id, day_id, exercise_order, exercise_name, primary_muscle,
             secondary_muscle, target_sets, target_reps, target_load_lbs, intensity_type, intensity_target, load_unit)
             VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)''',
          variables: [
            Variable.withString(ex.exerciseId),
            Variable.withString(ex.dayId),
            Variable.withInt(ex.exerciseOrder),
            Variable.withString(ex.exerciseName),
            Variable.withString(ex.primaryMuscle),
            Variable(ex.secondaryMuscle),
            Variable.withInt(ex.targetSets),
            Variable.withString(ex.targetReps),
            Variable.withReal(ex.targetLoadLbs),
            Variable.withString(ex.intensityType),
            Variable.withReal(ex.intensityTarget),
            Variable.withString(ex.loadUnit),
          ],
        );
      }
    });
  }

  Future<List<WorkoutDayConfig>> loadWorkoutDays() async {
    final rows = await customSelect('SELECT * FROM user_workout_days ORDER BY day_order').get();
    return rows.map((r) => WorkoutDayConfig(
          dayId: r.read<String>('day_id'),
          planStatus: r.read<String>('plan_status'),
          templateId: r.read<String>('template_id'),
          dayOrder: r.read<int>('day_order'),
          dayLabel: r.read<String>('day_label'),
          dayType: r.read<String>('day_type'),
          muscleGroupsCsv: r.read<String>('muscle_groups_csv'),
        )).toList();
  }

  Future<List<WorkoutExerciseConfig>> loadWorkoutExercises() async {
    final rows = await customSelect(
      'SELECT * FROM user_workout_exercises ORDER BY day_id, exercise_order',
    ).get();
    return rows.map((r) => WorkoutExerciseConfig(
          exerciseId: r.read<String>('exercise_id'),
          dayId: r.read<String>('day_id'),
          exerciseOrder: r.read<int>('exercise_order'),
          exerciseName: r.read<String>('exercise_name'),
          primaryMuscle: r.read<String>('primary_muscle'),
          secondaryMuscle: r.readNullable<String>('secondary_muscle'),
          targetSets: r.read<int>('target_sets'),
          targetReps: r.read<String>('target_reps'),
          targetLoadLbs: r.read<double>('target_load_lbs'),
          intensityType: r.read<String>('intensity_type'),
          intensityTarget: r.read<double>('intensity_target'),
          loadUnit: r.read<String>('load_unit'),
        )).toList();
  }

  // --- Nutrition Logs ---
  Future<int> insertNutritionLog(NutritionLogEntry entry) async {
    return customInsert(
      '''INSERT OR REPLACE INTO nutrition_logs (client_entry_id, logged_at, log_date, slot, food_id, food_name,
         quantity, unit_key, grams_resolved, protein_g, carbs_g, fat_g, calories_kcal)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)''',
      variables: [
        Variable.withString(entry.clientEntryId),
        Variable.withString(entry.loggedAtIso),
        Variable.withString(entry.logDate),
        Variable.withString(entry.slot),
        Variable.withString(entry.foodId),
        Variable.withString(entry.foodName),
        Variable.withReal(entry.quantity),
        Variable.withString(entry.unitKey),
        Variable.withReal(entry.gramsResolved),
        Variable.withReal(entry.proteinG),
        Variable.withReal(entry.carbsG),
        Variable.withReal(entry.fatG),
        Variable.withReal(entry.caloriesKcal),
      ],
    );
  }

  Future<void> deleteNutritionLog(String clientEntryId) async {
    await customUpdate(
      'DELETE FROM nutrition_logs WHERE client_entry_id = ?',
      variables: [Variable.withString(clientEntryId)],
    );
  }

  Future<List<NutritionLogEntry>> loadNutritionLogs({String? logDate}) async {
    final rows = logDate == null
        ? await customSelect('SELECT * FROM nutrition_logs ORDER BY logged_at DESC').get()
        : await customSelect(
            'SELECT * FROM nutrition_logs WHERE log_date = ? ORDER BY logged_at ASC',
            variables: [Variable.withString(logDate)],
          ).get();
    return rows.map((r) => NutritionLogEntry(
          id: r.read<int>('id'),
          clientEntryId: r.read<String>('client_entry_id'),
          loggedAtIso: r.read<String>('logged_at'),
          logDate: r.read<String>('log_date'),
          slot: r.read<String>('slot'),
          foodId: r.read<String>('food_id'),
          foodName: r.read<String>('food_name'),
          quantity: r.read<double>('quantity'),
          unitKey: r.read<String>('unit_key'),
          gramsResolved: r.read<double>('grams_resolved'),
          proteinG: r.read<double>('protein_g'),
          carbsG: r.read<double>('carbs_g'),
          fatG: r.read<double>('fat_g'),
          caloriesKcal: r.read<double>('calories_kcal'),
        )).toList();
  }

  // --- Daily Logs ---
  Future<void> upsertDailyLog(DailyLogEntry dl) async {
    await customInsert(
      '''INSERT OR REPLACE INTO daily_logs (day_number, log_date, weight_kg, steps, workout_status,
         protein_target_g, protein_taken_g, cal_target, cal_taken, sleep_hrs, water_l,
         soreness, digestion, resting_hr, readiness_score, ai_action, notes)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)''',
      variables: [
        Variable.withInt(dl.dayNumber),
        Variable.withString(dl.logDate),
        Variable(dl.weightKg),
        Variable(dl.steps),
        Variable(dl.workoutStatus),
        Variable(dl.proteinTargetG),
        Variable(dl.proteinTakenG),
        Variable(dl.calTarget),
        Variable(dl.calTaken),
        Variable(dl.sleepHrs),
        Variable(dl.waterL),
        Variable(dl.soreness),
        Variable(dl.digestion),
        Variable(dl.restingHr),
        Variable(dl.readinessScore),
        Variable(dl.aiAction),
        Variable(dl.notes),
      ],
    );
  }

  Future<List<DailyLogEntry>> loadDailyLogs() async {
    final rows = await customSelect('SELECT * FROM daily_logs ORDER BY log_date ASC').get();
    return rows.map((r) => DailyLogEntry(
          dayNumber: r.read<int>('day_number'),
          logDate: r.read<String>('log_date'),
          weightKg: r.readNullable<double>('weight_kg'),
          steps: r.readNullable<int>('steps'),
          workoutStatus: r.readNullable<String>('workout_status'),
          proteinTargetG: r.readNullable<double>('protein_target_g'),
          proteinTakenG: r.readNullable<double>('protein_taken_g'),
          calTarget: r.readNullable<double>('cal_target'),
          calTaken: r.readNullable<double>('cal_taken'),
          sleepHrs: r.readNullable<double>('sleep_hrs'),
          waterL: r.readNullable<double>('water_l'),
          soreness: r.readNullable<int>('soreness'),
          digestion: r.readNullable<String>('digestion'),
          restingHr: r.readNullable<int>('resting_hr'),
          readinessScore: r.readNullable<double>('readiness_score'),
          aiAction: r.readNullable<String>('ai_action'),
          notes: r.readNullable<String>('notes'),
        )).toList();
  }

  // --- Workout Session Logs ---
  Future<void> upsertWorkoutSessionLog(WorkoutSessionLog log) async {
    final setsJson = jsonEncode(log.sets.map((s) => s.toJson()).toList());
    await customInsert(
      '''INSERT OR REPLACE INTO workout_logs (day_label, log_date, split_name, exercise_name,
         target_sets, target_reps, coach_command, total_tonnage_kg, estimated_1rm_kg, notes, sets_json)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)''',
      variables: [
        Variable.withString(log.dayLabel),
        Variable.withString(log.logDate),
        Variable.withString(log.splitName),
        Variable.withString(log.exerciseName),
        Variable.withInt(log.targetSets),
        Variable.withString(log.targetReps),
        Variable.withString(log.coachCommand),
        Variable.withReal(log.totalTonnageKg),
        Variable.withReal(log.estimated1RmKg),
        Variable(log.notes),
        Variable.withString(setsJson),
      ],
    );
  }

  Future<List<WorkoutSessionLog>> loadWorkoutSessionLogs() async {
    final rows = await customSelect('SELECT * FROM workout_logs ORDER BY log_date DESC, id DESC').get();
    return rows.map((r) {
      final rawSets = jsonDecode(r.read<String>('sets_json')) as List<dynamic>;
      final sets = rawSets
          .map((e) => WorkoutSetInput(
                setNumber: (e['set_number'] as num).toInt(),
                weight: (e['weight'] as num).toDouble(),
                reps: (e['reps'] as num).toInt(),
                unit: (e['unit'] as String?) ?? 'LBS',
              ))
          .toList();
      return WorkoutSessionLog(
        id: r.read<int>('id'),
        dayLabel: r.read<String>('day_label'),
        logDate: r.read<String>('log_date'),
        splitName: r.read<String>('split_name'),
        exerciseName: r.read<String>('exercise_name'),
        targetSets: r.read<int>('target_sets'),
        targetReps: r.read<String>('target_reps'),
        coachCommand: r.read<String>('coach_command'),
        totalTonnageKg: r.read<double>('total_tonnage_kg'),
        estimated1RmKg: r.read<double>('estimated_1rm_kg'),
        notes: r.readNullable<String>('notes'),
        sets: sets,
      );
    }).toList();
  }

  // --- Body Measurements ---
  Future<void> upsertBodyMeasurement(BodyMeasurementEntry bm) async {
    await customInsert(
      '''INSERT OR REPLACE INTO body_measurements (week_number, measured_date, weight_kg, navel_in, chest_in, right_bicep_in, right_thigh_in)
         VALUES (?, ?, ?, ?, ?, ?, ?)''',
      variables: [
        Variable.withInt(bm.weekNumber),
        Variable.withString(bm.measuredDate),
        Variable(bm.weightKg),
        Variable(bm.navelIn),
        Variable(bm.chestIn),
        Variable(bm.rightBicepIn),
        Variable(bm.rightThighIn),
      ],
    );
  }

  Future<List<BodyMeasurementEntry>> loadBodyMeasurements() async {
    final rows = await customSelect('SELECT * FROM body_measurements ORDER BY measured_date ASC').get();
    return rows.map((r) => BodyMeasurementEntry(
          id: r.read<int>('id'),
          weekNumber: r.read<int>('week_number'),
          measuredDate: r.read<String>('measured_date'),
          weightKg: r.readNullable<double>('weight_kg'),
          navelIn: r.readNullable<double>('navel_in'),
          chestIn: r.readNullable<double>('chest_in'),
          rightBicepIn: r.readNullable<double>('right_bicep_in'),
          rightThighIn: r.readNullable<double>('right_thigh_in'),
        )).toList();
  }

  // --- Budget Entries ---
  Future<void> insertBudgetEntry(BudgetEntryItem item) async {
    await customInsert(
      '''INSERT OR REPLACE INTO budget_entries (client_entry_id, week_number, entry_date, month_key, category, amount_inr, note)
         VALUES (?, ?, ?, ?, ?, ?, ?)''',
      variables: [
        Variable.withString(item.clientEntryId),
        Variable.withInt(item.weekNumber),
        Variable.withString(item.entryDate),
        Variable.withString(item.monthKey),
        Variable.withString(item.category),
        Variable.withReal(item.amountInr),
        Variable(item.note),
      ],
    );
  }

  Future<void> deleteBudgetEntry(String clientEntryId) async {
    await customUpdate(
      'DELETE FROM budget_entries WHERE client_entry_id = ?',
      variables: [Variable.withString(clientEntryId)],
    );
  }

  Future<List<BudgetEntryItem>> loadBudgetEntries({String? monthKey}) async {
    final rows = monthKey == null
        ? await customSelect('SELECT * FROM budget_entries ORDER BY entry_date DESC').get()
        : await customSelect(
            'SELECT * FROM budget_entries WHERE month_key = ? ORDER BY entry_date DESC',
            variables: [Variable.withString(monthKey)],
          ).get();
    return rows.map((r) => BudgetEntryItem(
          id: r.read<int>('id'),
          clientEntryId: r.read<String>('client_entry_id'),
          weekNumber: r.read<int>('week_number'),
          entryDate: r.read<String>('entry_date'),
          monthKey: r.read<String>('month_key'),
          category: r.read<String>('category'),
          amountInr: r.read<double>('amount_inr'),
          note: r.readNullable<String>('note'),
        )).toList();
  }

  // --- Offline SyncQueue ---
  Future<int> enqueueSync(String method, String endpoint, Map<String, dynamic> payload) {
    return customInsert(
      'INSERT INTO sync_queue (method, endpoint, payload_json, created_at) VALUES (?, ?, ?, ?)',
      variables: [
        Variable.withString(method),
        Variable.withString(endpoint),
        Variable.withString(jsonEncode(payload)),
        Variable.withString(DateTime.now().toUtc().toIso8601String()),
      ],
    );
  }

  Future<List<SyncQueueItem>> loadSyncQueue() async {
    final rows = await customSelect('SELECT * FROM sync_queue ORDER BY id ASC').get();
    return rows.map((r) => SyncQueueItem(
          id: r.read<int>('id'),
          method: r.read<String>('method'),
          endpoint: r.read<String>('endpoint'),
          payload: jsonDecode(r.read<String>('payload_json')) as Map<String, dynamic>,
          createdAt: r.read<String>('created_at'),
        )).toList();
  }

  Future<void> removeSyncQueueItem(int id) async {
    await customUpdate('DELETE FROM sync_queue WHERE id = ?', variables: [Variable.withInt(id)]);
  }

  Future<void> removeSyncQueueByClientEntry(String clientEntryId) async {
    await customUpdate(
      'DELETE FROM sync_queue WHERE payload_json LIKE ?',
      variables: [Variable.withString('%"client_entry_id":"$clientEntryId"%')],
    );
  }

  Future<void> insertCustomFood(FoodItem f) async {
    await customInsert(
      '''INSERT OR REPLACE INTO foods (food_id, food_name, default_unit, carbs_g, fat_g, protein_g,
         calories_kcal, base_gram_weight, category_tag, prep_tag, verification_status,
         state, prep_method, fiber_100g, data_source, is_zero_cal_mineral)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)''',
      variables: [
        Variable.withString(f.foodId),
        Variable.withString(f.foodName),
        Variable.withString(f.defaultUnit),
        Variable.withReal(f.carbsG),
        Variable.withReal(f.fatG),
        Variable.withReal(f.proteinG),
        Variable.withReal(f.caloriesKcal),
        Variable.withReal(f.baseGramWeight),
        Variable.withString(f.categoryTag),
        Variable.withString(f.prepTag),
        Variable.withString(f.verificationStatus),
        Variable(f.state),
        Variable(f.prepMethod),
        Variable(f.fiber100g),
        Variable(f.dataSource),
        Variable.withInt(f.isZeroCalMineral ? 1 : 0),
      ],
    );
  }

  Future<void> upsertMealChecklistRow(MealChecklistRow row) async {
    await customInsert(
      '''INSERT OR REPLACE INTO meal_checklist_days (day_number, pre_workout, breakfast, lunch, snack, dinner)
         VALUES (?, ?, ?, ?, ?, ?)''',
      variables: [
        Variable.withInt(row.dayNumber),
        Variable.withInt(row.preWorkout ? 1 : 0),
        Variable.withInt(row.breakfast ? 1 : 0),
        Variable.withInt(row.lunch ? 1 : 0),
        Variable.withInt(row.snack ? 1 : 0),
        Variable.withInt(row.dinner ? 1 : 0),
      ],
    );
  }

  Future<void> replaceMealChecklist(List<MealChecklistRow> rows) async {
    await transaction(() async {
      await customStatement('DELETE FROM meal_checklist_days');
      for (final r in rows) {
        await upsertMealChecklistRow(r);
      }
    });
  }

  Future<List<MealChecklistRow>> loadMealChecklist() async {
    final rows = await customSelect('SELECT * FROM meal_checklist_days ORDER BY day_number ASC').get();
    return rows.map((r) => MealChecklistRow(
          dayNumber: r.read<int>('day_number'),
          preWorkout: r.read<int>('pre_workout') == 1,
          breakfast: r.read<int>('breakfast') == 1,
          lunch: r.read<int>('lunch') == 1,
          snack: r.read<int>('snack') == 1,
          dinner: r.read<int>('dinner') == 1,
        )).toList();
  }

  Future<void> replaceDietMatrix(List<DietMatrixEntry> items) async {
    await transaction(() async {
      await customStatement('DELETE FROM diet_matrix_items');
      for (final item in items) {
        await insertDietMatrixItem(item);
      }
    });
  }

  Future<int> insertDietMatrixItem(DietMatrixEntry item) async {
    return customInsert(
      '''INSERT INTO diet_matrix_items (item_order, meal_slot, food_name, quantity_label, prep_type, protein_g, calories_kcal, swap_idea)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?)''',
      variables: [
        Variable.withInt(item.itemOrder),
        Variable.withString(item.mealSlot),
        Variable.withString(item.foodName),
        Variable.withString(item.quantityLabel),
        Variable.withString(item.prepType),
        Variable.withReal(item.proteinG),
        Variable.withReal(item.caloriesKcal),
        Variable(item.swapIdea),
      ],
    );
  }

  Future<void> updateDietMatrixItem(DietMatrixEntry item) async {
    if (item.id == null) return;
    await customUpdate(
      '''UPDATE diet_matrix_items SET meal_slot = ?, food_name = ?, quantity_label = ?, prep_type = ?, protein_g = ?, calories_kcal = ?, swap_idea = ? WHERE id = ?''',
      variables: [
        Variable.withString(item.mealSlot),
        Variable.withString(item.foodName),
        Variable.withString(item.quantityLabel),
        Variable.withString(item.prepType),
        Variable.withReal(item.proteinG),
        Variable.withReal(item.caloriesKcal),
        Variable(item.swapIdea),
        Variable.withInt(item.id!),
      ],
    );
  }

  Future<void> deleteDietMatrixItem(int id) async {
    await customUpdate('DELETE FROM diet_matrix_items WHERE id = ?', variables: [Variable.withInt(id)]);
  }

  Future<List<DietMatrixEntry>> loadDietMatrix() async {
    final rows = await customSelect('SELECT * FROM diet_matrix_items ORDER BY item_order ASC, id ASC').get();
    return rows.map((r) => DietMatrixEntry(
          id: r.read<int>('id'),
          itemOrder: r.read<int>('item_order'),
          mealSlot: r.read<String>('meal_slot'),
          foodName: r.read<String>('food_name'),
          quantityLabel: r.read<String>('quantity_label'),
          prepType: r.read<String>('prep_type'),
          proteinG: r.read<double>('protein_g'),
          caloriesKcal: r.read<double>('calories_kcal'),
          swapIdea: r.readNullable<String>('swap_idea'),
        )).toList();
  }

  Future<void> replaceStrengthBenchmarks(List<StrengthBenchmarkRow> items) async {
    await transaction(() async {
      await customStatement('DELETE FROM strength_benchmarks');
      for (final b in items) {
        await customInsert(
          '''INSERT OR REPLACE INTO strength_benchmarks (milestone_label, milestone_date, goblet_squat_max_kg, flat_bench_max_kg, one_arm_row_max_kg)
             VALUES (?, ?, ?, ?, ?)''',
          variables: [
            Variable.withString(b.milestoneLabel),
            Variable.withString(b.milestoneDate),
            Variable.withReal(b.gobletSquatMaxKg),
            Variable.withReal(b.flatBenchMaxKg),
            Variable.withReal(b.oneArmRowMaxKg),
          ],
        );
      }
    });
  }

  Future<List<StrengthBenchmarkRow>> loadStrengthBenchmarks() async {
    final rows = await customSelect('SELECT * FROM strength_benchmarks ORDER BY milestone_date ASC').get();
    return rows.map((r) => StrengthBenchmarkRow(
          milestoneLabel: r.read<String>('milestone_label'),
          milestoneDate: r.read<String>('milestone_date'),
          gobletSquatMaxKg: r.read<double>('goblet_squat_max_kg'),
          flatBenchMaxKg: r.read<double>('flat_bench_max_kg'),
          oneArmRowMaxKg: r.read<double>('one_arm_row_max_kg'),
        )).toList();
  }

  // --- Wearable Daily Metrics ---
  Future<void> upsertWearableSnapshot(WearableDailySnapshot s) async {
    final existing = await customSelect(
      'SELECT * FROM wearable_daily_metrics WHERE log_date = ?',
      variables: [Variable.withString(s.logDate)],
    ).getSingleOrNull();

    WearableDailySnapshot toSave = s;
    if (existing != null) {
      final rawWks = jsonDecode(existing.read<String>('workouts_json')) as List<dynamic>;
      final cur = WearableDailySnapshot(
        logDate: existing.read<String>('log_date'),
        steps: existing.readNullable<int>('steps'),
        activeCaloriesKcal: existing.readNullable<double>('active_calories_kcal'),
        distanceKm: existing.readNullable<double>('distance_km'),
        avgHeartRateBpm: existing.readNullable<int>('avg_hr'),
        restingHeartRateBpm: existing.readNullable<int>('resting_hr'),
        sleepHrs: existing.readNullable<double>('sleep_hrs'),
        weightKg: existing.readNullable<double>('weight_kg'),
        workouts: rawWks
            .whereType<Map<String, dynamic>>()
            .map(WearableWorkoutSummary.fromJson)
            .toList(),
        source: existing.read<String>('source'),
        syncedAtIso: existing.readNullable<String>('synced_at'),
      );
      toSave = cur.mergeWith(s);
    }

    await customInsert(
      '''INSERT OR REPLACE INTO wearable_daily_metrics
         (log_date, steps, active_calories_kcal, distance_km, avg_hr, resting_hr,
          sleep_hrs, weight_kg, workouts_json, source, synced_at)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)''',
      variables: [
        Variable.withString(toSave.logDate),
        Variable(toSave.steps),
        Variable(toSave.activeCaloriesKcal),
        Variable(toSave.distanceKm),
        Variable(toSave.avgHeartRateBpm),
        Variable(toSave.restingHeartRateBpm),
        Variable(toSave.sleepHrs),
        Variable(toSave.weightKg),
        Variable.withString(jsonEncode(toSave.workouts.map((w) => w.toJson()).toList())),
        Variable.withString(toSave.source),
        Variable(toSave.syncedAtIso),
      ],
    );
  }

  Future<void> upsertWearableSnapshots(List<WearableDailySnapshot> snapshots) async {
    if (snapshots.isEmpty) return;
    await transaction(() async {
      for (final s in snapshots) {
        await upsertWearableSnapshot(s);
      }
    });
  }

  Future<List<WearableDailySnapshot>> loadWearableSnapshots() async {
    final rows = await customSelect(
      'SELECT * FROM wearable_daily_metrics ORDER BY log_date DESC',
    ).get();
    return rows.map((r) {
      final rawWks = jsonDecode(r.read<String>('workouts_json')) as List<dynamic>;
      return WearableDailySnapshot(
        logDate: r.read<String>('log_date'),
        steps: r.readNullable<int>('steps'),
        activeCaloriesKcal: r.readNullable<double>('active_calories_kcal'),
        distanceKm: r.readNullable<double>('distance_km'),
        avgHeartRateBpm: r.readNullable<int>('avg_hr'),
        restingHeartRateBpm: r.readNullable<int>('resting_hr'),
        sleepHrs: r.readNullable<double>('sleep_hrs'),
        weightKg: r.readNullable<double>('weight_kg'),
        workouts: rawWks
            .whereType<Map<String, dynamic>>()
            .map(WearableWorkoutSummary.fromJson)
            .toList(),
        source: r.read<String>('source'),
        syncedAtIso: r.readNullable<String>('synced_at'),
      );
    }).toList();
  }
}
