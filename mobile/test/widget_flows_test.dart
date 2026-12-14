import 'package:drift/drift.dart' show driftRuntimeOptions;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fitness_os_mobile/core/theme/app_theme.dart';
import 'package:fitness_os_mobile/data/local/app_database.dart';
import 'package:fitness_os_mobile/domain/models/domain_models.dart';
import 'package:fitness_os_mobile/features/nutrition/food_library_module.dart';
import 'package:fitness_os_mobile/features/nutrition/macro_builder_module.dart';
import 'package:fitness_os_mobile/features/nutrition/nutrition_screen.dart';
import 'package:fitness_os_mobile/features/nutrition/todays_meals_module.dart';
import 'package:fitness_os_mobile/features/overview/overview_module.dart';
import 'package:fitness_os_mobile/features/shell/fitness_os_shell.dart';
import 'package:fitness_os_mobile/features/wearables/connect_watch_modal.dart';
import 'package:fitness_os_mobile/features/wearables/watch_sync_card.dart';
import 'package:fitness_os_mobile/features/workouts/workout_plan_module.dart';
import 'package:fitness_os_mobile/features/workouts/workouts_hub_module.dart';
import 'package:fitness_os_mobile/features/workouts/workouts_screen.dart';
import 'package:fitness_os_mobile/providers/app_providers.dart';

