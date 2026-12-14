import '../../domain/models/domain_models.dart';
import '../local/app_database.dart';
import '../remote/api_client.dart';

class SyncReport {
  final int pushedCount;
  final int foodsSynced;
  final String? versionHash;
  final DateTime syncedAt;

  const SyncReport({
    required this.pushedCount,
    required this.foodsSynced,
    this.versionHash,
    required this.syncedAt,
  });
}

class SyncService {
  final AppDatabase db;
  final ApiClient api;

  const SyncService({required this.db, required this.api});

  /// Push all pending offline mutations first, then pull /foods/sync and /bootstrap.
  Future<SyncReport> syncNow({String? currentVersionHash}) async {
    int pushed = 0;
    final pending = await db.loadSyncQueue();
    for (final item in pending) {
      await api.sendMutation(item.method, item.endpoint, item.payload);
      await db.removeSyncQueueItem(item.id);
      pushed++;
    }

    final boot = await api.getBootstrap();
    final remoteHash = boot['food_sync_version_hash'] as String?;

    int foodsSynced = 0;
    if (remoteHash == null || remoteHash != currentVersionHash) {
      final catalog = await api.getFoodsSync();
      final foods = (catalog['foods'] as List<dynamic>? ?? [])
          .map((e) => FoodItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      final units = (catalog['food_units'] as List<dynamic>? ?? [])
          .map((e) => FoodUnitItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      final syns = (catalog['food_synonyms'] as List<dynamic>? ?? [])
          .map((e) => FoodSynonymItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      final templates = (catalog['split_templates'] as List<dynamic>? ?? [])
          .map((e) => SplitTemplateRow.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();

      await db.replaceCatalog(
        foods: foods,
        units: units,
        synonyms: syns,
        templates: templates,
      );
      foodsSynced = foods.length;
    }

    final cfgRaw = Map<String, dynamic>.from((boot['config'] as Map?) ?? {});
    if (cfgRaw.isNotEmpty) {
      await db.saveConfigMap({
        for (final e in cfgRaw.entries) e.key: e.value.toString(),
      });
    }

    final planRaw = Map<String, dynamic>.from((boot['workout_plan'] as Map?) ?? {});
    if (planRaw.isNotEmpty) {
      final daysList = (planRaw['days'] as List<dynamic>? ?? []).map((d) {
        final m = Map<String, dynamic>.from(d as Map);
        return WorkoutDayConfig(
          dayId: m['day_id'] as String,
          templateId: (m['template_id'] as String?) ?? 'PPL',
          dayOrder: (m['day_order'] as num).toInt(),
          dayLabel: m['day_label'] as String,
          dayType: m['day_type'] as String,
          muscleGroupsCsv: (m['muscle_groups_csv'] as String?) ?? '',
        );
      }).toList();

      final exList = (planRaw['exercises'] as List<dynamic>? ?? []).map((ex) {
        final m = Map<String, dynamic>.from(ex as Map);
        return WorkoutExerciseConfig(
          exerciseId: m['exercise_id'] as String,
          dayId: m['day_id'] as String,
          exerciseOrder: (m['exercise_order'] as num).toInt(),
          exerciseName: m['exercise_name'] as String,
          primaryMuscle: m['primary_muscle'] as String,
          secondaryMuscle: m['secondary_muscle'] as String?,
          targetSets: (m['target_sets'] as num).toInt(),
          targetReps: m['target_reps'].toString(),
          targetLoadLbs: ((m['target_load_lbs'] as num?) ?? 0).toDouble(),
          intensityType: (m['intensity_type'] as String?) ?? 'RPE',
          intensityTarget: ((m['intensity_target'] as num?) ?? 8.0).toDouble(),
          loadUnit: (m['load_unit'] as String?) ?? 'LBS',
        );
      }).toList();

      if (daysList.isNotEmpty) {
        await db.saveWorkoutPlan(daysList, exList);
      }
    }

    final dietRaw = (boot['diet_matrix'] as List<dynamic>? ?? []).map((e) {
      final m = Map<String, dynamic>.from(e as Map);
      return DietMatrixEntry(
        id: (m['id'] as num?)?.toInt(),
        itemOrder: (m['item_order'] as num?)?.toInt() ?? 1,
        mealSlot: m['meal_slot'] as String,
        foodName: m['food_name'] as String,
        quantityLabel: m['quantity_label'] as String,
        prepType: (m['prep_type'] as String?) ?? 'Raw',
        proteinG: ((m['protein_g'] as num?) ?? 0).toDouble(),
        caloriesKcal: ((m['calories_kcal'] as num?) ?? 0).toDouble(),
        swapIdea: m['swap_idea'] as String?,
      );
    }).toList();
    if (dietRaw.isNotEmpty) {
      await db.replaceDietMatrix(dietRaw);
    }

    final dlRes = await api.getDailyLogs();
    final dlItems = (dlRes['items'] as List<dynamic>? ?? []);
    for (final raw in dlItems) {
      final m = Map<String, dynamic>.from(raw as Map);
      await db.upsertDailyLog(DailyLogEntry(
        dayNumber: (m['day_number'] as num).toInt(),
        logDate: m['log_date'] as String,
        weightKg: (m['weight_kg'] as num?)?.toDouble(),
        steps: (m['steps'] as num?)?.toInt(),
        workoutStatus: m['workout_status'] as String?,
        proteinTargetG: (m['protein_target_g'] as num?)?.toDouble(),
        proteinTakenG: (m['protein_taken_g'] as num?)?.toDouble(),
        calTarget: (m['cal_target'] as num?)?.toDouble(),
        calTaken: (m['cal_taken'] as num?)?.toDouble(),
        sleepHrs: (m['sleep_hrs'] as num?)?.toDouble(),
        waterL: (m['water_l'] as num?)?.toDouble(),
        soreness: (m['soreness'] as num?)?.toInt(),
        digestion: m['digestion'] as String?,
        restingHr: (m['resting_hr'] as num?)?.toInt(),
        readinessScore: (m['readiness_score'] as num?)?.toDouble(),
        aiAction: m['ai_action'] as String?,
        notes: m['notes'] as String?,
      ));
    }

    final bmRes = await api.getBodyMeasurements();
    for (final raw in (bmRes['items'] as List<dynamic>? ?? [])) {
      final m = Map<String, dynamic>.from(raw as Map);
      await db.upsertBodyMeasurement(BodyMeasurementEntry(
        weekNumber: (m['week_number'] as num).toInt(),
        measuredDate: m['measured_date'] as String,
        weightKg: (m['weight_kg'] as num?)?.toDouble(),
        navelIn: (m['navel_in'] as num?)?.toDouble(),
        chestIn: (m['chest_in'] as num?)?.toDouble(),
        rightBicepIn: (m['right_bicep_in'] as num?)?.toDouble(),
        rightThighIn: (m['right_thigh_in'] as num?)?.toDouble(),
      ));
    }

    final chkRes = await api.getMealChecklist();
    final chkList = (chkRes['items'] as List<dynamic>? ?? []).map((raw) {
      final m = Map<String, dynamic>.from(raw as Map);
      return MealChecklistRow(
        dayNumber: (m['day_number'] as num).toInt(),
        preWorkout: (m['pre_workout'] as bool?) ?? false,
        breakfast: (m['breakfast'] as bool?) ?? false,
        lunch: (m['lunch'] as bool?) ?? false,
        snack: (m['snack'] as bool?) ?? false,
        dinner: (m['dinner'] as bool?) ?? false,
      );
    }).toList();
    if (chkList.isNotEmpty) {
      await db.replaceMealChecklist(chkList);
    }

    final sbRes = await api.getStrengthBenchmarks();
    final sbList = (sbRes['milestones'] as List<dynamic>? ?? []).map((raw) {
      final m = Map<String, dynamic>.from(raw as Map);
      return StrengthBenchmarkRow(
        milestoneLabel: m['milestone_label'] as String,
        milestoneDate: m['milestone_date'] as String,
        gobletSquatMaxKg: ((m['goblet_squat_max_kg'] as num?) ?? 0).toDouble(),
        flatBenchMaxKg: ((m['flat_bench_max_kg'] as num?) ?? 0).toDouble(),
        oneArmRowMaxKg: ((m['one_arm_row_max_kg'] as num?) ?? 0).toDouble(),
      );
    }).toList();
    if (sbList.isNotEmpty) {
      await db.replaceStrengthBenchmarks(sbList);
    }

    return SyncReport(
      pushedCount: pushed,
      foodsSynced: foodsSynced,
      versionHash: remoteHash,
      syncedAt: DateTime.now(),
    );
  }
}
