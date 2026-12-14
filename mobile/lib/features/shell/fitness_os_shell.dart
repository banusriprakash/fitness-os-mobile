// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/engines/calc_engine.dart';
import '../../providers/app_providers.dart';
import '../analytics/analytics_modules.dart';
import '../nutrition/food_library_module.dart';
import '../nutrition/macro_builder_module.dart';
import '../nutrition/todays_meals_module.dart';
import '../overview/overview_module.dart';
import '../wearables/connect_watch_modal.dart';
import '../workouts/workout_plan_module.dart';
import '../workouts/workouts_hub_module.dart';
import '../../domain/models/domain_models.dart';

class _ModuleMeta {
  final int index;
  final String label;
  final String category;
  final IconData icon;

  const _ModuleMeta({required this.index, required this.label, required this.category, required this.icon});
}

const List<_ModuleMeta> _allModules = [
  _ModuleMeta(index: 0, label: 'Workouts', category: 'Daily Flow', icon: Icons.fitness_center),
  _ModuleMeta(index: 1, label: 'Workout Plan', category: 'Analytics', icon: Icons.calendar_view_week),
  _ModuleMeta(index: 2, label: 'Macro Builder', category: 'Nutrition', icon: Icons.calculate_outlined),
  _ModuleMeta(index: 3, label: "Today's Meals", category: 'Nutrition', icon: Icons.restaurant_menu),
  _ModuleMeta(index: 4, label: 'Food Library', category: 'Nutrition', icon: Icons.menu_book_outlined),
  _ModuleMeta(index: 5, label: 'Overview', category: 'Daily Flow', icon: Icons.analytics_outlined),
  _ModuleMeta(index: 6, label: 'Weekly Trends', category: 'Analytics', icon: Icons.trending_up),
  _ModuleMeta(index: 7, label: 'Personal Records', category: 'Analytics', icon: Icons.emoji_events_outlined),
  _ModuleMeta(index: 8, label: 'Body Stats', category: 'Analytics', icon: Icons.straighten),
  _ModuleMeta(index: 9, label: 'Food & Supp Spend', category: 'Analytics', icon: Icons.currency_rupee),
];

class FitnessOsShell extends ConsumerStatefulWidget {
  const FitnessOsShell({super.key});

  @override
  ConsumerState<FitnessOsShell> createState() => _FitnessOsShellState();
}

