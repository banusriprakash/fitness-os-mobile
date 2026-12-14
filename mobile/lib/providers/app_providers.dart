import 'dart:convert';

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../data/local/app_database.dart';
import '../data/remote/api_client.dart';
import '../data/sync/sync_service.dart';
import '../data/wearable/fitbit_web_service.dart';
import '../data/wearable/strava_web_service.dart';
import '../data/wearable/wearable_service.dart';
import '../data/wearable/wearable_service_factory.dart';
import '../data/wearable/web_oauth_bridge.dart';
import '../domain/engines/calc_engine.dart';
import '../domain/engines/search_engine.dart';
import '../domain/engines/workout_engine.dart';
import '../domain/models/domain_models.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  throw UnimplementedError('Override appDatabaseProvider in ProviderScope');
});

final wearableServiceProvider = Provider<WearableService>((ref) {
  return createPlatformWearableService();
});

final webOAuthBridgeProvider = Provider<WebOAuthBridge>((ref) {
  return createWebOAuthBridge();
});

final apiBaseUrlProvider = StateProvider<String>(
  (ref) => kIsWeb ? 'http://127.0.0.1:8000' : 'http://10.0.2.2:8000',
);

final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient(baseUrl: ref.watch(apiBaseUrlProvider));
});

final syncServiceProvider = Provider<SyncService>((ref) {
  return SyncService(
    db: ref.watch(appDatabaseProvider),
    api: ref.watch(apiClientProvider),
  );
});

final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.light);

final selectedDateProvider = StateProvider<DateTime>((ref) => DateTime.now());

/// 0: Workouts, 1: Workout Plan, 2: Macro Builder, 3: Today's Meals, 4: Food Library,
/// 5: Overview, 6: Weekly Trends, 7: Personal Records, 8: Body Stats, 9: Food & Supp Spend
final activeModuleProvider = StateProvider<int>((ref) => 0);

/// 'All Modules', 'Daily Flow', 'Nutrition', 'Analytics'
final moduleCategoryProvider = StateProvider<String>((ref) => 'All Modules');

class FitnessState {
  final bool loading;
  final GlobalConfigState config;
  final List<FoodItem> foods;
  final Map<String, List<FoodUnitItem>> foodUnitsByFood;
  final List<FoodSynonymItem> synonyms;
  final List<SplitTemplateRow> splitTemplates;
  final List<WorkoutDayConfig> workoutDays;
  final List<WorkoutExerciseConfig> workoutExercises;
  final List<DailyLogEntry> dailyLogs;
  final List<NutritionLogEntry> nutritionLogs;
  final List<WorkoutSessionLog> workoutLogs;
  final List<BodyMeasurementEntry> bodyMeasurements;
  final List<BudgetEntryItem> budgetEntries;
  final List<MealChecklistRow> mealChecklist;
  final List<DietMatrixEntry> dietMatrix;
  final List<StrengthBenchmarkRow> strengthBenchmarks;
  final List<WearableDailySnapshot> wearableSnapshots;
  final WearableConnectionStatus wearableStatus;
  final OAuthProviderStatus fitbitStatus;
  final OAuthProviderStatus stravaStatus;
  final DateTime? lastWearableSyncAt;
  final String? wearableMessage;
  final bool wearableSyncing;
  final int pendingSyncCount;
  final DateTime? lastSyncedAt;
  final String? syncVersionHash;
  final String? syncError;

  const FitnessState({
    this.loading = true,
    this.config = const GlobalConfigState(),
    this.foods = const [],
    this.foodUnitsByFood = const {},
    this.synonyms = const [],
    this.splitTemplates = const [],
    this.workoutDays = const [],
    this.workoutExercises = const [],
    this.dailyLogs = const [],
    this.nutritionLogs = const [],
    this.workoutLogs = const [],
    this.bodyMeasurements = const [],
    this.budgetEntries = const [],
    this.mealChecklist = const [],
    this.dietMatrix = const [],
    this.strengthBenchmarks = const [],
    this.wearableSnapshots = const [],
    this.wearableStatus = kIsWeb ? WearableConnectionStatus.webFallback : WearableConnectionStatus.disconnected,
    this.fitbitStatus = const OAuthProviderStatus(provider: 'fitbit'),
    this.stravaStatus = const OAuthProviderStatus(provider: 'strava'),
    this.lastWearableSyncAt,
    this.wearableMessage,
    this.wearableSyncing = false,
    this.pendingSyncCount = 0,
    this.lastSyncedAt,
    this.syncVersionHash,
    this.syncError,
  });

  WearableDailySnapshot? wearableForDate(String dateStr) {
    for (final s in wearableSnapshots) {
      if (s.logDate == dateStr) return s;
    }
    return null;
  }

  String? wearableProviderBadge(String dateStr) {
    final snap = wearableForDate(dateStr);
    final src = snap?.source.toLowerCase();
    if (src != null && src.isNotEmpty) {
      if (src == 'fitbit+strava') return 'Synced via Fitbit & Strava';
      if (src == 'fitbit') return 'Synced via Fitbit';
      if (src == 'strava') return 'Synced via Strava';
      if (src == 'health_connect') return 'Synced via Health Connect';
      if (src == 'apple_healthkit') return 'Synced via Apple HealthKit';
      if (src == 'import' || src == 'manual') return 'Manual / CSV Import';
    }
    if (fitbitStatus.isConnected && stravaStatus.isConnected) return 'Synced via Fitbit & Strava';
    if (fitbitStatus.isConnected) return 'Synced via Fitbit';
    if (stravaStatus.isConnected) return 'Synced via Strava';
    return null;
  }

  /// Effective calorie budget: strictly defaults to `config.kcalTarget` unless
  /// the user explicitly turned on `addWatchCaloriesToBudget` (prevents double-counting TDEE).
  double effectiveCalorieTargetForDate(String dateStr) {
    if (!config.addWatchCaloriesToBudget) return config.kcalTarget;
    final bonus = wearableForDate(dateStr)?.activeCaloriesKcal ?? 0.0;
    return CalcEngine.roundExact(config.kcalTarget + bonus, 0);
  }

