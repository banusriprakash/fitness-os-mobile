class FoodItem {
  final String foodId;
  final String foodName;
  final String defaultUnit;
  final double carbsG;
  final double fatG;
  final double proteinG;
  final double caloriesKcal;
  final double baseGramWeight;
  final String categoryTag;
  final String prepTag;
  final String verificationStatus;
  final String? state;
  final String? prepMethod;
  final double? fiber100g;
  final String? dataSource;
  final bool isZeroCalMineral;

  const FoodItem({
    required this.foodId,
    required this.foodName,
    this.defaultUnit = '100g',
    required this.carbsG,
    required this.fatG,
    required this.proteinG,
    required this.caloriesKcal,
    this.baseGramWeight = 100.0,
    required this.categoryTag,
    this.prepTag = 'RAW / READY',
    this.verificationStatus = 'VERIFIED',
    this.state,
    this.prepMethod,
    this.fiber100g,
    this.dataSource,
    this.isZeroCalMineral = false,
  });

  factory FoodItem.fromJson(Map<String, dynamic> json) => FoodItem(
        foodId: json['food_id'] as String,
        foodName: json['food_name'] as String,
        defaultUnit: (json['default_unit'] as String?) ?? '100g',
        carbsG: (json['carbs_g'] as num).toDouble(),
        fatG: (json['fat_g'] as num).toDouble(),
        proteinG: (json['protein_g'] as num).toDouble(),
        caloriesKcal: (json['calories_kcal'] as num).toDouble(),
        baseGramWeight: ((json['base_gram_weight'] as num?) ?? 100).toDouble(),
        categoryTag: (json['category_tag'] as String?) ?? 'General',
        prepTag: (json['prep_tag'] as String?) ?? 'RAW / READY',
        verificationStatus: (json['verification_status'] as String?) ?? 'VERIFIED',
        state: json['state'] as String?,
        prepMethod: json['prep_method'] as String?,
        fiber100g: (json['fiber_100g'] as num?)?.toDouble(),
        dataSource: json['data_source'] as String?,
        isZeroCalMineral: (json['is_zero_cal_mineral'] as bool?) ?? false,
      );

  Map<String, dynamic> toJson() => {
        'food_id': foodId,
        'food_name': foodName,
        'default_unit': defaultUnit,
        'carbs_g': carbsG,
        'fat_g': fatG,
        'protein_g': proteinG,
        'calories_kcal': caloriesKcal,
        'base_gram_weight': baseGramWeight,
        'category_tag': categoryTag,
        'prep_tag': prepTag,
        'verification_status': verificationStatus,
        'state': state,
        'prep_method': prepMethod,
        'fiber_100g': fiber100g,
        'data_source': dataSource,
        'is_zero_cal_mineral': isZeroCalMineral,
      };
}

class FoodUnitItem {
  final String foodId;
  final String canonicalName;
  final String unitKey;
  final String unitLabel;
  final double gramsPerUnit;
  final String prepMethod;

  const FoodUnitItem({
    required this.foodId,
    required this.canonicalName,
    required this.unitKey,
    required this.unitLabel,
    required this.gramsPerUnit,
    this.prepMethod = 'Standard',
  });

  factory FoodUnitItem.fromJson(Map<String, dynamic> json) => FoodUnitItem(
        foodId: json['food_id'] as String,
        canonicalName: json['canonical_name'] as String,
        unitKey: json['unit_key'] as String,
        unitLabel: json['unit_label'] as String,
        gramsPerUnit: (json['grams_per_unit'] as num).toDouble(),
        prepMethod: (json['prep_method'] as String?) ?? 'Standard',
      );
}

class FoodSynonymItem {
  final String synonymTerm;
  final String targetCanonical;
  final String scope;
  final String region;

  const FoodSynonymItem({
    required this.synonymTerm,
    required this.targetCanonical,
    this.scope = 'DISH_ID',
    this.region = 'Pan-India',
  });