class _FitnessOsShellState extends ConsumerState<FitnessOsShell> with WidgetsBindingObserver {
  bool _autoSyncAttempted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(() {
      if (mounted) {
        ref.read(fitnessControllerProvider.notifier).checkWearableAvailability();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(fitnessControllerProvider.notifier).syncWearables(force: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(fitnessControllerProvider);
    final controller = ref.read(fitnessControllerProvider.notifier);
    final selectedDate = ref.watch(selectedDateProvider);
    final activeModule = ref.watch(activeModuleProvider);
    final activeCat = ref.watch(moduleCategoryProvider);
    final themeMode = ref.watch(themeModeProvider);

    if (!state.loading && !_autoSyncAttempted && state.foods.isEmpty) {
      _autoSyncAttempted = true;
      Future.microtask(() => controller.syncNow());
    }

    final startDt = DateTime.tryParse(state.config.programStartDate) ?? DateTime(2026, 12, 12);
    final dayNum = (selectedDate.difference(startDt).inDays + 1).clamp(1, 365);
    final wp = CalcEngine.calculateWeightProgress(
      state.dailyLogs.map((d) => (dayIndex: d.dayNumber.toDouble(), weightKg: d.weightKg)),
    );
    final bmrTdee = CalcEngine.calculateBmrTdee(
      weightKg: wp.latestWeight ?? state.config.startWeightKg,
      heightCm: state.config.heightCm,
      ageYears: state.config.ageYears,
      gender: state.config.gender,
      activityMultiplier: state.config.activityMultiplier,
    );

    int countForModule(int idx) {
      switch (idx) {
        case 0:
          return state.workoutExercises.length;
        case 1:
          return state.workoutDays.where((d) => d.dayType == 'TRAINING').length;
        case 2:
          return state.nutritionLogs.length;
        case 3:
          return state.dietMatrix.length;
        case 4:
          return state.foods.length;
        case 5:
          return wp.trackedDays;
        case 6:
          return 52;
        case 7:
          return state.strengthBenchmarks.length;
        case 8:
          return state.bodyMeasurements.length;
        case 9:
          return 52;
        default:
          return 0;
      }
    }

    final visibleModules = activeCat == 'All Modules'
        ? _allModules
        : _allModules.where((m) => m.category == activeCat).toList();

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(14),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1180),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Persistent Top Global Command Header (CarePulse Frosted Teal Header)
                  Card(
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [context.sem.headerGradientStart, context.sem.headerGradientEnd],
                        ),
                      ),
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Row 1: App Title + Linear Overload + BMR/TDEE + Quick Actions
                          Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [Color(0xFF1D8FAD), Color(0xFF38B8D6)],
                                  ),
                                  borderRadius: BorderRadius.circular(14),
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppColors.primaryIndigo.withValues(alpha: 0.22),
                                      blurRadius: 10,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: const Icon(Icons.favorite_rounded, color: Colors.white, size: 21),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 4,
                                      crossAxisAlignment: WrapCrossAlignment.center,
                                      children: [
                                        const Text('Fitness & Workout Tracker', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: -0.3)),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: context.sem.badgeTint,
                                            borderRadius: BorderRadius.circular(16),
                                            border: Border.all(color: context.sem.accent.withValues(alpha: 0.3)),
                                          ),
                                          child: Text('Linear Overload Active', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: context.sem.accent)),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      'My Health • BMR ${bmrTdee.bmrKcal} kcal • TDEE ${bmrTdee.tdeeKcal} kcal',
                                      style: Theme.of(context).textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              _WatchHeaderButton(
                                state: state,
                                onTap: () => showConnectWatchModal(context),
                              ),
                              const SizedBox(width: 6),
                              AppPill(
                                icon: Icons.sync,
                                label: state.lastSyncedAt != null ? 'Synced' : 'Sync Now',
                                selected: state.lastSyncedAt != null,
                                activeColor: AppColors.optimal,
                                onTap: () => controller.syncNow(),
                              ),
                              const SizedBox(width: 6),
                              Stack(
                                children: [
                                  CircleAvatar(
                                    radius: 18,
                                    backgroundColor: context.sem.badgeTint,
                                    child: IconButton(
                                      tooltip: 'Health Overview & Alerts',
                                      padding: EdgeInsets.zero,
                                      icon: Icon(Icons.notifications_none_rounded, size: 20, color: context.sem.accent),
                                      onPressed: () => ref.read(activeModuleProvider.notifier).state = 5,
                                    ),
                                  ),
                                  Positioned(
                                    right: 4,
                                    top: 4,
                                    child: Container(
                                      width: 8,
                                      height: 8,
                                      decoration: const BoxDecoration(color: AppColors.coralPink, shape: BoxShape.circle),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(width: 4),
                              CircleAvatar(
                                radius: 18,
                                backgroundColor: context.sem.badgeTint,
                                child: IconButton(
                                  tooltip: 'API & Target Settings',
                                  padding: EdgeInsets.zero,
                                  icon: Icon(Icons.settings_outlined, size: 19, color: context.sem.accent),
                                  onPressed: () => _openApiDialog(context),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // Row 2: Compact SaaS Control Strip (NO checkmarks!)
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              InkWell(
                                onTap: () async {
                                  final picked = await showDatePicker(
                                    context: context,
                                    initialDate: startDt,
                                    firstDate: DateTime(2024),
                                    lastDate: DateTime(2030),
                                  );
                                  if (picked != null) {
                                    await controller.updateConfig(
                                      state.config.copyWith(programStartDate: DateFormat('yyyy-MM-dd').format(picked)),
                                    );
                                  }
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: AppColors.optimal.withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(9),
                                    border: Border.all(color: AppColors.optimal.withValues(alpha: 0.3)),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.calendar_today, size: 13, color: AppColors.optimal),
                                      const SizedBox(width: 6),
                                      Text(
                                        'FIRST DAY: ${DateFormat('dd-MM-yyyy').format(startDt)}',
                                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.optimal),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).scaffoldBackgroundColor,
                                  border: Border.all(color: context.sem.border),
                                  borderRadius: BorderRadius.circular(9),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      constraints: const BoxConstraints(),
                                      padding: const EdgeInsets.all(3),
                                      icon: const Icon(Icons.chevron_left, size: 17),
                                      onPressed: () => ref.read(selectedDateProvider.notifier).state =
                                          selectedDate.subtract(const Duration(days: 1)),
                                    ),
                                    Text('Day $dayNum • ${DateFormat('dd-MM-yyyy').format(selectedDate)}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                                    IconButton(
                                      constraints: const BoxConstraints(),
                                      padding: const EdgeInsets.all(3),
                                      icon: const Icon(Icons.chevron_right, size: 17),
                                      onPressed: () => ref.read(selectedDateProvider.notifier).state =
                                          selectedDate.add(const Duration(days: 1)),
                                    ),
                                  ],
                                ),
                              ),
                              AppPill(
                                label: 'Today D$dayNum',
                                selected: false,
                                onTap: () => ref.read(selectedDateProvider.notifier).state = DateTime.now(),
                              ),
                              CompactSegmentedPair(
                                leftLabel: 'Male',
                                rightLabel: 'Female',
                                isLeftSelected: state.config.gender.toLowerCase() != 'female',
                                onSelect: (isMale) => controller.updateConfig(state.config.copyWith(gender: isMale ? 'male' : 'female')),
                              ),
                              CompactSegmentedPair(
                                prefix: 'BODY:',
                                leftLabel: 'KG',
                                rightLabel: 'LBS',
                                isLeftSelected: state.config.weightUnit.toLowerCase() == 'kg',
                                onSelect: (isKg) => controller.updateConfig(state.config.copyWith(weightUnit: isKg ? 'kg' : 'lbs')),
                              ),
                              CompactSegmentedPair(
                                prefix: 'LIFT:',
                                leftLabel: 'KG',
                                rightLabel: 'LBS',
                                isLeftSelected: state.config.liftingUnit.toUpperCase() == 'KG',
                                onSelect: (isKg) => controller.updateConfig(state.config.copyWith(liftingUnit: isKg ? 'KG' : 'LBS')),
                              ),
                              CompactSegmentedPair(
                                leftLabel: 'Light',
                                rightLabel: 'Dark',
                                isLeftSelected: themeMode == ThemeMode.light,
                                onSelect: (isLight) {
                                  final nextMode = isLight ? ThemeMode.light : ThemeMode.dark;
                                  ref.read(themeModeProvider.notifier).state = nextMode;
                                  controller.setThemeMode(nextMode);
                                },
                              ),
                            ],
                          ),
                          const Divider(height: 18),

                          // Row 3: Category Filter Tabs
                          Row(
                            children: [
                              Expanded(
                                child: Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text('CATEGORY:', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: context.sem.textSecondary)),
                                    for (final cat in const [
                                      ('All Modules', 10),
                                      ('Daily Flow', 2),
                                      ('Nutrition', 3),
                                      ('Analytics', 5),
                                    ])
                                      AppPill(
                                        label: cat.$1,
                                        count: cat.$2,
                                        selected: activeCat == cat.$1,
                                        onTap: () => ref.read(moduleCategoryProvider.notifier).state = cat.$1,
                                      ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppColors.primaryIndigo.withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'Current: ${_allModules[activeModule].label}',
                                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.primaryIndigo),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),

                          // Row 4: 10 Module Pills with Counts
                          Wrap(
                            spacing: 7,
                            runSpacing: 7,
                            children: [
                              for (final mod in visibleModules)
                                AppPill(
                                  icon: mod.icon,
                                  label: mod.label,
                                  count: countForModule(mod.index),
                                  selected: activeModule == mod.index,
                                  onTap: () => ref.read(activeModuleProvider.notifier).state = mod.index,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Active Module Content
                  _buildModule(activeModule),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildModule(int idx) {
    switch (idx) {
      case 0:
        return const WorkoutsHubModule();
      case 1:
        return const WorkoutPlanModule();
      case 2:
        return const MacroBuilderModule();
      case 3:
        return const TodaysMealsModule();
      case 4:
        return const FoodLibraryModule();
      case 5:
        return const OverviewModule();
      case 6:
        return const WeeklyTrendsModule();
      case 7:
        return const PersonalRecordsModule();
      case 8:
        return const BodyStatsModule();
      case 9:
        return const FoodSpendModule();
      default:
        return const WorkoutsHubModule();
    }
  }

  Future<void> _openApiDialog(BuildContext context) async {
    final urlCtrl = TextEditingController(text: ref.read(apiBaseUrlProvider));
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('FastAPI Connection & Sync'),
        content: TextField(
          controller: urlCtrl,
          decoration: const InputDecoration(labelText: 'FastAPI Base URL'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save & Sync')),
        ],
      ),
    );
    if (ok == true && urlCtrl.text.trim().isNotEmpty) {
      ref.read(apiBaseUrlProvider.notifier).state = urlCtrl.text.trim();
      await ref.read(fitnessControllerProvider.notifier).syncNow();
    }
    urlCtrl.dispose();
  }
}

class _WatchHeaderButton extends StatelessWidget {
  final FitnessState state;
  final VoidCallback onTap;

  const _WatchHeaderButton({required this.state, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final sem = context.sem;
    final needsReconnect =
        state.fitbitStatus.needsReconnect || state.stravaStatus.needsReconnect;
    final isConnected =
        state.wearableStatus == WearableConnectionStatus.connected ||
            state.fitbitStatus.isConnected ||
            state.stravaStatus.isConnected;

    final Color dotColor;
    final String label;
    if (needsReconnect && !isConnected) {
      dotColor = sem.warning;
      label = 'Reconnect Watch';
    } else if (isConnected) {
      dotColor = sem.optimal;
      label = 'Watch Sync';
    } else {
      dotColor = sem.textSecondary;
      label = 'Connect Watch';
    }

    return Material(
      color: isConnected ? sem.optimal.withValues(alpha: 0.14) : sem.pillInactiveBg,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isConnected ? sem.optimal.withValues(alpha: 0.45) : sem.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.watch_outlined,
                size: 15,
                color: isConnected ? sem.optimal : sem.accent,
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: isConnected ? sem.optimal : sem.textPrimary,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