  FitnessState copyWith({
    bool? loading,
    GlobalConfigState? config,
    List<FoodItem>? foods,
    Map<String, List<FoodUnitItem>>? foodUnitsByFood,
    List<FoodSynonymItem>? synonyms,
    List<SplitTemplateRow>? splitTemplates,
    List<WorkoutDayConfig>? workoutDays,
    List<WorkoutExerciseConfig>? workoutExercises,
    List<DailyLogEntry>? dailyLogs,
    List<NutritionLogEntry>? nutritionLogs,
    List<WorkoutSessionLog>? workoutLogs,
    List<BodyMeasurementEntry>? bodyMeasurements,
    List<BudgetEntryItem>? budgetEntries,
    List<MealChecklistRow>? mealChecklist,
    List<DietMatrixEntry>? dietMatrix,
    List<StrengthBenchmarkRow>? strengthBenchmarks,
    List<WearableDailySnapshot>? wearableSnapshots,
    WearableConnectionStatus? wearableStatus,
    OAuthProviderStatus? fitbitStatus,
    OAuthProviderStatus? stravaStatus,
    DateTime? lastWearableSyncAt,
    String? wearableMessage,
    bool? wearableSyncing,
    int? pendingSyncCount,
    DateTime? lastSyncedAt,
    String? syncVersionHash,
    String? syncError,
  }) {
    return FitnessState(
      loading: loading ?? this.loading,
      config: config ?? this.config,
      foods: foods ?? this.foods,
      foodUnitsByFood: foodUnitsByFood ?? this.foodUnitsByFood,
      synonyms: synonyms ?? this.synonyms,
      splitTemplates: splitTemplates ?? this.splitTemplates,
      workoutDays: workoutDays ?? this.workoutDays,
      workoutExercises: workoutExercises ?? this.workoutExercises,
      dailyLogs: dailyLogs ?? this.dailyLogs,
      nutritionLogs: nutritionLogs ?? this.nutritionLogs,
      workoutLogs: workoutLogs ?? this.workoutLogs,
      bodyMeasurements: bodyMeasurements ?? this.bodyMeasurements,
      budgetEntries: budgetEntries ?? this.budgetEntries,
      mealChecklist: mealChecklist ?? this.mealChecklist,
      dietMatrix: dietMatrix ?? this.dietMatrix,
      strengthBenchmarks: strengthBenchmarks ?? this.strengthBenchmarks,
      wearableSnapshots: wearableSnapshots ?? this.wearableSnapshots,
      wearableStatus: wearableStatus ?? this.wearableStatus,
      fitbitStatus: fitbitStatus ?? this.fitbitStatus,
      stravaStatus: stravaStatus ?? this.stravaStatus,
      lastWearableSyncAt: lastWearableSyncAt ?? this.lastWearableSyncAt,
      wearableMessage: wearableMessage ?? this.wearableMessage,
      wearableSyncing: wearableSyncing ?? this.wearableSyncing,
      pendingSyncCount: pendingSyncCount ?? this.pendingSyncCount,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      syncVersionHash: syncVersionHash ?? this.syncVersionHash,
      syncError: syncError,
    );
  }
}

class FitnessController extends StateNotifier<FitnessState> {
  final AppDatabase db;
  final SyncService syncService;
  final WearableService wearableService;
  final FitbitWebService fitbitService;
  final StravaWebService stravaService;
  static const Duration wearableCooldown = Duration(minutes: 5);

  FitnessController({
    required this.db,
    required this.syncService,
    WearableService? wearableService,
    FitbitWebService? fitbitService,
    StravaWebService? stravaService,
  })  : wearableService = wearableService ?? createPlatformWearableService(),
        fitbitService = fitbitService ?? FitbitWebService(),
        stravaService = stravaService ?? StravaWebService(),
        super(const FitnessState()) {
    loadFromDb();
  }