  factory FoodSynonymItem.fromJson(Map<String, dynamic> json) => FoodSynonymItem(
        synonymTerm: json['synonym_term'] as String,
        targetCanonical: json['target_canonical'] as String,
        scope: (json['scope'] as String?) ?? 'DISH_ID',
        region: (json['region'] as String?) ?? 'Pan-India',
      );
}

class SplitTemplateRow {
  final String templateId;
  final String splitName;
  final int defaultDays;
  final int dayOrder;
  final String dayLabel;
  final String dayType;
  final String muscleGroupsCsv;

  const SplitTemplateRow({
    required this.templateId,
    required this.splitName,
    required this.defaultDays,
    required this.dayOrder,
    required this.dayLabel,
    required this.dayType,
    required this.muscleGroupsCsv,
  });

  factory SplitTemplateRow.fromJson(Map<String, dynamic> json) => SplitTemplateRow(
        templateId: json['template_id'] as String,
        splitName: json['split_name'] as String,
        defaultDays: (json['default_days'] as num).toInt(),
        dayOrder: (json['day_order'] as num).toInt(),
        dayLabel: json['day_label'] as String,
        dayType: json['day_type'] as String,
        muscleGroupsCsv: (json['muscle_groups_csv'] as String?) ?? '',
      );
}

class WorkoutDayConfig {
  final String dayId;
  final String planStatus;
  final String templateId;
  final int dayOrder;
  final String dayLabel;
  final String dayType;
  final String muscleGroupsCsv;

  const WorkoutDayConfig({
    required this.dayId,
    this.planStatus = 'PLAN_INIT',
    required this.templateId,
    required this.dayOrder,
    required this.dayLabel,
    required this.dayType,
    required this.muscleGroupsCsv,
  });

  WorkoutDayConfig copyWith({
    String? templateId,
    int? dayOrder,
    String? dayLabel,
    String? dayType,
    String? muscleGroupsCsv,
  }) =>
      WorkoutDayConfig(
        dayId: dayId,
        planStatus: planStatus,
        templateId: templateId ?? this.templateId,
        dayOrder: dayOrder ?? this.dayOrder,
        dayLabel: dayLabel ?? this.dayLabel,
        dayType: dayType ?? this.dayType,
        muscleGroupsCsv: muscleGroupsCsv ?? this.muscleGroupsCsv,
      );

  Map<String, dynamic> toJson() => {
        'day_id': dayId,
        'day_order': dayOrder,
        'day_label': dayLabel,
        'day_type': dayType,
        'template_id': templateId,
        'muscle_groups_csv': muscleGroupsCsv,
      };
}

class WorkoutExerciseConfig {
  final String exerciseId;
  final String dayId;
  final int exerciseOrder;
  final String exerciseName;
  final String primaryMuscle;
  final String? secondaryMuscle;
  final int targetSets;
  final String targetReps;
  final double targetLoadLbs;
  final String intensityType;
  final double intensityTarget;
  final String loadUnit;

  const WorkoutExerciseConfig({
    required this.exerciseId,
    required this.dayId,
    required this.exerciseOrder,
    required this.exerciseName,
    required this.primaryMuscle,
    this.secondaryMuscle,
    required this.targetSets,
    required this.targetReps,
    this.targetLoadLbs = 0.0,
    this.intensityType = 'RPE',
    this.intensityTarget = 8.0,
    this.loadUnit = 'LBS',
  });