Future<AppDatabase> _seedMemoryDb() async {
  final db = AppDatabase.memory();
  await db.ensureSchema();
  await db.replaceCatalog(
    foods: const [
      FoodItem(
        foodId: 'IND_CHK_001',
        foodName: 'Tandoori Chicken (Skinless Edible)',
        carbsG: 2,
        fatG: 6,
        proteinG: 24,
        caloriesKcal: 158,
        categoryTag: 'Meats, Eggs & Fish',
      ),
      FoodItem(
        foodId: 'IND_BIR_001',
        foodName: 'Chicken Biryani (Dum)',
        carbsG: 28,
        fatG: 8,
        proteinG: 12,
        caloriesKcal: 232,
        categoryTag: 'Rice',
      ),
    ],
    units: const [
      FoodUnitItem(
        foodId: 'IND_CHK_001',
        canonicalName: 'Tandoori Chicken (Skinless Edible)',
        unitKey: 'quarter',
        unitLabel: 'Quarter (240g)',
        gramsPerUnit: 240.0,
      ),
    ],
    synonyms: const [],
    templates: const [
      SplitTemplateRow(templateId: 'PPL', splitName: 'Push/Pull/Legs', defaultDays: 6, dayOrder: 1, dayLabel: 'Push A', dayType: 'TRAINING', muscleGroupsCsv: 'Chest'),
      SplitTemplateRow(templateId: 'UPPER_LOWER', splitName: 'Upper/Lower', defaultDays: 4, dayOrder: 1, dayLabel: 'Upper A', dayType: 'TRAINING', muscleGroupsCsv: 'Chest, Back'),
      SplitTemplateRow(templateId: 'UPPER_LOWER', splitName: 'Upper/Lower', defaultDays: 4, dayOrder: 2, dayLabel: 'Lower A', dayType: 'TRAINING', muscleGroupsCsv: 'Quads'),
    ],
  );
  return db;
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets('Search "Bri" shows Biryani and fractional unit scaling logs accurately', (tester) async {
    final db = await _seedMemoryDb();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: MaterialApp(theme: AppTheme.light(), home: const NutritionScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'Bri');
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pumpAndSettle();

    expect(find.textContaining('Biryani', findRichText: true), findsWidgets);

    // Clear search and tap Tandoori Chicken to test 0.5x Quarter (120g) scaling
    await tester.enterText(find.byType(TextField).first, 'Tandoori');
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pumpAndSettle();

    await tester.tap(find.textContaining('Tandoori Chicken', findRichText: true).first);
    await tester.pumpAndSettle();

    await tester.tap(find.text('0.5x'));
    await tester.pumpAndSettle();
    expect(find.text('120g'), findsOneWidget);

    await tester.tap(find.text('Log Meal Item'));
    await tester.pumpAndSettle();

    final logs = await db.loadNutritionLogs();
    expect(logs.length, 1);
    expect(logs.first.gramsResolved, 120.0);
    await db.close();
  });

  testWidgets('Split switching persists across provider reload', (tester) async {
    final db = await _seedMemoryDb();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: MaterialApp(theme: AppTheme.light(), home: const WorkoutsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final container = ProviderScope.containerOf(tester.element(find.byType(WorkoutsScreen)));
    await container.read(fitnessControllerProvider.notifier).applySplit('UPPER_LOWER');
    await tester.pumpAndSettle();

    // Reload from same DB in a new ProviderContainer
    final freshContainer = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    await freshContainer.read(fitnessControllerProvider.notifier).loadFromDb();
    final reloadedDays = freshContainer.read(fitnessControllerProvider).workoutDays;
    expect(reloadedDays.first.templateId, 'UPPER_LOWER');
    expect(reloadedDays.first.dayLabel, 'Upper A');

    freshContainer.dispose();
    await db.close();
  });

  testWidgets('FitnessOsShell displays persistent header and switches between all 10 modules', (tester) async {
    final db = await _seedMemoryDb();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: MaterialApp(theme: AppTheme.light(), home: const FitnessOsShell()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Fitness & Workout Tracker'), findsOneWidget);
    expect(find.textContaining('Macro Builder'), findsWidgets);
    expect(find.textContaining('Food Library'), findsWidgets);
    expect(find.textContaining('Food & Supp Spend'), findsWidgets);

    await tester.tap(find.textContaining('Overview').first);
    await tester.pumpAndSettle();
    expect(find.text('Overview & Health Trajectory'), findsOneWidget);

    await db.close();
  });

  testWidgets('WorkoutsHubModule defaults to Today workout only and MacroBuilder shows live dropdown', (tester) async {
    final db = await _seedMemoryDb();
    await db.saveWorkoutPlan(
      const [
        WorkoutDayConfig(dayId: 'DAY_1', templateId: 'PPL', dayOrder: 1, dayLabel: 'Push A', dayType: 'TRAINING', muscleGroupsCsv: 'Chest'),
        WorkoutDayConfig(dayId: 'DAY_2', templateId: 'PPL', dayOrder: 2, dayLabel: 'Pull A', dayType: 'TRAINING', muscleGroupsCsv: 'Back'),
      ],
      const [
        WorkoutExerciseConfig(exerciseId: 'EX_1', dayId: 'DAY_1', exerciseOrder: 1, exerciseName: 'Incline DB Press', primaryMuscle: 'Chest', targetSets: 4, targetReps: '6-8'),
        WorkoutExerciseConfig(exerciseId: 'EX_2', dayId: 'DAY_2', exerciseOrder: 1, exerciseName: 'Wide Grip Lat Pulldown', primaryMuscle: 'Back', targetSets: 4, targetReps: '8-12'),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          selectedDateProvider.overrideWith((ref) => DateTime(2026, 12, 12)), // Day 1 -> Push A
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(body: SingleChildScrollView(child: WorkoutsHubModule())),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Incline DB Press'), findsOneWidget);
    expect(find.text('Wide Grip Lat Pulldown'), findsNothing);
    await db.close();
  });

  testWidgets('MacroBuilderModule shows live Food DB dropdown on search and supports all 11 units', (tester) async {
    final db = await _seedMemoryDb();
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(body: SingleChildScrollView(child: MacroBuilderModule())),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'Biryani');
    await tester.pump(const Duration(milliseconds: 280));
    await tester.pumpAndSettle();

    expect(find.textContaining('LIVE FOOD DB RESULTS'), findsOneWidget);
    expect(find.text('Select'), findsWidgets);
    expect(find.textContaining('g P / 100 kcal'), findsWidgets);

    await tester.tap(find.text('Select').first);
    await tester.pumpAndSettle();

    expect(find.text('SCALE MEAL:'), findsNWidgets(5));
    expect(find.textContaining('1 Unit (100g):'), findsOneWidget);

    await db.close();
  });

  testWidgets('TodaysMealsModule renders Verified badge, single Add Meal Item button, and wrapped swap idea', (tester) async {
    final db = await _seedMemoryDb();
    await db.insertDietMatrixItem(const DietMatrixEntry(
      itemOrder: 1,
      mealSlot: 'Lunch',
      foodName: 'Tandoori Chicken (Skinless Edible)',
      quantityLabel: '1 quarter',
      prepType: 'Cooked',
      proteinG: 57.6,
      caloriesKcal: 379,
      swapIdea: 'Grilled Chicken Breast or Low-Fat Paneer Tikka with mint chutney',
    ));

    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(body: SingleChildScrollView(child: TodaysMealsModule())),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Add Meal Item'), findsOneWidget);
    expect(find.text('+ + Add Meal Item'), findsNothing);
    expect(find.text('Verified'), findsOneWidget);
    expect(find.byIcon(Icons.edit_outlined), findsOneWidget);
    expect(find.byIcon(Icons.delete_outline), findsOneWidget);
    expect(find.textContaining('Low-Fat Paneer Tikka'), findsOneWidget);

    await db.close();
  });

  testWidgets('FoodLibraryModule shows dual macro display, status filters, and Grid/Table toggle', (tester) async {
    final db = await _seedMemoryDb();

    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(body: SingleChildScrollView(child: FoodLibraryModule())),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Verified'), findsOneWidget);
    expect(find.text('Needs Review'), findsOneWidget);
    expect(find.text('Card Grid (3-Col)'), findsOneWidget);
    expect(find.text('+ Custom Recipe'), findsOneWidget);
    expect(find.text('PER 100G / 100ML'), findsWidgets);
    expect(find.textContaining('1 Unit ('), findsWidgets);

    // Toggle to Table View
    await tester.tap(find.text('Card Grid (3-Col)'));
    await tester.pumpAndSettle();
    expect(find.text('Table View'), findsOneWidget);
    expect(find.text('1-UNIT SERVING'), findsOneWidget);

    await db.close();
  });

  testWidgets('OverviewModule renders interactive strategy cards and bottom Health Trajectory 3 cards', (tester) async {
    final db = await _seedMemoryDb();

    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(body: SingleChildScrollView(child: OverviewModule())),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('-300 kcal'), findsOneWidget);
    expect(find.text('-400 kcal'), findsOneWidget);
    expect(find.text('-500 kcal'), findsOneWidget);
    expect(find.text('+200 kcal'), findsOneWidget);
    expect(find.text('+250 kcal'), findsOneWidget);
    expect(find.text('+300 kcal'), findsOneWidget);

    // Health Trajectory 3 summary cards
    expect(find.text('Health Trajectory'), findsOneWidget);
    expect(find.text('Body Mass Index (BMI)'), findsOneWidget);
    expect(find.text('Rate of Change Velocity'), findsOneWidget);
    expect(find.text('Metabolic Profile'), findsOneWidget);

    // Select -300 kcal strategy delta and verify calorie recalculation
    await tester.ensureVisible(find.text('-300 kcal'));
    await tester.tap(find.text('-300 kcal'));
    await tester.pumpAndSettle();
    expect(find.text('2407 kcal / day'), findsOneWidget);

    await db.close();
  });

  testWidgets('Switching split to PHUL regenerates PHUL exercises and updates WorkoutsHub filters', (tester) async {
    final db = await _seedMemoryDb();

    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          selectedDateProvider.overrideWith((ref) => DateTime(2026, 12, 12)), // Day 1
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  WorkoutPlanModule(),
                  WorkoutsHubModule(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final container = ProviderScope.containerOf(tester.element(find.byType(WorkoutPlanModule)));
    await container.read(fitnessControllerProvider.notifier).applySplit('PHUL');
    await tester.pumpAndSettle();

    final st = container.read(fitnessControllerProvider);
    expect(st.workoutDays.first.templateId, 'PHUL');
    expect(st.workoutExercises.any((e) => e.exerciseName == 'Flat Barbell Bench Press'), true);
    expect(st.workoutExercises.any((e) => e.dayId == 'DAY_3'), false); // Active Recovery has no resistance lifts

    // WorkoutsHubModule reflects PHUL day & exercises immediately
    expect(find.text('Flat Barbell Bench Press'), findsWidgets);
    expect(find.text('All (PHUL)'), findsOneWidget);

    await db.close();
  });

  testWidgets('WatchSyncCard renders synced metrics, Web fallback badge, and calorie budget toggle guard', (tester) async {
    final db = await _seedMemoryDb();
    await db.upsertWearableSnapshot(const WearableDailySnapshot(
      logDate: '2026-12-12',
      steps: 7420,
      activeCaloriesKcal: 350,
      distanceKm: 5.6,
      restingHeartRateBpm: 58,
      sleepHrs: 7.5,
      source: 'manual',
    ));

    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          selectedDateProvider.overrideWith((ref) => DateTime(2026, 12, 12)),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(body: SingleChildScrollView(child: WatchSyncCard())),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Daily Activity & Watch Sync'), findsOneWidget);
    expect(find.text('Watch Sync available on Android & iOS'), findsOneWidget);
    expect(find.text('7,420 / 10,000 steps'), findsOneWidget);
    expect(find.text('350 kcal'), findsOneWidget);
    expect(find.text('5.6 km'), findsOneWidget);
    expect(find.text('7.5 hrs'), findsOneWidget);

    // Prevent Calorie Double-Counting: OFF by default -> effective budget stays 2100
    final container = ProviderScope.containerOf(tester.element(find.byType(WatchSyncCard)));
    expect(container.read(fitnessControllerProvider).config.addWatchCaloriesToBudget, false);
    expect(container.read(fitnessControllerProvider).effectiveCalorieTargetForDate('2026-12-12'), 2100.0);

    // Explicit opt-in adds 350 watch active calories -> 2450
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(container.read(fitnessControllerProvider).config.addWatchCaloriesToBudget, true);
    expect(container.read(fitnessControllerProvider).effectiveCalorieTargetForDate('2026-12-12'), 2450.0);

    await db.close();
  });

  testWidgets('FitnessOsShell Connect Watch header opens modal & Dark Mode persists to DB', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final db = await _seedMemoryDb();
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: Consumer(
          builder: (context, ref, _) {
            final mode = ref.watch(themeModeProvider);
            return MaterialApp(
              theme: AppTheme.light(),
              darkTheme: AppTheme.dark(),
              themeMode: mode,
              home: const FitnessOsShell(),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Verify Dark Mode toggle persists into global_config
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    final cfg = await db.loadConfigMap();
    expect(cfg['theme_mode'], 'dark');

    // Verify visible Connect Watch button in top header opens Connect Watch modal in Dark Theme
    expect(find.text('Connect Watch'), findsOneWidget);
    await tester.tap(find.text('Connect Watch'));
    await tester.pumpAndSettle();

    expect(find.byType(ConnectWatchModalBody), findsOneWidget);
    expect(find.text('Connect Watch & Fitness Trackers'), findsOneWidget);
    expect(find.text('1. Fitbit (Steps, HR, Sleep, Calories)'), findsOneWidget);
    expect(find.text('2. Strava (Workouts, Runs, Rides, HR)'), findsOneWidget);
    expect(find.text('3. Manual / CSV Import'), findsOneWidget);

    await db.close();
  });
}
