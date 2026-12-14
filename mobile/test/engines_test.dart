import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:fitness_os_mobile/data/local/app_database.dart';
import 'package:fitness_os_mobile/data/wearable/fitbit_web_service.dart';
import 'package:fitness_os_mobile/data/wearable/strava_web_service.dart';
import 'package:fitness_os_mobile/data/wearable/wearable_service.dart';
import 'package:fitness_os_mobile/data/wearable/web_fallback_wearable_service.dart';
import 'package:fitness_os_mobile/data/wearable/web_oauth_bridge.dart';
import 'package:fitness_os_mobile/domain/engines/calc_engine.dart';
import 'package:fitness_os_mobile/domain/engines/search_engine.dart';
import 'package:fitness_os_mobile/domain/engines/workout_engine.dart';
import 'package:fitness_os_mobile/domain/models/domain_models.dart';

void main() {
  group('CalcEngine Golden Vectors (specs/05_golden_tests.md)', () {
    test('RND-01..07 & FMT-01..09 rounding and formatting', () {
      expect(CalcEngine.roundExact(80.7 - 80.0, 1), 0.7);
      expect(CalcEngine.roundExact(1e-13, 2), 0.0);
      expect(CalcEngine.roundExact(-1e-13, 2).toString(), '0.0');
      expect(CalcEngine.roundExact(2.5, 0), 3.0);
      expect(CalcEngine.roundExact(2.35, 1), 2.4);
      expect(CalcEngine.roundExact(1.235, 2), 1.24);
      expect(CalcEngine.roundExact(-0.004, 2).toString(), '0.0');

      expect(CalcEngine.formatMetric(80.0, 'weight'), '80 kg');
      expect(CalcEngine.formatMetric(79.44, 'weight'), '79.4 kg');
      expect(CalcEngine.formatMetric(79.45, 'weight'), '79.5 kg');
      expect(CalcEngine.formatMetric(0.0, 'weekly_trend'), '0 kg/wk');
      expect(CalcEngine.formatMetric(-0.5, 'weekly_trend'), '-0.5 kg/wk');
      expect(CalcEngine.formatMetric(0.555, 'weekly_trend'), '+0.56 kg/wk');
      expect(CalcEngine.formatMetric(2099.5, 'calories'), '2100 kcal');
      expect(CalcEngine.formatMetric(25.0, 'macro'), '25 g');
      expect(CalcEngine.formatMetric(24.94, 'macro'), '24.9 g');
    });

    test('MAC-01..06 & AGG-01 macro scaling and boundary rounding', () {
      const chicken = FoodItem(
        foodId: 'CHK_1',
        foodName: 'Chicken',
        defaultUnit: '100g',
        baseGramWeight: 100.0,
        carbsG: 0.0,
        fatG: 3.6,
        proteinG: 25.0,
        caloriesKcal: 132.0,
        categoryTag: 'Meats, Eggs & Fish',
      );
      const tandoori = FoodItem(
        foodId: 'IND_CHK_001',
        foodName: 'Tandoori Chicken (Skinless Edible)',
        defaultUnit: '100g',
        baseGramWeight: 100.0,
        carbsG: 2.0,
        fatG: 6.0,
        proteinG: 24.0,
        caloriesKcal: 158.0,
        categoryTag: 'Meats, Eggs & Fish',
      );
      const unitMap = {'piece': 120.0, 'quarter': 240.0};

      final m1 = CalcEngine.calculateFoodMacros(chicken, 150, 'g', const {});
      expect((m1.gramsResolved, m1.caloriesKcal, m1.proteinG, m1.carbsG, m1.fatG), (150.0, 198.0, 37.5, 0.0, 5.4));

      final m2 = CalcEngine.calculateFoodMacros(chicken, 0.25, 'kg', const {});
      expect((m2.gramsResolved, m2.caloriesKcal, m2.proteinG, m2.carbsG, m2.fatG), (250.0, 330.0, 62.5, 0.0, 9.0));

      final m3 = CalcEngine.calculateFoodMacros(tandoori, 1.5, 'piece', unitMap);
      expect((m3.gramsResolved, m3.caloriesKcal, m3.proteinG, m3.carbsG, m3.fatG), (180.0, 284.0, 43.2, 3.6, 10.8));

      final m4 = CalcEngine.calculateFoodMacros(tandoori, 0.5, 'quarter', unitMap);
      expect((m4.gramsResolved, m4.caloriesKcal, m4.proteinG, m4.carbsG, m4.fatG), (120.0, 190.0, 28.8, 2.4, 7.2));

      expect(() => CalcEngine.calculateFoodMacros(chicken, 1, 'katori', const {}), throwsArgumentError);
      expect(() => CalcEngine.calculateFoodMacros(chicken, 1, 'cup', const {}), throwsArgumentError);

      // Standard 11-unit fallback mode (for Macro Builder / logging)
      const whey = FoodItem(
        foodId: 'WHEY_1',
        foodName: 'Whey Isolate',
        defaultUnit: '100g (1 unit = 32g)',
        baseGramWeight: 32.0,
        carbsG: 4.0,
        fatG: 1.5,
        proteinG: 80.0,
        caloriesKcal: 350.0,
        categoryTag: 'Whey & Supplements',
      );
      expect(CalcEngine.resolveSingleUnitWeight(whey), 32.0);
      expect(CalcEngine.proteinDensityPer100Kcal(chicken), 18.9);
      final opts = CalcEngine.unitOptionsForFood(whey, const []);
      expect(opts.length, 11);
      expect(
        CalcEngine.calculateFoodMacros(whey, 1, 'scoop', const {}, allowStandardUnits: true).gramsResolved,
        32.0,
      );
      expect(
        CalcEngine.calculateFoodMacros(chicken, 1, 'katori', const {}, allowStandardUnits: true).gramsResolved,
        150.0,
      );
      expect(
        CalcEngine.calculateFoodMacros(chicken, 1, 'davara', const {}, allowStandardUnits: true).gramsResolved,
        135.0,
      );
      expect(
        CalcEngine.calculateFoodMacros(chicken, 1, 'plate', const {}, allowStandardUnits: true).gramsResolved,
        250.0,
      );
      expect(
        CalcEngine.calculateFoodMacros(chicken, 1, 'cup', const {}, allowStandardUnits: true).gramsResolved,
        175.0,
      );
      expect(
        CalcEngine.calculateFoodMacros(chicken, 1, 'tbsp', const {}, allowStandardUnits: true).gramsResolved,
        14.0,
      );
      expect(
        CalcEngine.calculateFoodMacros(chicken, 1, 'tsp', const {}, allowStandardUnits: true).gramsResolved,
        5.0,
      );

      final agg = CalcEngine.aggregateMealTotals(const [
        ScaledFoodMacros(
          gramsResolved: 10,
          rawCalories: 10.4,
          rawProteinG: 0.34,
          rawCarbsG: 0,
          rawFatG: 0,
          caloriesKcal: 10,
          proteinG: 0.3,
          carbsG: 0,
          fatG: 0,
        ),
        ScaledFoodMacros(
          gramsResolved: 10,
          rawCalories: 10.4,
          rawProteinG: 0.34,
          rawCarbsG: 0,
          rawFatG: 0,
          caloriesKcal: 10,
          proteinG: 0.3,
          carbsG: 0,
          fatG: 0,
        ),
        ScaledFoodMacros(
          gramsResolved: 10,
          rawCalories: 10.4,
          rawProteinG: 0.34,
          rawCarbsG: 0,
          rawFatG: 0,
          caloriesKcal: 10,
          proteinG: 0.3,
          carbsG: 0,
          fatG: 0,
        ),
      ]);
      expect(agg.proteinG, 1.0);
      expect(agg.caloriesKcal, 31.0);
    });

    test('WGT-01..05 & NUT-01..03 weight OLS & nutrition averages', () {
      final w1 = CalcEngine.calculateWeightProgress(const []);
      expect((w1.latestWeight, w1.netProgress, w1.weeklyTrendOls), (null, 0.0, 0.0));

      final w2 = CalcEngine.calculateWeightProgress(const [(dayIndex: 1, weightKg: 80.0)]);
      expect((w2.latestWeight, w2.netProgress, w2.weeklyTrendOls), (80.0, 0.0, 0.0));

      final w3 = CalcEngine.calculateWeightProgress(const [
        (dayIndex: 1, weightKg: 80.0),
        (dayIndex: 4, weightKg: 79.4),
      ]);
      expect((w3.latestWeight, w3.netProgress, w3.lifetimeAvgWeekly, w3.weeklyTrendOls), (79.4, -0.6, 0.0, -1.4));

      final w4 = CalcEngine.calculateWeightProgress(const [
        (dayIndex: 1, weightKg: 80.0),
        (dayIndex: 2, weightKg: 0.0),
        (dayIndex: 3, weightKg: null),
        (dayIndex: 8, weightKg: 79.3),
      ]);
      expect((w4.latestWeight, w4.netProgress, w4.lifetimeAvgWeekly, w4.weeklyTrendOls), (79.3, -0.7, -0.7, -0.7));

      final w5Entries = [
        for (int d = 1; d <= 7; d++) (dayIndex: d.toDouble(), weightKg: 80.0 + 0.2 * (d - 1)),
        for (int d = 8; d <= 35; d++) (dayIndex: d.toDouble(), weightKg: 81.0 - 0.1 * (d - 8)),
      ];
      final w5 = CalcEngine.calculateWeightProgress(w5Entries, windowDays: 28);
      expect(w5.weeklyTrendOls, -0.7);

      final n1 = CalcEngine.calculateNutritionAverages(const [
        DailyLogEntry(dayNumber: 1, logDate: '2026-12-12', calTaken: 0, proteinTakenG: 0),
        DailyLogEntry(dayNumber: 2, logDate: '2026-12-13', calTaken: 2100, proteinTakenG: 130),
        DailyLogEntry(dayNumber: 3, logDate: '2026-12-14', calTaken: 0, proteinTakenG: 0),
        DailyLogEntry(dayNumber: 4, logDate: '2026-12-15', calTaken: 1900, proteinTakenG: 120),
      ]);
      expect((n1.avgCalories, n1.avgProtein, n1.loggedDays), (2000, 125.0, 2));
    });

    test('STR-01..08, RDY-01..02, BDG-01..03, BODY-01, VOL-01..04', () {
      expect(CalcEngine.estimate1RM(100, 10), 133.3);
      expect(CalcEngine.estimate1RM(80, 0), 0.0);
      expect(
        CalcEngine.sessionTonnageKg(const [
          WorkoutSetInput(setNumber: 1, weight: 100, reps: 8, unit: 'LBS'),
          WorkoutSetInput(setNumber: 2, weight: 100, reps: 8, unit: 'LBS'),
        ]),
        725.75,
      );
      expect(CalcEngine.evaluateCoachCommand(120, null, 8), 'UP WEIGHT 🚀');
      expect(CalcEngine.evaluateCoachCommand(120, null, 6), 'MAINTAIN 🛑');
      expect(CalcEngine.evaluateCoachCommand(125, 120, 6), 'UP WEIGHT 🚀');
      expect(CalcEngine.evaluateCoachCommand(118, 120, 10), 'MAINTAIN 🛑');

      expect(CalcEngine.evaluateReadiness(7.5, 3, 58).status, 'OPTIMAL');
      expect(CalcEngine.evaluateReadiness(4.5, 9, 78).deloadRecommended, true);

      final b1 = CalcEngine.calculateBudgetSummary(const [
        BudgetEntryItem(clientEntryId: '1', weekNumber: 1, entryDate: '2026-12-12', monthKey: '2026-12', category: 'Chicken (₹)', amountInr: 2000),
        BudgetEntryItem(clientEntryId: '2', weekNumber: 1, entryDate: '2026-12-13', monthKey: '2026-12', category: 'Whey (₹)', amountInr: 1500),
      ]);
      expect((b1.totalSpentInr, b1.nonSupplementSpentInr, b1.remainingInr, b1.utilizationPct, b1.status),
          (3500.0, 2000.0, 4000.0, 33.3, 'ON TRACK'));

      final body = CalcEngine.calculateBodyMetrics(weightKg: 80.0, navelIn: 32.0, chestIn: 42.0);
      expect((body.vTaperRatio, body.bodyFatPct), (1.31, 11.3));

      final vol = WorkoutSplitEngine.computeWeeklyVolume(
        const [
          WorkoutDayConfig(dayId: 'DAY_1', templateId: 'PPL', dayOrder: 1, dayLabel: 'Push', dayType: 'TRAINING', muscleGroupsCsv: 'Chest'),
          WorkoutDayConfig(dayId: 'DAY_6', templateId: 'PPL', dayOrder: 6, dayLabel: 'Rest', dayType: 'REST', muscleGroupsCsv: ''),
        ],
        const [
          WorkoutExerciseConfig(exerciseId: 'E1', dayId: 'DAY_1', exerciseOrder: 1, exerciseName: 'Bench', primaryMuscle: 'Chest', secondaryMuscle: 'Triceps', targetSets: 4, targetReps: '6-8'),
          WorkoutExerciseConfig(exerciseId: 'E2', dayId: 'DAY_6', exerciseOrder: 1, exerciseName: 'Pushup', primaryMuscle: 'Chest', secondaryMuscle: 'Triceps', targetSets: 4, targetReps: '10-12'),
        ],
      );
      final chest = vol.firstWhere((r) => r.muscle == 'Chest');
      final triceps = vol.firstWhere((r) => r.muscle == 'Triceps');
      expect((chest.directSets, chest.effectiveSets), (4, 4.0));
      expect((triceps.indirectSets, triceps.effectiveSets), (2.0, 2.0));
      expect(WorkoutSplitEngine.estimateSessionMinutes('TRAINING', 4, 14), 53);

      final bmr = CalcEngine.calculateBmrTdee(weightKg: 80, heightCm: 169, ageYears: 23, gender: 'male');
      expect(bmr.bmrKcal, 1746);
      expect(bmr.tdeeKcal, 2707);
      expect(bmr.cutting.caloriesKcal, 2207);

      final customCut = CalcEngine.calculateBmrTdee(
        weightKg: 80,
        heightCm: 169,
        ageYears: 23,
        gender: 'male',
        cuttingDelta: -300,
        leanBulkDelta: 250,
      );
      expect(customCut.cutting.caloriesKcal, 2407);
      expect(customCut.leanBulk.caloriesKcal, 2957);
      expect(customCut.leanBulk.estimatedWeeklyChangeKg, 0.23);

      final bmi = CalcEngine.calculateBmi(weightKg: 80, heightCm: 169);
      expect(bmi.bmi, 28.0);
      expect(bmi.classification, 'Overweight');
      expect((bmi.idealMinKg, bmi.idealMaxKg), (52.8, 71.1));
    });
  });

  group('FoodSearchEngine Prefix-Fuzzy & Synonym Tests', () {
    final engine = FoodSearchEngine(
      foods: const [
        FoodItem(foodId: 'IND_CHK_001', foodName: 'Tandoori Chicken (Skinless Edible)', carbsG: 2, fatG: 6, proteinG: 24, caloriesKcal: 158, categoryTag: 'Meats, Eggs & Fish'),
        FoodItem(foodId: 'IND_CHK_004', foodName: 'Butter Chicken (Restaurant)', carbsG: 8, fatG: 12, proteinG: 16, caloriesKcal: 204, categoryTag: 'Sabzis & Curries'),
        FoodItem(foodId: 'IND_BIR_001', foodName: 'Chicken Biryani (Dum)', carbsG: 28, fatG: 8, proteinG: 12, caloriesKcal: 232, categoryTag: 'Rice'),
        FoodItem(foodId: 'IND_PAN_001', foodName: 'Paneer Tikka', carbsG: 4, fatG: 14, proteinG: 18, caloriesKcal: 214, categoryTag: 'Dairy & Fats'),
        FoodItem(foodId: 'IND_CHK_010', foodName: 'Chicken Masala', carbsG: 5, fatG: 7, proteinG: 20, caloriesKcal: 163, categoryTag: 'Sabzis & Curries'),
        FoodItem(foodId: 'IND_CHK_011', foodName: 'Chicken Tikka Masala', carbsG: 7, fatG: 9, proteinG: 18, caloriesKcal: 181, categoryTag: 'Sabzis & Curries'),
      ],
      synonyms: const [
        FoodSynonymItem(synonymTerm: 'murgh makhani', targetCanonical: 'IND_CHK_004'),
      ],
    );

    test('Matches Bri, Briyan, Chkn, Pnr, Murgh Makhani, and exact tiebreak', () {
      expect(engine.search(query: 'Bri').results.first.food.foodName, contains('Biryani'));
      expect(engine.search(query: 'Briyan').results.first.food.foodName, contains('Biryani'));
      expect(engine.search(query: 'Chkn').results.any((h) => h.food.foodName.contains('Chicken')), true);
      expect(engine.search(query: 'Pnr').results.first.food.foodName, contains('Paneer'));
      expect(engine.search(query: 'Murgh Makhani').results.first.food.foodId, 'IND_CHK_004');
      expect(engine.search(query: 'Chicken Masala').results.first.food.foodName, 'Chicken Masala');
      expect(engine.search(query: 'xyzqwert').results, isEmpty);
    });
  });

  group('Wearable Models, Cache & WebFallbackWearableService', () {
    test('GlobalConfig defaults addWatchCaloriesToBudget to false & round-trips settings', () {
      const cfg = GlobalConfigState();
      expect(cfg.addWatchCaloriesToBudget, false);
      expect(cfg.dailyStepsTarget, 10000);
      final round = GlobalConfigState.fromMap(cfg.copyWith(addWatchCaloriesToBudget: true, dailyStepsTarget: 12000).toSettingsMap());
      expect(round.addWatchCaloriesToBudget, true);
      expect(round.dailyStepsTarget, 12000);
    });

    test('WearableImportParser parses JSON & CSV and persists cleanly in AppDatabase', () async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      final db = AppDatabase.memory();
      await db.ensureSchema();

      final jsonRows = WearableImportParser.parseSnapshots(
        '[{"log_date":"2026-12-12","steps":8420,"active_calories_kcal":340,"distance_km":6.1,"sleep_hrs":7.4,"resting_hr":58}]',
      );
      final csvRows = WearableImportParser.parseSnapshots(
        'date,steps,active_calories_kcal,distance_km,sleep_hrs,resting_hr,weight_kg\n2026-12-13,10250,410,7.8,7.9,56,79.6',
      );
      await db.upsertWearableSnapshots([...jsonRows, ...csvRows]);
      final loaded = await db.loadWearableSnapshots();
      expect(loaded.length, 2);
      expect(loaded.first.logDate, '2026-12-13');
      expect(loaded.first.steps, 10250);
      expect(loaded.first.activeCaloriesKcal, 410);
      expect(loaded.first.weightKg, 79.6);

      final webSvc = WebFallbackWearableService();
      expect(webSvc.isSupportedOnPlatform, false);
      final res = await webSvc.fetchDaySnapshot(DateTime(2026, 12, 13));
      expect(res.status, WearableConnectionStatus.webFallback);
      expect(res.snapshots, isEmpty);

      await db.close();
    });

    test('GlobalConfigState round-trips themeMode and defaults light', () {
      const def = GlobalConfigState();
      expect(def.themeMode, 'light');
      final round = GlobalConfigState.fromMap(def.copyWith(themeMode: 'dark').toSettingsMap());
      expect(round.themeMode, 'dark');
    });

    test('FitbitWebService PKCE challenge, CSRF guard, query cleanup & Reconnect Required', () async {
      // RFC 7636 Appendix B test vector check for base64url(sha256)
      const verifier = 'dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk';
      expect(
        FitbitWebService.buildCodeChallengeS256(verifier),
        'E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM',
      );

      final bridge = MemoryOAuthBridge(isWebPlatform: true, redirectUri: 'http://localhost:53546');
      final fitbit = FitbitWebService(bridge: bridge);
      fitbit.startAuth(clientIdOverride: 'fitbit_cid_123');
      expect(bridge.lastNavigatedUrl, contains('code_challenge_method=S256'));
      expect(bridge.lastNavigatedUrl, contains('client_id=fitbit_cid_123'));

      // CSRF mismatch clears query params and marks reconnectRequired without crashing
      final okMismatch = await fitbit.handleCallbackIfPresent({
        'code': 'abc',
        'state': 'fitbit_wrong_state',
      });
      expect(okMismatch, false);
      expect(bridge.urlCleared, true);
      expect(fitbit.getStatus().state, OAuthConnectionState.reconnectRequired);

      // Expired token with missing refresh_token cleanly transitions to reconnectRequired
      fitbit.disconnect();
      bridge.setItem('fitbit_access_token', 'old_tok');
      bridge.setItem('fitbit_expires_at', '100');
      final token = await fitbit.ensureValidAccessToken();
      expect(token, isNull);
      expect(fitbit.getStatus().state, OAuthConnectionState.reconnectRequired);
    });

    test('StravaWebService deduplicates workouts by externalId and merges cleanly with Fitbit', () async {
      final snapshots = StravaWebService.mapActivitiesToSnapshots([
        {
          'id': 9001,
          'sport_type': 'Run',
          'start_date_local': '2026-12-13T07:15:00Z',
          'moving_time': 2400,
          'distance': 5200,
          'calories': 420,
          'average_heartrate': 152.0,
        },
        // Duplicate activity ID should be ignored
        {
          'id': 9001,
          'sport_type': 'Run',
          'start_date_local': '2026-12-13T07:15:00Z',
          'moving_time': 2400,
          'distance': 5200,
          'calories': 420,
          'average_heartrate': 152.0,
        },
      ]);
      expect(snapshots.length, 1);
      expect(snapshots.first.workouts.length, 1);
      expect(snapshots.first.workouts.first.externalId, 'strava:9001');
      expect(snapshots.first.distanceKm, 5.2);
      expect(snapshots.first.activeCaloriesKcal, 420);

      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      final db = AppDatabase.memory();
      await db.ensureSchema();
      await db.upsertWearableSnapshot(const WearableDailySnapshot(
        logDate: '2026-12-13',
        steps: 9100,
        restingHeartRateBpm: 57,
        sleepHrs: 7.6,
        source: 'fitbit',
      ));
      await db.upsertWearableSnapshots(snapshots);
      final loaded = await db.loadWearableSnapshots();
      expect(loaded.length, 1);
      expect(loaded.first.steps, 9100);
      expect(loaded.first.sleepHrs, 7.6);
      expect(loaded.first.workouts.length, 1);
      expect(loaded.first.source, 'fitbit+strava');
      await db.close();
    });
  });
}