  WorkoutExerciseConfig copyWith({
    String? dayId,
    int? exerciseOrder,
    String? exerciseName,
    String? primaryMuscle,
    String? secondaryMuscle,
    int? targetSets,
    String? targetReps,
    double? targetLoadLbs,
    String? intensityType,
    double? intensityTarget,
    String? loadUnit,
  }) =>
      WorkoutExerciseConfig(
        exerciseId: exerciseId,
        dayId: dayId ?? this.dayId,
        exerciseOrder: exerciseOrder ?? this.exerciseOrder,
        exerciseName: exerciseName ?? this.exerciseName,
        primaryMuscle: primaryMuscle ?? this.primaryMuscle,
        secondaryMuscle: secondaryMuscle ?? this.secondaryMuscle,
        targetSets: targetSets ?? this.targetSets,
        targetReps: targetReps ?? this.targetReps,
        targetLoadLbs: targetLoadLbs ?? this.targetLoadLbs,
        intensityType: intensityType ?? this.intensityType,
        intensityTarget: intensityTarget ?? this.intensityTarget,
        loadUnit: loadUnit ?? this.loadUnit,
      );

  Map<String, dynamic> toJson() => {
        'exercise_id': exerciseId,
        'day_id': dayId,
        'exercise_order': exerciseOrder,
        'exercise_name': exerciseName,
        'primary_muscle': primaryMuscle,
        'secondary_muscle': secondaryMuscle,
        'target_sets': targetSets,
        'target_reps': targetReps,
        'target_load_lbs': targetLoadLbs,
        'intensity_type': intensityType,
        'intensity_target': intensityTarget,
        'load_unit': loadUnit,
      };
}

class NutritionLogEntry {
  final int? id;
  final String clientEntryId;
  final String loggedAtIso;
  final String logDate;
  final String slot;
  final String foodId;
  final String foodName;
  final double quantity;
  final String unitKey;
  final double gramsResolved;
  final double proteinG;
  final double carbsG;
  final double fatG;
  final double caloriesKcal;

  const NutritionLogEntry({
    this.id,
    required this.clientEntryId,
    required this.loggedAtIso,
    required this.logDate,
    required this.slot,
    required this.foodId,
    required this.foodName,
    required this.quantity,
    required this.unitKey,
    required this.gramsResolved,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    required this.caloriesKcal,
  });
}

class DailyLogEntry {
  final int dayNumber;
  final String logDate;
  final double? weightKg;
  final int? steps;
  final String? workoutStatus;
  final double? proteinTargetG;
  final double? proteinTakenG;
  final double? calTarget;
  final double? calTaken;
  final double? sleepHrs;
  final double? waterL;
  final int? soreness;
  final String? digestion;
  final int? restingHr;
  final double? readinessScore;
  final String? aiAction;
  final String? notes;

  const DailyLogEntry({
    required this.dayNumber,
    required this.logDate,
    this.weightKg,
    this.steps,
    this.workoutStatus,
    this.proteinTargetG,
    this.proteinTakenG,
    this.calTarget,
    this.calTaken,
    this.sleepHrs,
    this.waterL,
    this.soreness,
    this.digestion,
    this.restingHr,
    this.readinessScore,
    this.aiAction,
    this.notes,
  });
}

class WorkoutSetInput {
  final int setNumber;
  final double weight;
  final int reps;
  final String unit;

  const WorkoutSetInput({
    required this.setNumber,
    required this.weight,
    required this.reps,
    this.unit = 'LBS',
  });

  Map<String, dynamic> toJson() => {
        'set_number': setNumber,
        'weight': weight,
        'reps': reps,
        'unit': unit,
      };
}

class WorkoutSessionLog {
  final int? id;
  final String dayLabel;
  final String logDate;
  final String splitName;
  final String exerciseName;
  final int targetSets;
  final String targetReps;
  final String coachCommand;
  final double totalTonnageKg;
  final double estimated1RmKg;
  final String? notes;
  final List<WorkoutSetInput> sets;

  const WorkoutSessionLog({
    this.id,
    required this.dayLabel,
    required this.logDate,
    required this.splitName,
    required this.exerciseName,
    required this.targetSets,
    required this.targetReps,
    required this.coachCommand,
    required this.totalTonnageKg,
    required this.estimated1RmKg,
    this.notes,
    required this.sets,
  });
}