  static String fmtDate(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

  Future<void> loadFromDb() async {
    await db.ensureSchema();
    final cfgMap = await db.loadConfigMap();
    final foods = await db.loadFoods();
    final allUnits = await db.loadAllFoodUnits();
    final unitMap = <String, List<FoodUnitItem>>{};
    for (final u in allUnits) {
      unitMap.putIfAbsent(u.foodId, () => []).add(u);
    }
    final syns = await db.loadSynonyms();
    var templates = await db.loadSplitTemplates();
    if (templates.isEmpty) {
      templates = _fallbackSplitTemplates();
    }

    var days = await db.loadWorkoutDays();
    final exs = await db.loadWorkoutExercises();
    if (days.isEmpty) {
      days = WorkoutSplitEngine.applySplitTemplate('PPL', templates, targetTrainingDays: 5);
      await db.saveWorkoutPlan(days, exs);
    }

    final dailyLogs = await db.loadDailyLogs();
    final nutLogs = await db.loadNutritionLogs();
    final wkLogs = await db.loadWorkoutSessionLogs();
    final bodyMs = await db.loadBodyMeasurements();
    final budget = await db.loadBudgetEntries();
    final mealChk = await db.loadMealChecklist();
    final dietMat = await db.loadDietMatrix();
    final benchmarks = await db.loadStrengthBenchmarks();
    final wearables = await db.loadWearableSnapshots();
    final queue = await db.loadSyncQueue();

    state = state.copyWith(
      loading: false,
      config: GlobalConfigState.fromMap(cfgMap),
      foods: foods,
      foodUnitsByFood: unitMap,
      synonyms: syns,
      splitTemplates: templates,
      workoutDays: days,
      workoutExercises: exs,
      dailyLogs: dailyLogs,
      nutritionLogs: nutLogs,
      workoutLogs: wkLogs,
      bodyMeasurements: bodyMs,
      budgetEntries: budget,
      mealChecklist: mealChk,
      dietMatrix: dietMat,
      strengthBenchmarks: benchmarks,
      wearableSnapshots: wearables,
      wearableStatus: !wearableService.isSupportedOnPlatform
          ? WearableConnectionStatus.webFallback
          : state.wearableStatus,
      pendingSyncCount: queue.length,
    );
  }

  FoodSearchEngine buildSearchEngine() {
    return FoodSearchEngine(
      foods: state.foods,
      synonyms: state.synonyms,
      nutritionLogs: state.nutritionLogs,
    );
  }

  Future<void> logMeal({
    required DateTime date,
    required String slot,
    required FoodItem food,
    required double quantity,
    required String unitKey,
  }) async {
    final unitList = state.foodUnitsByFood[food.foodId] ?? const [];
    final unitMap = <String, double>{
      for (final u in unitList) u.unitKey.toLowerCase(): u.gramsPerUnit,
    };
    final scaled = CalcEngine.calculateFoodMacros(
      food,
      quantity,
      unitKey,
      unitMap,
      allowStandardUnits: true,
    );
    final dateStr = fmtDate(date);
    final cid = 'mob_${DateTime.now().microsecondsSinceEpoch}';

    final entry = NutritionLogEntry(
      clientEntryId: cid,
      loggedAtIso: DateTime.now().toUtc().toIso8601String(),
      logDate: dateStr,
      slot: slot,
      foodId: food.foodId,
      foodName: food.foodName,
      quantity: quantity,
      unitKey: unitKey.toLowerCase(),
      gramsResolved: scaled.gramsResolved,
      proteinG: scaled.proteinG,
      carbsG: scaled.carbsG,
      fatG: scaled.fatG,
      caloriesKcal: scaled.caloriesKcal,
    );

    await db.insertNutritionLog(entry);
    final nextLogs = [entry, ...state.nutritionLogs];
    final nextDaily = await _recomputeDailyNutritionState(dateStr, nextLogs);
    await db.enqueueSync('POST', '/api/v1/nutrition/logs', {
      'client_entry_id': cid,
      'log_date': dateStr,
      'slot': slot,
      'food_id': food.foodId,
      'quantity': quantity,
      'unit_key': unitKey.toLowerCase(),
    });
    state = state.copyWith(
      nutritionLogs: nextLogs,
      dailyLogs: nextDaily,
      pendingSyncCount: state.pendingSyncCount + 1,
    );
  }

  Future<void> updateMeal(
    NutritionLogEntry existing, {
    required String slot,
    required double quantity,
    required String unitKey,
  }) async {
    final match = state.foods.where((f) => f.foodId == existing.foodId);
    final food = match.isNotEmpty
        ? match.first
        : FoodItem(
            foodId: existing.foodId,
            foodName: existing.foodName,
            defaultUnit: '100g',
            carbsG: existing.gramsResolved > 0 ? (existing.carbsG * 100.0 / existing.gramsResolved) : existing.carbsG,
            fatG: existing.gramsResolved > 0 ? (existing.fatG * 100.0 / existing.gramsResolved) : existing.fatG,
            proteinG: existing.gramsResolved > 0 ? (existing.proteinG * 100.0 / existing.gramsResolved) : existing.proteinG,
            caloriesKcal: existing.gramsResolved > 0 ? (existing.caloriesKcal * 100.0 / existing.gramsResolved) : existing.caloriesKcal,
            baseGramWeight: 100.0,
            categoryTag: 'Custom',
          );
    final unitList = state.foodUnitsByFood[food.foodId] ?? const [];
    final unitMap = <String, double>{
      for (final u in unitList) u.unitKey.toLowerCase(): u.gramsPerUnit,
    };
    final scaled = CalcEngine.calculateFoodMacros(
      food,
      quantity,
      unitKey,
      unitMap,
      allowStandardUnits: true,
    );

    final newCid = 'mob_${DateTime.now().microsecondsSinceEpoch}';
    final updated = NutritionLogEntry(
      clientEntryId: newCid,
      loggedAtIso: existing.loggedAtIso,
      logDate: existing.logDate,
      slot: slot,
      foodId: existing.foodId,
      foodName: existing.foodName,
      quantity: quantity,
      unitKey: unitKey.toLowerCase(),
      gramsResolved: scaled.gramsResolved,
      proteinG: scaled.proteinG,
      carbsG: scaled.carbsG,
      fatG: scaled.fatG,
      caloriesKcal: scaled.caloriesKcal,
    );

    await db.deleteNutritionLog(existing.clientEntryId);
    await db.removeSyncQueueByClientEntry(existing.clientEntryId);
    await db.insertNutritionLog(updated);

    int syncDelta = 0;
    if (existing.id != null) {
      await db.enqueueSync('DELETE', '/api/v1/nutrition/logs/${existing.id}', {});
      syncDelta++;
    }
    await db.enqueueSync('POST', '/api/v1/nutrition/logs', {
      'client_entry_id': newCid,
      'log_date': updated.logDate,
      'slot': updated.slot,
      'food_id': updated.foodId,
      'quantity': updated.quantity,
      'unit_key': updated.unitKey,
    });
    syncDelta++;

    final nextLogs = [
      for (final item in state.nutritionLogs)
        item.clientEntryId == existing.clientEntryId ? updated : item,
    ];
    final nextDaily = await _recomputeDailyNutritionState(updated.logDate, nextLogs);
    state = state.copyWith(
      nutritionLogs: nextLogs,
      dailyLogs: nextDaily,
      pendingSyncCount: (state.pendingSyncCount + syncDelta).clamp(0, 999999),
    );
  }

  Future<void> scaleMealSlot(DateTime date, String slot, double multiplier) async {
    if (multiplier <= 0) return;
    final dateStr = fmtDate(date);
    final targets = state.nutritionLogs
        .where((m) => m.logDate == dateStr && m.slot == slot)
        .toList();
    for (final item in targets) {
      final nextQty = CalcEngine.roundExact(item.quantity * multiplier, 2);
      if (nextQty > 0) {
        await updateMeal(
          item,
          slot: item.slot,
          quantity: nextQty,
          unitKey: item.unitKey,
        );
      }
    }
  }

  Future<void> deleteMeal(NutritionLogEntry entry) async {
    await db.deleteNutritionLog(entry.clientEntryId);
    await db.removeSyncQueueByClientEntry(entry.clientEntryId);
    final nextLogs = state.nutritionLogs
        .where((m) => m.clientEntryId != entry.clientEntryId)
        .toList();
    final nextDaily = await _recomputeDailyNutritionState(entry.logDate, nextLogs);
    int syncInc = 0;
    if (entry.id != null) {
      await db.enqueueSync('DELETE', '/api/v1/nutrition/logs/${entry.id}', {});
      syncInc = 1;
    }
    state = state.copyWith(
      nutritionLogs: nextLogs,
      dailyLogs: nextDaily,
      pendingSyncCount: (state.pendingSyncCount + syncInc).clamp(0, 999999),
    );
  }

  Future<List<DailyLogEntry>> _recomputeDailyNutritionState(
    String dateStr,
    List<NutritionLogEntry> allLogs,
  ) async {
    final dayLogs = allLogs.where((m) => m.logDate == dateStr).toList();
    final existingList = state.dailyLogs.where((d) => d.logDate == dateStr);
    final existing = existingList.isEmpty ? null : existingList.first;
    final start = DateTime.tryParse(state.config.programStartDate) ?? DateTime(2026, 12, 12);
    final cur = DateTime.tryParse(dateStr) ?? DateTime.now();
    final dayNum = cur.difference(start).inDays + 1;

    final double? protTaken = dayLogs.isEmpty
        ? null
        : CalcEngine.roundExact(dayLogs.fold(0.0, (s, e) => s + e.proteinG), 1);
    final double? calTaken = dayLogs.isEmpty
        ? null
        : CalcEngine.roundExact(dayLogs.fold(0.0, (s, e) => s + e.caloriesKcal), 0);

    final updated = DailyLogEntry(
      dayNumber: existing?.dayNumber ?? (dayNum < 1 ? 1 : dayNum),
      logDate: dateStr,
      weightKg: existing?.weightKg,
      steps: existing?.steps,
      workoutStatus: existing?.workoutStatus,
      proteinTargetG: existing?.proteinTargetG ?? state.config.proteinTargetG,
      proteinTakenG: protTaken,
      calTarget: existing?.calTarget ?? state.config.kcalTarget,
      calTaken: calTaken,
      sleepHrs: existing?.sleepHrs,
      waterL: existing?.waterL,
      soreness: existing?.soreness,
      digestion: existing?.digestion,
      restingHr: existing?.restingHr,
      readinessScore: existing?.readinessScore,
      aiAction: existing?.aiAction,
      notes: existing?.notes,
    );

    await db.upsertDailyLog(updated);
    final existsInState = state.dailyLogs.any((d) => d.logDate == dateStr);
    if (!existsInState) {
      return [...state.dailyLogs, updated]..sort((a, b) => a.logDate.compareTo(b.logDate));
    }
    return [
      for (final d in state.dailyLogs) d.logDate == dateStr ? updated : d,
    ];
  }

  Future<void> saveWorkoutPlan(
    List<WorkoutDayConfig> days,
    List<WorkoutExerciseConfig> exercises,
  ) async {
    await db.saveWorkoutPlan(days, exercises);
    await db.enqueueSync('PUT', '/api/v1/workout-plan', {
      'days': days.map((d) => d.toJson()).toList(),
      'exercises': exercises.map((e) => e.toJson()).toList(),
    });
    state = state.copyWith(
      workoutDays: days,
      workoutExercises: exercises,
      pendingSyncCount: state.pendingSyncCount + 1,
    );
  }

  Future<void> applySplit(String templateId, {int? targetTrainingDays}) async {
    final tid = templateId.trim().toUpperCase();
    final hasTid = state.splitTemplates.any((r) => r.templateId.toUpperCase() == tid);
    final templates = hasTid ? state.splitTemplates : _fallbackSplitTemplates();
    final newDays = WorkoutSplitEngine.applySplitTemplate(
      tid,
      templates,
      targetTrainingDays: targetTrainingDays,
    );
    final newExercises = WorkoutSplitEngine.generateExercisesForSplit(tid, newDays);
    await saveWorkoutPlan(newDays, newExercises);
  }

  Future<void> scaleTrainingDays(int targetDays) async {
    final updated = WorkoutSplitEngine.scaleTrainingDays(state.workoutDays, targetDays);
    await saveWorkoutPlan(updated, state.workoutExercises);
  }

  Future<void> logWorkoutSets({
    required DateTime date,
    required String dayLabel,
    required String splitName,
    required String exerciseName,
    required int targetSets,
    required String targetReps,
    required List<WorkoutSetInput> sets,
    String? notes,
  }) async {
    final dateStr = fmtDate(date);
    final prior = state.workoutLogs
        .where((w) => w.exerciseName == exerciseName && w.logDate.compareTo(dateStr) < 0)
        .toList();
    final double? prev1Rm = prior.isEmpty
        ? null
        : prior.map((e) => e.estimated1RmKg).reduce((a, b) => a > b ? a : b);

    double peak1Rm = 0.0;
    int maxReps = 0;
    for (final s in sets) {
      final wKg = s.unit.toUpperCase() == 'LBS' ? s.weight * lbsToKg : s.weight;
      final e1rm = CalcEngine.estimate1RM(wKg, s.reps);
      if (e1rm > peak1Rm) peak1Rm = e1rm;
      if (s.reps > maxReps) maxReps = s.reps;
    }
    final tonnage = CalcEngine.sessionTonnageKg(sets);
    final coach = CalcEngine.evaluateCoachCommand(peak1Rm, prev1Rm, maxReps);

    await db.upsertWorkoutSessionLog(WorkoutSessionLog(
      dayLabel: dayLabel,
      logDate: dateStr,
      splitName: splitName,
      exerciseName: exerciseName,
      targetSets: targetSets,
      targetReps: targetReps,
      coachCommand: coach,
      totalTonnageKg: tonnage,
      estimated1RmKg: peak1Rm,
      notes: notes,
      sets: sets,
    ));

    await db.enqueueSync('POST', '/api/v1/workouts/logs', {
      'day_label': dayLabel,
      'log_date': dateStr,
      'split_name': splitName,
      'exercise_name': exerciseName,
      'target_sets': targetSets,
      'target_reps': targetReps,
      'sets': sets.map((s) => s.toJson()).toList(),
      'notes': notes,
    });
    await loadFromDb();
  }

  Future<ReadinessResult> upsertDailyCheckIn({
    required DateTime date,
    double? weightKg,
    int? steps,
    String? workoutStatus,
    double? sleepHrs,
    double? waterL,
    int? soreness,
    String? digestion,
    int? restingHr,
    String? notes,
  }) async {
    final dateStr = fmtDate(date);
    final existingList = state.dailyLogs.where((d) => d.logDate == dateStr);
    final existing = existingList.isEmpty ? null : existingList.first;
    final start = DateTime.tryParse(state.config.programStartDate) ?? DateTime(2026, 12, 12);
    final dayNum = date.difference(start).inDays + 1;
    final readiness = CalcEngine.evaluateReadiness(sleepHrs, soreness, restingHr);

    await db.upsertDailyLog(DailyLogEntry(
      dayNumber: existing?.dayNumber ?? (dayNum < 1 ? 1 : dayNum),
      logDate: dateStr,
      weightKg: weightKg ?? existing?.weightKg,
      steps: steps ?? existing?.steps,
      workoutStatus: workoutStatus ?? existing?.workoutStatus,
      proteinTargetG: existing?.proteinTargetG ?? state.config.proteinTargetG,
      proteinTakenG: existing?.proteinTakenG,
      calTarget: existing?.calTarget ?? state.config.kcalTarget,
      calTaken: existing?.calTaken,
      sleepHrs: sleepHrs ?? existing?.sleepHrs,
      waterL: waterL ?? existing?.waterL,
      soreness: soreness ?? existing?.soreness,
      digestion: digestion ?? existing?.digestion,
      restingHr: restingHr ?? existing?.restingHr,
      readinessScore: readiness.score,
      aiAction: readiness.status,
      notes: notes ?? existing?.notes,
    ));

    await db.enqueueSync('POST', '/api/v1/daily-logs', {
      'log_date': dateStr,
      if (weightKg != null) 'weight_kg': weightKg,
      if (steps != null) 'steps': steps,
      if (workoutStatus != null) 'workout_status': workoutStatus,
      if (sleepHrs != null) 'sleep_hrs': sleepHrs,
      if (waterL != null) 'water_l': waterL,
      if (soreness != null) 'soreness': soreness,
      if (digestion != null) 'digestion': digestion,
      if (restingHr != null) 'resting_hr': restingHr,
      if (notes != null) 'notes': notes,
    });
    await loadFromDb();
    return readiness;
  }

  Future<void> addBodyMeasurement({
    required DateTime date,
    double? weightKg,
    double? navelIn,
    double? chestIn,
    double? bicepIn,
    double? thighIn,
  }) async {
    final dateStr = fmtDate(date);
    final start = DateTime.tryParse(state.config.programStartDate) ?? DateTime(2026, 12, 12);
    final wk = (date.difference(start).inDays ~/ 7).clamp(0, 520);

    await db.upsertBodyMeasurement(BodyMeasurementEntry(
      weekNumber: wk,
      measuredDate: dateStr,
      weightKg: weightKg,
      navelIn: navelIn,
      chestIn: chestIn,
      rightBicepIn: bicepIn,
      rightThighIn: thighIn,
    ));

    await db.enqueueSync('POST', '/api/v1/body-measurements', {
      'measured_date': dateStr,
      'week_number': wk,
      if (weightKg != null) 'weight_kg': weightKg,
      if (navelIn != null) 'navel_in': navelIn,
      if (chestIn != null) 'chest_in': chestIn,
      if (bicepIn != null) 'right_bicep_in': bicepIn,
      if (thighIn != null) 'right_thigh_in': thighIn,
    });
    await loadFromDb();
  }

  Future<void> addBudgetEntry({
    required DateTime date,
    required String category,
    required double amountInr,
    String? note,
  }) async {
    final dateStr = fmtDate(date);
    final monthKey = DateFormat('yyyy-MM').format(date);
    final start = DateTime.tryParse(state.config.programStartDate) ?? DateTime(2026, 12, 12);
    final wk = ((date.difference(start).inDays ~/ 7) + 1).clamp(1, 520);
    final cid = 'bdg_${DateTime.now().microsecondsSinceEpoch}';

    await db.insertBudgetEntry(BudgetEntryItem(
      clientEntryId: cid,
      weekNumber: wk,
      entryDate: dateStr,
      monthKey: monthKey,
      category: category,
      amountInr: CalcEngine.roundExact(amountInr, 2),
      note: note,
    ));

    await db.enqueueSync('POST', '/api/v1/budget/entries', {
      'client_entry_id': cid,
      'entry_date': dateStr,
      'category': category,
      'amount_inr': CalcEngine.roundExact(amountInr, 2),
      if (note != null && note.isNotEmpty) 'note': note,
    });
    await loadFromDb();
  }

  Future<void> deleteBudgetEntry(BudgetEntryItem item) async {
    await db.deleteBudgetEntry(item.clientEntryId);
    if (item.id != null) {
      await db.enqueueSync('DELETE', '/api/v1/budget/entries/${item.id}', {});
    }
    await loadFromDb();
  }

  Future<void> updateConfig(GlobalConfigState next) async {
    final map = next.toSettingsMap();
    await db.saveConfigMap(map);
    await db.enqueueSync('PUT', '/api/v1/config', {'settings': map});
    state = state.copyWith(
      config: next,
      pendingSyncCount: state.pendingSyncCount + 1,
    );
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    final val = mode == ThemeMode.dark ? 'dark' : 'light';
    await db.saveConfigMap({'theme_mode': val});
    state = state.copyWith(config: state.config.copyWith(themeMode: val));
  }

  Future<void> addCustomFood(FoodItem food) async {
    await db.insertCustomFood(food);
    await db.enqueueSync('POST', '/api/v1/foods', food.toJson());
    final nextFoods = [...state.foods, food]..sort((a, b) => a.foodName.compareTo(b.foodName));
    state = state.copyWith(
      foods: nextFoods,
      pendingSyncCount: state.pendingSyncCount + 1,
    );
  }

  Future<void> toggleMealChecklist(int dayNumber, {bool? preWorkout, bool? breakfast, bool? lunch, bool? snack, bool? dinner}) async {
    final existingList = state.mealChecklist.where((m) => m.dayNumber == dayNumber);
    final cur = existingList.isEmpty ? MealChecklistRow(dayNumber: dayNumber) : existingList.first;
    final updated = cur.copyWith(
      preWorkout: preWorkout,
      breakfast: breakfast,
      lunch: lunch,
      snack: snack,
      dinner: dinner,
    );
    await db.upsertMealChecklistRow(updated);
    await db.enqueueSync('PUT', '/api/v1/nutrition/checklist/$dayNumber', {
      if (preWorkout != null) 'pre_workout': preWorkout,
      if (breakfast != null) 'breakfast': breakfast,
      if (lunch != null) 'lunch': lunch,
      if (snack != null) 'snack': snack,
      if (dinner != null) 'dinner': dinner,
    });
    final exists = state.mealChecklist.any((m) => m.dayNumber == dayNumber);
    final nextList = exists
        ? [for (final m in state.mealChecklist) m.dayNumber == dayNumber ? updated : m]
        : ([...state.mealChecklist, updated]..sort((a, b) => a.dayNumber.compareTo(b.dayNumber)));
    state = state.copyWith(
      mealChecklist: nextList,
      pendingSyncCount: state.pendingSyncCount + 1,
    );
  }

  Future<void> autoFillMealChecklist(int dayNumber, DateTime date) async {
    final dateStr = fmtDate(date);
    final slots = state.nutritionLogs.where((n) => n.logDate == dateStr).map((n) => n.slot.toLowerCase()).toSet();
    await toggleMealChecklist(
      dayNumber,
      preWorkout: slots.any((s) => s.startsWith('pre')),
      breakfast: slots.contains('breakfast'),
      lunch: slots.contains('lunch'),
      snack: slots.any((s) => s.startsWith('snack')),
      dinner: slots.contains('dinner'),
    );
  }

  Future<void> addDietMatrixItem(DietMatrixEntry item) async {
    await db.insertDietMatrixItem(item);
    await db.enqueueSync('POST', '/api/v1/nutrition/diet-matrix', {
      'meal_slot': item.mealSlot,
      'food_name': item.foodName,
      'quantity_label': item.quantityLabel,
      'prep_type': item.prepType,
      'protein_g': item.proteinG,
      'calories_kcal': item.caloriesKcal,
      'swap_idea': item.swapIdea,
    });
    await loadFromDb();
  }

  Future<void> updateDietMatrixItem(DietMatrixEntry item) async {
    await db.updateDietMatrixItem(item);
    if (item.id != null) {
      await db.enqueueSync('PUT', '/api/v1/nutrition/diet-matrix/${item.id}', {
        'meal_slot': item.mealSlot,
        'food_name': item.foodName,
        'quantity_label': item.quantityLabel,
        'prep_type': item.prepType,
        'protein_g': item.proteinG,
        'calories_kcal': item.caloriesKcal,
        'swap_idea': item.swapIdea,
      });
    }
    await loadFromDb();
  }

  Future<void> deleteDietMatrixItem(int id) async {
    await db.deleteDietMatrixItem(id);
    await db.enqueueSync('DELETE', '/api/v1/nutrition/diet-matrix/$id', {});
    await loadFromDb();
  }

  Future<void> skipWorkoutDay(DateTime date) async {
    await upsertDailyCheckIn(date: date, workoutStatus: 'Rest', notes: 'Skipped & moved to tomorrow');
    await db.enqueueSync('POST', '/api/v1/workouts/skip-day?log_date=${fmtDate(date)}', {});
  }

  Future<void> syncNow() async {
    try {
      final report = await syncService.syncNow(currentVersionHash: state.syncVersionHash);
      await loadFromDb();
      state = state.copyWith(
        lastSyncedAt: report.syncedAt,
        syncVersionHash: report.versionHash ?? state.syncVersionHash,
        syncError: null,
      );
    } catch (e) {
      state = state.copyWith(syncError: e.toString());
    }
  }

  Future<void> checkWearableAvailability() async {
    final query = fitbitService.bridge.readCurrentQueryParams();
    var oauthJustConnected = false;
    final stateParam = query['state'] ?? '';
    if (stateParam.startsWith('fitbit_')) {
      oauthJustConnected = await fitbitService.handleCallbackIfPresent(query);
    } else if (stateParam.startsWith('strava_')) {
      oauthJustConnected = await stravaService.handleCallbackIfPresent(query);
    }

    final status = await wearableService.checkAvailability();
    final fSt = fitbitService.getStatus();
    final sSt = stravaService.getStatus();
    final effectiveStatus = (!wearableService.isSupportedOnPlatform && (fSt.isConnected || sSt.isConnected))
        ? WearableConnectionStatus.connected
        : status;

    state = state.copyWith(
      wearableStatus: effectiveStatus,
      fitbitStatus: fSt,
      stravaStatus: sSt,
      wearableMessage: oauthJustConnected
          ? 'OAuth connected! Syncing wearable data...'
          : (fSt.lastError ?? sSt.lastError ?? state.wearableMessage),
    );
    if (oauthJustConnected) {
      await syncWearables(force: true);
    }
  }

  Future<WearableSyncResult> syncWearables({
    DateTime? anchorDate,
    bool force = false,
  }) async {
    if (state.wearableSyncing) {
      return WearableSyncResult(status: state.wearableStatus);
    }
    if (!force &&
        state.lastWearableSyncAt != null &&
        DateTime.now().difference(state.lastWearableSyncAt!) < wearableCooldown) {
      return WearableSyncResult(
        status: state.wearableStatus,
        message: 'Cooldown active (synced recently)',
      );
    }

    state = state.copyWith(wearableSyncing: true);
    try {
      final end = anchorDate ?? DateTime.now();
      final start = end.subtract(const Duration(days: 6));
      final res = await wearableService.fetchRangeSnapshots(startDate: start, endDate: end);

      if (res.snapshots.isNotEmpty) {
        await db.upsertWearableSnapshots(res.snapshots);
        await _applySnapshotsToLogs(res.snapshots);
      }

      final merged = await db.loadWearableSnapshots();
      final fSt = fitbitService.getStatus();
      final sSt = stravaService.getStatus();
      final effectiveStatus = (!wearableService.isSupportedOnPlatform && (fSt.isConnected || sSt.isConnected))
          ? WearableConnectionStatus.connected
          : res.status;

      state = state.copyWith(
        wearableSyncing: false,
        wearableStatus: effectiveStatus,
        fitbitStatus: fSt,
        stravaStatus: sSt,
        wearableSnapshots: merged,
        lastWearableSyncAt: effectiveStatus == WearableConnectionStatus.connected ? DateTime.now() : state.lastWearableSyncAt,
        wearableMessage: res.message,
      );
      return res;
    } catch (e) {
      state = state.copyWith(
        wearableSyncing: false,
        fitbitStatus: fitbitService.getStatus(),
        stravaStatus: stravaService.getStatus(),
        wearableMessage: 'Wearable sync failed: $e',
      );
      return WearableSyncResult(status: state.wearableStatus, message: e.toString());
    }
  }

  void startFitbitAuth(String clientId) {
    fitbitService.startAuth(clientIdOverride: clientId);
  }

  Future<WearableSyncResult> syncFitbitOnly(DateTime anchorDate) async {
    state = state.copyWith(wearableSyncing: true);
    final end = anchorDate;
    final start = end.subtract(const Duration(days: 6));
    final res = await fitbitService.fetchRangeSnapshots(startDate: start, endDate: end);
    if (res.snapshots.isNotEmpty) {
      await db.upsertWearableSnapshots(res.snapshots);
      await _applySnapshotsToLogs(res.snapshots);
    }
    final merged = await db.loadWearableSnapshots();
    final fSt = fitbitService.getStatus();
    final sSt = stravaService.getStatus();
    state = state.copyWith(
      wearableSyncing: false,
      wearableSnapshots: merged,
      fitbitStatus: fSt,
      stravaStatus: sSt,
      wearableStatus: (fSt.isConnected || sSt.isConnected || wearableService.isSupportedOnPlatform)
          ? (fSt.isConnected || sSt.isConnected ? WearableConnectionStatus.connected : state.wearableStatus)
          : WearableConnectionStatus.webFallback,
      lastWearableSyncAt: res.status == WearableConnectionStatus.connected ? DateTime.now() : state.lastWearableSyncAt,
      wearableMessage: res.message,
    );
    return res;
  }

  void disconnectFitbit() {
    fitbitService.disconnect();
    final fSt = fitbitService.getStatus();
    final sSt = stravaService.getStatus();
    state = state.copyWith(
      fitbitStatus: fSt,
      wearableStatus: (!wearableService.isSupportedOnPlatform && !sSt.isConnected)
          ? WearableConnectionStatus.webFallback
          : state.wearableStatus,
      wearableMessage: 'Fitbit disconnected',
    );
  }

  void startStravaAuth({
    required String clientId,
    String? proxyUrl,
    String? localDevSecret,
  }) {
    stravaService.startAuth(
      clientIdOverride: clientId,
      proxyUrlOverride: proxyUrl,
      localDevSecretOverride: localDevSecret,
    );
  }

  Future<WearableSyncResult> syncStravaOnly(DateTime anchorDate) async {
    state = state.copyWith(wearableSyncing: true);
    final end = anchorDate;
    final start = end.subtract(const Duration(days: 6));
    final res = await stravaService.fetchRangeSnapshots(startDate: start, endDate: end);
    if (res.snapshots.isNotEmpty) {
      await db.upsertWearableSnapshots(res.snapshots);
      await _applySnapshotsToLogs(res.snapshots);
    }
    final merged = await db.loadWearableSnapshots();
    final fSt = fitbitService.getStatus();
    final sSt = stravaService.getStatus();
    state = state.copyWith(
      wearableSyncing: false,
      wearableSnapshots: merged,
      fitbitStatus: fSt,
      stravaStatus: sSt,
      wearableStatus: (fSt.isConnected || sSt.isConnected || wearableService.isSupportedOnPlatform)
          ? (fSt.isConnected || sSt.isConnected ? WearableConnectionStatus.connected : state.wearableStatus)
          : WearableConnectionStatus.webFallback,
      lastWearableSyncAt: res.status == WearableConnectionStatus.connected ? DateTime.now() : state.lastWearableSyncAt,
      wearableMessage: res.message,
    );
    return res;
  }

  void disconnectStrava() {
    stravaService.disconnect();
    final fSt = fitbitService.getStatus();
    final sSt = stravaService.getStatus();
    state = state.copyWith(
      stravaStatus: sSt,
      wearableStatus: (!wearableService.isSupportedOnPlatform && !fSt.isConnected)
          ? WearableConnectionStatus.webFallback
          : state.wearableStatus,
      wearableMessage: 'Strava disconnected',
    );
  }

  Future<void> requestWearablePermissionsAndSync(DateTime anchorDate) async {
    final status = await wearableService.requestPermissions();
    state = state.copyWith(wearableStatus: status);
    if (status == WearableConnectionStatus.connected) {
      await syncWearables(anchorDate: anchorDate, force: true);
    }
  }

  Future<bool> installHealthConnect() => wearableService.openHealthConnectInstall();

  Future<void> saveManualWearableActivity(WearableDailySnapshot snapshot) async {
    await db.upsertWearableSnapshot(snapshot);
    await _applySnapshotsToLogs([snapshot]);
    final merged = await db.loadWearableSnapshots();
    state = state.copyWith(
      wearableSnapshots: merged,
      lastWearableSyncAt: DateTime.now(),
      wearableMessage: 'Saved activity for ${snapshot.logDate}',
    );
  }

  Future<int> importWearableText(String rawText, DateTime defaultDate) async {
    final parsed = WearableImportParser.parseSnapshots(
      rawText,
      defaultDate: fmtDate(defaultDate),
    );
    if (parsed.isEmpty) return 0;
    await db.upsertWearableSnapshots(parsed);
    await _applySnapshotsToLogs(parsed);
    final merged = await db.loadWearableSnapshots();
    state = state.copyWith(
      wearableSnapshots: merged,
      lastWearableSyncAt: DateTime.now(),
      wearableMessage: 'Imported ${parsed.length} day(s) of wearable metrics',
    );
    return parsed.length;
  }

  Future<void> _applySnapshotsToLogs(List<WearableDailySnapshot> snapshots) async {
    final dailyByDate = {for (final d in state.dailyLogs) d.logDate: d};
    final start = DateTime.tryParse(state.config.programStartDate) ?? DateTime(2026, 12, 12);
    var changedDaily = false;
    var changedBody = false;

    for (final s in snapshots) {
      final hasData = (s.steps != null && s.steps! > 0) ||
          s.sleepHrs != null ||
          s.restingHeartRateBpm != null ||
          (state.config.syncWatchWeightToBodyStats && s.weightKg != null);
      if (!hasData) continue;

      final existing = dailyByDate[s.logDate];
      final dt = DateTime.tryParse(s.logDate) ?? DateTime.now();
      final dayNum = dt.difference(start).inDays + 1;
      final weightToSave = state.config.syncWatchWeightToBodyStats ? (s.weightKg ?? existing?.weightKg) : existing?.weightKg;

      final updated = DailyLogEntry(
        dayNumber: existing?.dayNumber ?? (dayNum < 1 ? 1 : dayNum),
        logDate: s.logDate,
        weightKg: weightToSave,
        steps: s.steps ?? existing?.steps,
        workoutStatus: existing?.workoutStatus,
        proteinTargetG: existing?.proteinTargetG ?? state.config.proteinTargetG,
        proteinTakenG: existing?.proteinTakenG,
        calTarget: existing?.calTarget ?? state.config.kcalTarget,
        calTaken: existing?.calTaken,
        sleepHrs: s.sleepHrs ?? existing?.sleepHrs,
        waterL: existing?.waterL,
        soreness: existing?.soreness,
        digestion: existing?.digestion,
        restingHr: s.restingHeartRateBpm ?? existing?.restingHr,
        readinessScore: existing?.readinessScore,
        aiAction: existing?.aiAction,
        notes: existing?.notes,
      );
      await db.upsertDailyLog(updated);
      dailyByDate[s.logDate] = updated;
      changedDaily = true;

      if (state.config.syncWatchWeightToBodyStats && s.weightKg != null) {
        final wk = (dt.difference(start).inDays ~/ 7).clamp(0, 520);
        final bmMatch = state.bodyMeasurements.where((b) => b.measuredDate == s.logDate);
        final existingBm = bmMatch.isEmpty ? null : bmMatch.first;
        await db.upsertBodyMeasurement(BodyMeasurementEntry(
          weekNumber: existingBm?.weekNumber ?? wk,
          measuredDate: s.logDate,
          weightKg: s.weightKg,
          navelIn: existingBm?.navelIn,
          chestIn: existingBm?.chestIn,
          rightBicepIn: existingBm?.rightBicepIn,
          rightThighIn: existingBm?.rightThighIn,
        ));
        changedBody = true;
      }
    }

    if (changedDaily || changedBody) {
      final nextDaily = dailyByDate.values.toList()..sort((a, b) => a.logDate.compareTo(b.logDate));
      final nextBody = changedBody ? await db.loadBodyMeasurements() : state.bodyMeasurements;
      state = state.copyWith(dailyLogs: nextDaily, bodyMeasurements: nextBody);
    }
  }

  String exportBackupJson() {
    return const JsonEncoder.withIndent('  ').convert({
      'exported_at': DateTime.now().toUtc().toIso8601String(),
      'config': state.config.toSettingsMap(),
      'workout_days': state.workoutDays.map((d) => d.toJson()).toList(),
      'workout_exercises': state.workoutExercises.map((e) => e.toJson()).toList(),
      'nutrition_logs_count': state.nutritionLogs.length,
      'daily_logs_count': state.dailyLogs.length,
      'workout_logs_count': state.workoutLogs.length,
      'budget_entries_count': state.budgetEntries.length,
    });
  }

  static List<SplitTemplateRow> _fallbackSplitTemplates() {
    final out = <SplitTemplateRow>[];
    const specs = {
      'PPL': ('Push / Pull / Legs', 6, ['Push A', 'Pull A', 'Legs A', 'Push B', 'Pull B', 'Legs B', 'Rest']),
      'BRO_SPLIT': ('Bro Split (5-Day)', 5, ['Chest', 'Back', 'Shoulders', 'Arms', 'Legs', 'Active Recovery', 'Rest']),
      'UPPER_LOWER': ('Upper / Lower Split', 4, ['Upper A', 'Lower A', 'Rest', 'Upper B', 'Lower B', 'Active Recovery', 'Rest']),
      'FULL_BODY': ('Full Body Workout', 3, ['Full Body A', 'Rest', 'Full Body B', 'Rest', 'Full Body C', 'Active Recovery', 'Rest']),
      'ARNOLD': ('Arnold Split', 6, ['Chest & Back A', 'Shoulders & Arms A', 'Legs A', 'Chest & Back B', 'Shoulders & Arms B', 'Legs B', 'Rest']),
      'PHUL': ('PHUL', 4, ['Upper Power', 'Lower Power', 'Rest', 'Upper Hypertrophy', 'Lower Hypertrophy', 'Active Recovery', 'Rest']),
      'PHAT': ('PHAT', 5, ['Upper Power', 'Lower Power', 'Rest', 'Back & Shoulders Hypertrophy', 'Lower Hypertrophy', 'Chest & Arms Hypertrophy', 'Rest']),
      'CUSTOM': ('Custom Workout Split', 4, ['Day 1', 'Day 2', 'Rest', 'Day 3', 'Day 4', 'Active Recovery', 'Rest']),
    };
    for (final entry in specs.entries) {
      final (name, defDays, labels) = entry.value;
      for (int i = 0; i < 7; i++) {
        final lbl = labels[i];
        final dtype = lbl == 'Rest'
            ? 'REST'
            : (lbl == 'Active Recovery' ? 'ACTIVE_RECOVERY' : 'TRAINING');
        out.add(SplitTemplateRow(
          templateId: entry.key,
          splitName: name,
          defaultDays: defDays,
          dayOrder: i + 1,
          dayLabel: lbl,
          dayType: dtype,
          muscleGroupsCsv: dtype == 'TRAINING' ? 'Chest, Back, Quads' : 'Mobility / Cardio',
        ));
      }
    }
    return out;
  }
}

final fitnessControllerProvider = StateNotifierProvider<FitnessController, FitnessState>((ref) {
  return FitnessController(
    db: ref.watch(appDatabaseProvider),
    syncService: ref.watch(syncServiceProvider),
    wearableService: ref.watch(wearableServiceProvider),
  );
});

final foodSearchEngineProvider = Provider<FoodSearchEngine>((ref) {
  final foods = ref.watch(fitnessControllerProvider.select((s) => s.foods));
  final synonyms = ref.watch(fitnessControllerProvider.select((s) => s.synonyms));
  final logs = ref.watch(fitnessControllerProvider.select((s) => s.nutritionLogs));
  return FoodSearchEngine(
    foods: foods,
    synonyms: synonyms,
    nutritionLogs: logs,
  );
});