class BodyMeasurementEntry {
  final int? id;
  final int weekNumber;
  final String measuredDate;
  final double? weightKg;
  final double? navelIn;
  final double? chestIn;
  final double? rightBicepIn;
  final double? rightThighIn;

  const BodyMeasurementEntry({
    this.id,
    required this.weekNumber,
    required this.measuredDate,
    this.weightKg,
    this.navelIn,
    this.chestIn,
    this.rightBicepIn,
    this.rightThighIn,
  });
}

class BudgetEntryItem {
  final int? id;
  final String clientEntryId;
  final int weekNumber;
  final String entryDate;
  final String monthKey;
  final String category;
  final double amountInr;
  final String? note;

  const BudgetEntryItem({
    this.id,
    required this.clientEntryId,
    required this.weekNumber,
    required this.entryDate,
    required this.monthKey,
    required this.category,
    required this.amountInr,
    this.note,
  });
}

class MealChecklistRow {
  final int dayNumber;
  final bool preWorkout;
  final bool breakfast;
  final bool lunch;
  final bool snack;
  final bool dinner;

  const MealChecklistRow({
    required this.dayNumber,
    this.preWorkout = false,
    this.breakfast = false,
    this.lunch = false,
    this.snack = false,
    this.dinner = false,
  });

  MealChecklistRow copyWith({
    bool? preWorkout,
    bool? breakfast,
    bool? lunch,
    bool? snack,
    bool? dinner,
  }) =>
      MealChecklistRow(
        dayNumber: dayNumber,
        preWorkout: preWorkout ?? this.preWorkout,
        breakfast: breakfast ?? this.breakfast,
        lunch: lunch ?? this.lunch,
        snack: snack ?? this.snack,
        dinner: dinner ?? this.dinner,
      );
}

class DietMatrixEntry {
  final int? id;
  final int itemOrder;
  final String mealSlot;
  final String foodName;
  final String quantityLabel;
  final String prepType;
  final double proteinG;
  final double caloriesKcal;
  final String? swapIdea;

  const DietMatrixEntry({
    this.id,
    required this.itemOrder,
    required this.mealSlot,
    required this.foodName,
    required this.quantityLabel,
    this.prepType = 'Raw',
    required this.proteinG,
    required this.caloriesKcal,
    this.swapIdea,
  });
}

class StrengthBenchmarkRow {
  final String milestoneLabel;
  final String milestoneDate;
  final double gobletSquatMaxKg;
  final double flatBenchMaxKg;
  final double oneArmRowMaxKg;

  const StrengthBenchmarkRow({
    required this.milestoneLabel,
    required this.milestoneDate,
    this.gobletSquatMaxKg = 0.0,
    this.flatBenchMaxKg = 0.0,
    this.oneArmRowMaxKg = 0.0,
  });
}

class GlobalConfigState {
  final String programStartDate;
  final double startWeightKg;
  final double targetWeightKg;
  final double kcalTarget;
  final double proteinTargetG;
  final double carbsTargetG;
  final double fatTargetG;
  final double soyaChunksMaxG;
  final double monthlyGroceryCapInr;
  final String weightUnit;
  final String liftingUnit;
  final String gender;
  final double heightCm;
  final int ageYears;
  final double activityMultiplier;
  final bool addWatchCaloriesToBudget;
  final int dailyStepsTarget;
  final bool syncWatchWeightToBodyStats;
  final String themeMode;

  const GlobalConfigState({
    this.programStartDate = '2026-12-12',
    this.startWeightKg = 80.0,
    this.targetWeightKg = 70.0,
    this.kcalTarget = 2100.0,
    this.proteinTargetG = 130.0,
    this.carbsTargetG = 265.0,
    this.fatTargetG = 58.0,
    this.soyaChunksMaxG = 50.0,
    this.monthlyGroceryCapInr = 6000.0,
    this.weightUnit = 'kg',
    this.liftingUnit = 'LBS',
    this.gender = 'male',
    this.heightCm = 169.0,
    this.ageYears = 23,
    this.activityMultiplier = 1.55,
    this.addWatchCaloriesToBudget = false,
    this.dailyStepsTarget = 10000,
    this.syncWatchWeightToBodyStats = false,
    this.themeMode = 'light',
  });

  factory GlobalConfigState.fromMap(Map<String, String> m) => GlobalConfigState(
        programStartDate: m['program_start_date'] ?? '2026-12-12',
        startWeightKg: double.tryParse(m['start_weight_kg'] ?? '') ?? 80.0,
        targetWeightKg: double.tryParse(m['target_weight_kg'] ?? '') ?? 70.0,
        kcalTarget: double.tryParse(m['kcal_target'] ?? '') ?? 2100.0,
        proteinTargetG: double.tryParse(m['protein_target_g'] ?? '') ?? 130.0,
        carbsTargetG: double.tryParse(m['carbs_target_g'] ?? '') ?? 265.0,
        fatTargetG: double.tryParse(m['fat_target_g'] ?? '') ?? 58.0,
        soyaChunksMaxG: double.tryParse(m['soya_chunks_max_g'] ?? '') ?? 50.0,
        monthlyGroceryCapInr: double.tryParse(m['monthly_grocery_cap_inr'] ?? '') ?? 6000.0,
        weightUnit: m['weight_unit'] ?? 'kg',
        liftingUnit: m['lifting_unit'] ?? 'LBS',
        gender: m['gender'] ?? 'male',
        heightCm: double.tryParse(m['height_cm'] ?? '') ?? 169.0,
        ageYears: int.tryParse(m['age_years'] ?? '') ?? 23,
        activityMultiplier: double.tryParse(m['activity_multiplier'] ?? '') ?? 1.55,
        addWatchCaloriesToBudget: (m['add_watch_calories_to_budget'] ?? 'false').toLowerCase() == 'true',
        dailyStepsTarget: int.tryParse(m['daily_steps_target'] ?? '') ?? 10000,
        syncWatchWeightToBodyStats: (m['sync_watch_weight_to_body_stats'] ?? 'false').toLowerCase() == 'true',
        themeMode: (m['theme_mode'] ?? 'light').toLowerCase() == 'dark' ? 'dark' : 'light',
      );

  GlobalConfigState copyWith({
    String? programStartDate,
    double? startWeightKg,
    double? targetWeightKg,
    double? kcalTarget,
    double? proteinTargetG,
    double? carbsTargetG,
    double? fatTargetG,
    double? soyaChunksMaxG,
    double? monthlyGroceryCapInr,
    String? weightUnit,
    String? liftingUnit,
    String? gender,
    double? heightCm,
    int? ageYears,
    double? activityMultiplier,
    bool? addWatchCaloriesToBudget,
    int? dailyStepsTarget,
    bool? syncWatchWeightToBodyStats,
    String? themeMode,
  }) =>
      GlobalConfigState(
        programStartDate: programStartDate ?? this.programStartDate,
        startWeightKg: startWeightKg ?? this.startWeightKg,
        targetWeightKg: targetWeightKg ?? this.targetWeightKg,
        kcalTarget: kcalTarget ?? this.kcalTarget,
        proteinTargetG: proteinTargetG ?? this.proteinTargetG,
        carbsTargetG: carbsTargetG ?? this.carbsTargetG,
        fatTargetG: fatTargetG ?? this.fatTargetG,
        soyaChunksMaxG: soyaChunksMaxG ?? this.soyaChunksMaxG,
        monthlyGroceryCapInr: monthlyGroceryCapInr ?? this.monthlyGroceryCapInr,
        weightUnit: weightUnit ?? this.weightUnit,
        liftingUnit: liftingUnit ?? this.liftingUnit,
        gender: gender ?? this.gender,
        heightCm: heightCm ?? this.heightCm,
        ageYears: ageYears ?? this.ageYears,
        activityMultiplier: activityMultiplier ?? this.activityMultiplier,
        addWatchCaloriesToBudget: addWatchCaloriesToBudget ?? this.addWatchCaloriesToBudget,
        dailyStepsTarget: dailyStepsTarget ?? this.dailyStepsTarget,
        syncWatchWeightToBodyStats: syncWatchWeightToBodyStats ?? this.syncWatchWeightToBodyStats,
        themeMode: themeMode ?? this.themeMode,
      );

  Map<String, String> toSettingsMap() => {
        'program_start_date': programStartDate,
        'start_weight_kg': startWeightKg.toString(),
        'target_weight_kg': targetWeightKg.toString(),
        'kcal_target': kcalTarget.toString(),
        'protein_target_g': proteinTargetG.toString(),
        'carbs_target_g': carbsTargetG.toString(),
        'fat_target_g': fatTargetG.toString(),
        'soya_chunks_max_g': soyaChunksMaxG.toString(),
        'monthly_grocery_cap_inr': monthlyGroceryCapInr.toString(),
        'weight_unit': weightUnit,
        'lifting_unit': liftingUnit,
        'gender': gender,
        'height_cm': heightCm.toString(),
        'age_years': ageYears.toString(),
        'activity_multiplier': activityMultiplier.toString(),
        'add_watch_calories_to_budget': addWatchCaloriesToBudget.toString(),
        'daily_steps_target': dailyStepsTarget.toString(),
        'sync_watch_weight_to_body_stats': syncWatchWeightToBodyStats.toString(),
        'theme_mode': themeMode,
      };
}

enum WearableConnectionStatus {
  connected,
  disconnected,
  permissionDenied,
  healthConnectUnavailable,
  webFallback,
}

enum OAuthConnectionState {
  disconnected,
  connected,
  reconnectRequired,
}

class OAuthProviderStatus {
  final String provider; // 'fitbit' | 'strava'
  final OAuthConnectionState state;
  final String? clientId;
  final String? proxyUrl;
  final bool hasLocalDevSecret;
  final int? expiresAtEpochSec;
  final String? accountLabel;
  final String? lastError;

  const OAuthProviderStatus({
    required this.provider,
    this.state = OAuthConnectionState.disconnected,
    this.clientId,
    this.proxyUrl,
    this.hasLocalDevSecret = false,
    this.expiresAtEpochSec,
    this.accountLabel,
    this.lastError,
  });

  bool get isConnected => state == OAuthConnectionState.connected;
  bool get needsReconnect => state == OAuthConnectionState.reconnectRequired;
}

class WearableWorkoutSummary {
  final String type;
  final int durationMinutes;
  final double caloriesKcal;
  final String? startedAtIso;
  final String? externalId;

  const WearableWorkoutSummary({
    required this.type,
    required this.durationMinutes,
    required this.caloriesKcal,
    this.startedAtIso,
    this.externalId,
  });

  String get dedupeKey =>
      externalId ?? '${startedAtIso ?? ''}|${type.toLowerCase()}|$durationMinutes';

  factory WearableWorkoutSummary.fromJson(Map<String, dynamic> json) => WearableWorkoutSummary(
        type: (json['type'] as String?) ?? 'Workout',
        durationMinutes: ((json['duration_minutes'] as num?) ?? 0).toInt(),
        caloriesKcal: ((json['calories_kcal'] as num?) ?? 0).toDouble(),
        startedAtIso: json['started_at_iso'] as String?,
        externalId: json['external_id'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'type': type,
        'duration_minutes': durationMinutes,
        'calories_kcal': caloriesKcal,
        if (startedAtIso != null) 'started_at_iso': startedAtIso,
        if (externalId != null) 'external_id': externalId,
      };
}

class WearableDailySnapshot {
  final String logDate;
  final int? steps;
  final double? activeCaloriesKcal;
  final double? distanceKm;
  final int? avgHeartRateBpm;
  final int? restingHeartRateBpm;
  final double? sleepHrs;
  final double? weightKg;
  final List<WearableWorkoutSummary> workouts;
  final String source;
  final String? syncedAtIso;

  const WearableDailySnapshot({
    required this.logDate,
    this.steps,
    this.activeCaloriesKcal,
    this.distanceKm,
    this.avgHeartRateBpm,
    this.restingHeartRateBpm,
    this.sleepHrs,
    this.weightKg,
    this.workouts = const [],
    this.source = 'manual',
    this.syncedAtIso,
  });

  /// Merges incoming snapshot without wiping existing non-null fields and deduplicates workouts.
  WearableDailySnapshot mergeWith(WearableDailySnapshot incoming) {
    final byKey = <String, WearableWorkoutSummary>{};
    for (final w in workouts) {
      byKey[w.dedupeKey] = w;
    }
    for (final w in incoming.workouts) {
      byKey[w.dedupeKey] = w;
    }
    final mergedSource = (source == incoming.source || source == 'manual')
        ? incoming.source
        : (source.contains(incoming.source) ? source : '$source+${incoming.source}');

    return WearableDailySnapshot(
      logDate: logDate,
      steps: incoming.steps ?? steps,
      activeCaloriesKcal: incoming.activeCaloriesKcal ?? activeCaloriesKcal,
      distanceKm: incoming.distanceKm ?? distanceKm,
      avgHeartRateBpm: incoming.avgHeartRateBpm ?? avgHeartRateBpm,
      restingHeartRateBpm: incoming.restingHeartRateBpm ?? restingHeartRateBpm,
      sleepHrs: incoming.sleepHrs ?? sleepHrs,
      weightKg: incoming.weightKg ?? weightKg,
      workouts: byKey.values.toList(),
      source: mergedSource,
      syncedAtIso: incoming.syncedAtIso ?? syncedAtIso,
    );
  }

  factory WearableDailySnapshot.fromJson(Map<String, dynamic> json) {
    final rawWks = (json['workouts'] as List<dynamic>?) ?? const [];
    return WearableDailySnapshot(
      logDate: (json['log_date'] as String?) ?? (json['date'] as String?) ?? '',
      steps: (json['steps'] as num?)?.toInt(),
      activeCaloriesKcal: (json['active_calories_kcal'] as num?)?.toDouble(),
      distanceKm: (json['distance_km'] as num?)?.toDouble(),
      avgHeartRateBpm: (json['avg_heart_rate_bpm'] as num?)?.toInt(),
      restingHeartRateBpm: (json['resting_heart_rate_bpm'] as num?)?.toInt(),
      sleepHrs: (json['sleep_hrs'] as num?)?.toDouble(),
      weightKg: (json['weight_kg'] as num?)?.toDouble(),
      workouts: rawWks
          .whereType<Map<String, dynamic>>()
          .map(WearableWorkoutSummary.fromJson)
          .toList(),
      source: (json['source'] as String?) ?? 'manual',
      syncedAtIso: json['synced_at_iso'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'log_date': logDate,
        if (steps != null) 'steps': steps,
        if (activeCaloriesKcal != null) 'active_calories_kcal': activeCaloriesKcal,
        if (distanceKm != null) 'distance_km': distanceKm,
        if (avgHeartRateBpm != null) 'avg_heart_rate_bpm': avgHeartRateBpm,
        if (restingHeartRateBpm != null) 'resting_heart_rate_bpm': restingHeartRateBpm,
        if (sleepHrs != null) 'sleep_hrs': sleepHrs,
        if (weightKg != null) 'weight_kg': weightKg,
        'workouts': workouts.map((w) => w.toJson()).toList(),
        'source': source,
        if (syncedAtIso != null) 'synced_at_iso': syncedAtIso,
      };
}

class WearableSyncResult {
  final WearableConnectionStatus status;
  final List<WearableDailySnapshot> snapshots;
  final String? message;

  const WearableSyncResult({
    required this.status,
    this.snapshots = const [],
    this.message,
  });
}
