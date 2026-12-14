import 'package:fl_chart/fl_chart.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/engines/calc_engine.dart';
import '../../domain/models/domain_models.dart';
import '../../providers/app_providers.dart';
import '../wearables/watch_sync_card.dart';

class OverviewModule extends ConsumerStatefulWidget {
  const OverviewModule({super.key});

  @override
  ConsumerState<OverviewModule> createState() => _OverviewModuleState();
}

class _OverviewModuleState extends ConsumerState<OverviewModule> {
  final _heightCtrl = TextEditingController();
  final _ageCtrl = TextEditingController();
  final _weightCtrl = TextEditingController();
  double? _activityOverride;
  double _cuttingDelta = -500.0;
  double _leanBulkDelta = 250.0;
  String? _lastSyncedWeightUnit;
  bool _initialized = false;

  @override
  void dispose() {
    _heightCtrl.dispose();
    _ageCtrl.dispose();
    _weightCtrl.dispose();
    super.dispose();
  }

  void _syncControllersFromState(FitnessState st) {
    final wp = CalcEngine.calculateWeightProgress(
      st.dailyLogs.map((d) => (dayIndex: d.dayNumber.toDouble(), weightKg: d.weightKg)),
      windowDays: 28,
    );
    final latestKg = wp.latestWeight ?? st.config.startWeightKg;
    final isLbs = st.config.weightUnit.toLowerCase() == 'lbs';
    final displayW = isLbs ? CalcEngine.roundExact(latestKg / lbsToKg, 1) : CalcEngine.roundExact(latestKg, 1);

    _heightCtrl.text = st.config.heightCm.truncate().toString();
    _ageCtrl.text = st.config.ageYears.toString();
    _weightCtrl.text = displayW == displayW.truncateToDouble() ? displayW.truncate().toString() : displayW.toString();
    _activityOverride = st.config.activityMultiplier;
    _lastSyncedWeightUnit = st.config.weightUnit;
    _initialized = true;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<FitnessState>(fitnessControllerProvider, (prev, next) {
      if (!next.loading &&
          (prev?.loading == true ||
              prev?.config != next.config ||
              prev?.dailyLogs.length != next.dailyLogs.length)) {
        _syncControllersFromState(next);
      }
    });

    final state = ref.watch(fitnessControllerProvider);
    final controller = ref.read(fitnessControllerProvider.notifier);
    final selectedDate = ref.watch(selectedDateProvider);

    if (!_initialized && !state.loading) {
      _syncControllersFromState(state);
    } else if (_lastSyncedWeightUnit != null && _lastSyncedWeightUnit != state.config.weightUnit) {
      _syncControllersFromState(state);
    }

    final wp = CalcEngine.calculateWeightProgress(
      state.dailyLogs.map((d) => (dayIndex: d.dayNumber.toDouble(), weightKg: d.weightKg)),
      windowDays: 28,
    );
    final isLbs = state.config.weightUnit.toLowerCase() == 'lbs';
    final savedWeightKg = wp.latestWeight ?? state.config.startWeightKg;
    final parsedW = double.tryParse(_weightCtrl.text);
    final activeWeightKg = (parsedW != null && parsedW > 0)
        ? (isLbs ? parsedW * lbsToKg : parsedW)
        : savedWeightKg;
    final hCm = double.tryParse(_heightCtrl.text) ?? state.config.heightCm;
    final ageY = int.tryParse(_ageCtrl.text) ?? state.config.ageYears;
    final rawMult = _activityOverride ?? state.config.activityMultiplier;
    const allowedMults = [1.2, 1.375, 1.55, 1.725];
    final actMult = allowedMults.contains(rawMult) ? rawMult : 1.55;

    final bmrTdee = CalcEngine.calculateBmrTdee(
      weightKg: activeWeightKg,
      heightCm: hCm,
      ageYears: ageY,
      gender: state.config.gender,
      activityMultiplier: actMult,
      cuttingDelta: _cuttingDelta,
      leanBulkDelta: _leanBulkDelta,
    );
    final bmi = CalcEngine.calculateBmi(weightKg: activeWeightKg, heightCm: hCm);
    final dateStr = DateFormat('yyyy-MM-dd').format(selectedDate);
    final todayWearable = state.wearableForDate(dateStr);
    final todayLogMatches = state.dailyLogs.where((d) => d.logDate == dateStr);
    final todayLog = todayLogMatches.isEmpty ? null : todayLogMatches.first;
    final todayMeals = state.nutritionLogs.where((m) => m.logDate == dateStr).toList();
    final todayCalTaken = CalcEngine.roundExact(todayMeals.fold(0.0, (s, e) => s + e.caloriesKcal), 0).truncate();
    final todayProtTaken = CalcEngine.roundExact(todayMeals.fold(0.0, (s, e) => s + e.proteinG), 1);
    final todaySteps = todayWearable?.steps ?? todayLog?.steps ?? 0;
    final todaySleep = todayWearable?.sleepHrs ?? todayLog?.sleepHrs;
    final todayRhr = todayWearable?.restingHeartRateBpm ?? todayLog?.restingHr;
    final startDt = DateTime.tryParse(state.config.programStartDate) ?? DateTime(2026, 12, 12);
    final dayNum = (selectedDate.difference(startDt).inDays + 1).clamp(1, 365);
    final sortedDays = List<WorkoutDayConfig>.from(state.workoutDays)..sort((a, b) => a.dayOrder.compareTo(b.dayOrder));
    final activeSplitDay = sortedDays.isEmpty ? null : sortedDays[(dayNum - 1) % sortedDays.length];
    final soyaToday = todayMeals
        .where((m) => m.foodName.toLowerCase().contains('soya') && m.foodName.toLowerCase().contains('chunk'))
        .fold(0.0, (s, e) => s + e.gramsResolved);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. CarePulse Cerulean-Ice Hero Banner
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [context.sem.heroGradientStart, context.sem.heroGradientEnd],
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.primaryIndigo.withValues(alpha: 0.20),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Wrap(
            spacing: 12,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Overview & Health Trajectory', style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800, letterSpacing: -0.2)),
                  SizedBox(height: 3),
                  Text('My Health • Live biometrics, activity rings, wearable sync & calorie strategies', style: TextStyle(color: Color(0xFFE6F7FC), fontSize: 12)),
                ],
              ),
              FilledButton.tonal(
                style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: AppColors.primaryIndigo),
                onPressed: () => ref.read(activeModuleProvider.notifier).state = 0,
                child: const Text('Workouts'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 1b. CarePulse "My metrics" Soft Icon-Tile Grid
        const Text('My metrics', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            final cols = constraints.maxWidth >= 900 ? 4 : 2;
            final tileW = (constraints.maxWidth - (12 * (cols - 1))) / cols;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _CareMetricTile(
                  width: tileW,
                  icon: Icons.local_fire_department_outlined,
                  iconColor: AppColors.coralPink,
                  title: 'Calories',
                  subtitle: '$todayCalTaken / ${state.effectiveCalorieTargetForDate(dateStr).truncate()} kcal',
                  onTap: () => ref.read(activeModuleProvider.notifier).state = 2,
                ),
                _CareMetricTile(
                  width: tileW,
                  icon: Icons.bolt_outlined,
                  iconColor: AppColors.primaryIndigo,
                  title: 'Protein Intake',
                  subtitle: '${todayProtTaken}g / ${state.config.proteinTargetG.truncate()}g',
                  onTap: () => ref.read(activeModuleProvider.notifier).state = 2,
                ),
                _CareMetricTile(
                  width: tileW,
                  icon: Icons.directions_walk_rounded,
                  iconColor: AppColors.primaryAccent,
                  title: 'Daily Steps',
                  subtitle: '${NumberFormat('#,##0').format(todaySteps)} / ${NumberFormat('#,##0').format(state.config.dailyStepsTarget)}',
                  onTap: () {},
                ),
                _CareMetricTile(
                  width: tileW,
                  icon: Icons.favorite_border_rounded,
                  iconColor: AppColors.coralPink,
                  title: 'Heart Rate',
                  subtitle: todayRhr != null ? '$todayRhr bpm RHR' : 'No RHR logged',
                  onTap: () {},
                ),
                _CareMetricTile(
                  width: tileW,
                  icon: Icons.bedtime_outlined,
                  iconColor: AppColors.primaryIndigo,
                  title: 'Sleep',
                  subtitle: todaySleep != null ? '$todaySleep hrs' : 'No sleep logged',
                  onTap: () => ref.read(activeModuleProvider.notifier).state = 0,
                ),
                _CareMetricTile(
                  width: tileW,
                  icon: Icons.monitor_weight_outlined,
                  iconColor: AppColors.optimal,
                  title: 'Bodyweight',
                  subtitle: CalcEngine.formatWeightInUnit(savedWeightKg, state.config.weightUnit),
                  onTap: () => ref.read(activeModuleProvider.notifier).state = 8,
                ),
                _CareMetricTile(
                  width: tileW,
                  icon: Icons.fitness_center_outlined,
                  iconColor: AppColors.primaryIndigo,
                  title: "Today's Workout",
                  subtitle: activeSplitDay?.dayLabel ?? 'Rest / Custom',
                  onTap: () => ref.read(activeModuleProvider.notifier).state = 0,
                ),
                _CareMetricTile(
                  width: tileW,
                  icon: Icons.insights_outlined,
                  iconColor: AppColors.primaryAccent,
                  title: 'Body Mass Index',
                  subtitle: 'BMI ${bmi.bmi} • ${bmi.classification}',
                  onTap: () => ref.read(activeModuleProvider.notifier).state = 6,
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 14),

        // 1c. CarePulse Charts + Alerts Showcase Row
        LayoutBuilder(
          builder: (context, constraints) {
            final cols = constraints.maxWidth >= 960 ? 3 : 1;
            final w = (constraints.maxWidth - (12 * (cols - 1))) / cols;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                SizedBox(
                  width: w,
                  child: _DualTrendCard(
                    dailyLogs: state.dailyLogs,
                    kcalTarget: state.config.kcalTarget,
                  ),
                ),
                SizedBox(
                  width: w,
                  child: _CapsuleStepsCard(
                    selectedDate: selectedDate,
                    wearableSnapshots: state.wearableSnapshots,
                    dailyLogs: state.dailyLogs,
                    stepGoal: state.config.dailyStepsTarget,
                  ),
                ),
                SizedBox(
                  width: w,
                  child: _HealthAlertsCard(
                    steps: todaySteps,
                    stepsGoal: state.config.dailyStepsTarget,
                    soyaGramsToday: soyaToday,
                    soyaCapG: state.config.soyaChunksMaxG,
                    readinessStatus: todayLog?.aiAction ?? 'OPTIMAL',
                    calTaken: todayCalTaken,
                    calTarget: state.effectiveCalorieTargetForDate(dateStr).truncate(),
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 14),

        // 2. 5 Lifetime KPI Cards
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _StatCard(label: 'TOTAL DAYS TRACKED', val: '${wp.trackedDays}'),
            _StatCard(label: 'STARTING WEIGHT', val: CalcEngine.formatWeightInUnit(wp.startingWeight ?? state.config.startWeightKg, state.config.weightUnit)),
            _StatCard(label: 'LATEST WEIGHT', val: CalcEngine.formatWeightInUnit(savedWeightKg, state.config.weightUnit)),
            _StatCard(label: 'WEIGHT CHANGED', val: CalcEngine.formatMetric(wp.netProgress, 'weight_delta')),
            _StatCard(label: 'WEEKLY TREND', val: CalcEngine.formatMetric(wp.weeklyTrendOls, 'weekly_trend')),
          ],
        ),
        const SizedBox(height: 14),

        // 2b. Connected Devices & Wearable Watch Sync Card
        const WatchSyncCard(),
        const SizedBox(height: 14),

        // 3. Independent Biometric & Load Unit Settings (3 Cards)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Independent Biometric & Load Unit Settings', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _SettingChoiceCard(
                      title: 'BODY WEIGH-IN UNIT',
                      leftLabel: 'Metric (kg)',
                      rightLabel: 'Imperial (lbs)',
                      isLeftSelected: state.config.weightUnit.toLowerCase() == 'kg',
                      onSelect: (isLeft) => controller.updateConfig(state.config.copyWith(weightUnit: isLeft ? 'kg' : 'lbs')),
                    ),
                    _SettingChoiceCard(
                      title: 'WORKOUT LIFTING UNIT',
                      leftLabel: 'Kilograms (kg)',
                      rightLabel: 'Pounds (lbs)',
                      isLeftSelected: state.config.liftingUnit.toUpperCase() == 'KG',
                      onSelect: (isLeft) => controller.updateConfig(state.config.copyWith(liftingUnit: isLeft ? 'KG' : 'LBS')),
                    ),
                    _SettingChoiceCard(
                      title: 'BIOLOGICAL SEX',
                      leftLabel: 'Male',
                      rightLabel: 'Female',
                      isLeftSelected: state.config.gender.toLowerCase() != 'female',
                      onSelect: (isLeft) => controller.updateConfig(state.config.copyWith(gender: isLeft ? 'male' : 'female')),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 4. Anthropometric Profile & Energy Expenditure
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text('Anthropometric Profile & Energy Expenditure', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    Chip(label: Text('BMR: ${bmrTdee.bmrKcal} kcal • TDEE: ${bmrTdee.tdeeKcal} kcal')),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: 145,
                      child: TextField(
                        controller: _weightCtrl,
                        onChanged: (_) => setState(() {}),
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(
                          labelText: isLbs ? 'Weight (lbs)' : 'Weight (kg)',
                          isDense: true,
                        ),
                      ),
                    ),
                    SizedBox(width: 130, child: TextField(controller: _heightCtrl, onChanged: (_) => setState(() {}), keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Height (cm)', isDense: true))),
                    SizedBox(width: 120, child: TextField(controller: _ageCtrl, onChanged: (_) => setState(() {}), keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Age (Years)', isDense: true))),
                    SizedBox(
                      width: 240,
                      child: DropdownButtonFormField<double>(
                        initialValue: actMult,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Activity Multiplier', isDense: true),
                        items: const [
                          DropdownMenuItem(value: 1.2, child: Text('Sedentary (1.20)')),
                          DropdownMenuItem(value: 1.375, child: Text('Lightly Active (1.375)')),
                          DropdownMenuItem(value: 1.55, child: Text('Moderately Active (1.55)')),
                          DropdownMenuItem(value: 1.725, child: Text('Very Active (1.725)')),
                        ],
                        onChanged: (v) => setState(() => _activityOverride = v ?? 1.55),
                      ),
                    ),
                    FilledButton.icon(
                      icon: const Icon(Icons.save, size: 16),
                      label: const Text('Save Weight & Targets'),
                      onPressed: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        final entered = double.tryParse(_weightCtrl.text);
                        final wKg = (entered != null && entered > 0)
                            ? CalcEngine.roundExact(isLbs ? entered * lbsToKg : entered, 2)
                            : null;
                        await controller.updateConfig(state.config.copyWith(
                          startWeightKg: (wp.trackedDays == 0 && wKg != null) ? wKg : state.config.startWeightKg,
                          heightCm: hCm,
                          ageYears: ageY,
                          activityMultiplier: actMult,
                        ));
                        if (wKg != null && wKg > 0) {
                          await controller.upsertDailyCheckIn(date: selectedDate, weightKg: wKg);
                        }
                        messenger.showSnackBar(const SnackBar(content: Text('Profile & TDEE settings saved')));
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 5. Interactive Science-Backed Caloric & Macro Strategies
        const Text('Science-Backed Caloric & Macro Strategies', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            final cols = constraints.maxWidth >= 900 ? 3 : 1;
            final w = (constraints.maxWidth - (12 * (cols - 1))) / cols;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                SizedBox(
                  width: w,
                  child: _StrategyCard(
                    strategy: bmrTdee.cutting,
                    color: AppColors.danger,
                    buttonLabel: 'Apply Cutting Target',
                    deltaChoices: const [-300.0, -400.0, -500.0],
                    selectedDelta: _cuttingDelta,
                    onSelectDelta: (d) => setState(() => _cuttingDelta = d),
                    onApply: () => _applyStrategy(context, bmrTdee.cutting),
                  ),
                ),
                SizedBox(
                  width: w,
                  child: _StrategyCard(
                    strategy: bmrTdee.maintenance,
                    color: AppColors.optimal,
                    buttonLabel: 'Apply Maintenance Target',
                    onApply: () => _applyStrategy(context, bmrTdee.maintenance),
                  ),
                ),
                SizedBox(
                  width: w,
                  child: _StrategyCard(
                    strategy: bmrTdee.leanBulk,
                    color: AppColors.primaryAccent,
                    buttonLabel: 'Apply Lean Bulk Target',
                    deltaChoices: const [200.0, 250.0, 300.0],
                    selectedDelta: _leanBulkDelta,
                    onSelectDelta: (d) => setState(() => _leanBulkDelta = d),
                    onApply: () => _applyStrategy(context, bmrTdee.leanBulk),
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 16),

        // 6. Health Trajectory Summary (3 Cards: BMI, Rate of Change Velocity, Metabolic Profile)
        const Text('Health Trajectory', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            final cols = constraints.maxWidth >= 900 ? 3 : 1;
            final w = (constraints.maxWidth - (12 * (cols - 1))) / cols;
            final goalDelta = CalcEngine.roundExact(activeWeightKg - state.config.targetWeightKg, 1);
            final protPerKg = activeWeightKg > 0
                ? CalcEngine.roundExact(state.config.proteinTargetG / activeWeightKg, 2)
                : 0.0;
            final targetVsTdee = state.config.kcalTarget.truncate() - bmrTdee.tdeeKcal;
            final targetSign = targetVsTdee > 0 ? '+' : '';

            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                // Card 1: Body Mass Index (BMI)
                SizedBox(
                  width: w,
                  child: _TrajectoryCard(
                    icon: Icons.monitor_weight_outlined,
                    title: 'Body Mass Index (BMI)',
                    badgeText: bmi.classification,
                    badgeColor: bmi.bmi >= 18.5 && bmi.bmi < 25.0 ? AppColors.optimal : AppColors.warning,
                    headline: '${bmi.bmi}',
                    lines: [
                      'Healthy Range (18.5–24.9): ${bmi.idealMinKg} – ${bmi.idealMaxKg} kg',
                      'Using ${CalcEngine.formatWeightInUnit(activeWeightKg, state.config.weightUnit)} at ${hCm.truncate()} cm',
                    ],
                  ),
                ),
                // Card 2: Rate of Change Velocity (kg/wk)
                SizedBox(
                  width: w,
                  child: _TrajectoryCard(
                    icon: Icons.speed,
                    title: 'Rate of Change Velocity',
                    badgeText: wp.weeklyTrendOls < -0.05
                        ? 'Fat Loss Phase'
                        : (wp.weeklyTrendOls > 0.05 ? 'Gain Phase' : 'Stable'),
                    badgeColor: wp.weeklyTrendOls <= 0 ? AppColors.optimal : AppColors.primaryAccent,
                    headline: CalcEngine.formatMetric(wp.weeklyTrendOls, 'weekly_trend'),
                    lines: [
                      '28-Day OLS Slope • Lifetime Avg: ${CalcEngine.formatMetric(wp.lifetimeAvgWeekly, 'weekly_trend')}',
                      'Goal Distance: ${goalDelta > 0 ? "+$goalDelta" : "$goalDelta"} kg to ${state.config.targetWeightKg.truncate()} kg target',
                    ],
                  ),
                ),
                // Card 3: Metabolic Profile
                SizedBox(
                  width: w,
                  child: _TrajectoryCard(
                    icon: Icons.bolt,
                    title: 'Metabolic Profile',
                    badgeText: 'Mifflin-St Jeor',
                    badgeColor: AppColors.primaryIndigo,
                    headline: '${bmrTdee.tdeeKcal} kcal TDEE',
                    lines: [
                      'Basal (BMR): ${bmrTdee.bmrKcal} kcal • Activity: ${actMult}x',
                      'Active Target: ${state.config.kcalTarget.truncate()} kcal ($targetSign$targetVsTdee kcal vs TDEE) • $protPerKg g/kg P',
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Future<void> _applyStrategy(BuildContext context, MacroStrategy s) async {
    final messenger = ScaffoldMessenger.of(context);
    final cur = ref.read(fitnessControllerProvider).config;
    await ref.read(fitnessControllerProvider.notifier).updateConfig(cur.copyWith(
          kcalTarget: s.caloriesKcal.toDouble(),
          proteinTargetG: s.proteinG.toDouble(),
          carbsTargetG: s.carbsG.toDouble(),
          fatTargetG: s.fatG.toDouble(),
        ));
    messenger.showSnackBar(SnackBar(content: Text('Applied ${s.name}: ${s.caloriesKcal} kcal')));
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String val;

  const _StatCard({required this.label, required this.val});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 195,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: context.sem.textSecondary)),
              const SizedBox(height: 6),
              Text(val, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingChoiceCard extends StatelessWidget {
  final String title;
  final String leftLabel;
  final String rightLabel;
  final bool isLeftSelected;
  final ValueChanged<bool> onSelect;

  const _SettingChoiceCard({
    required this.title,
    required this.leftLabel,
    required this.rightLabel,
    required this.isLeftSelected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 280,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: context.sem.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: AppPill(
                  label: leftLabel,
                  selected: isLeftSelected,
                  onTap: () => onSelect(true),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AppPill(
                  label: rightLabel,
                  selected: !isLeftSelected,
                  onTap: () => onSelect(false),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StrategyCard extends StatelessWidget {
  final MacroStrategy strategy;
  final Color color;
  final String buttonLabel;
  final List<double>? deltaChoices;
  final double? selectedDelta;
  final ValueChanged<double>? onSelectDelta;
  final VoidCallback onApply;

  const _StrategyCard({
    required this.strategy,
    required this.color,
    required this.buttonLabel,
    this.deltaChoices,
    this.selectedDelta,
    this.onSelectDelta,
    required this.onApply,
  });

  @override
  Widget build(BuildContext context) {
    final rateLabel = strategy.kcalDelta == 0
        ? '0 kg/wk (Maintain)'
        : '${CalcEngine.formatMetric(strategy.estimatedWeeklyChangeKg, 'weekly_trend')} est.';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(child: Text(strategy.name, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: color))),
                Text(rateLabel, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color)),
              ],
            ),
            const SizedBox(height: 6),
            Text('${strategy.caloriesKcal} kcal / day', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            if (deltaChoices != null && onSelectDelta != null) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final d in deltaChoices!)
                    AppPill(
                      label: '${d > 0 ? "+" : ""}${d.truncate()} kcal',
                      selected: selectedDelta == d,
                      activeColor: color,
                      onTap: () => onSelectDelta!(d),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Protein: ${strategy.proteinG}g', style: const TextStyle(fontWeight: FontWeight.w600)),
                Text('Carbs: ${strategy.carbsG}g', style: const TextStyle(fontWeight: FontWeight.w600)),
                Text('Fat: ${strategy.fatG}g', style: const TextStyle(fontWeight: FontWeight.w600)),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: color),
                onPressed: onApply,
                child: Text(buttonLabel),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrajectoryCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String badgeText;
  final Color badgeColor;
  final String headline;
  final List<String> lines;

  const _TrajectoryCard({
    required this.icon,
    required this.title,
    required this.badgeText,
    required this.badgeColor,
    required this.headline,
    required this.lines,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: badgeColor),
                const SizedBox(width: 8),
                Expanded(child: Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700))),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(badgeText, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: badgeColor)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(headline, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            for (final line in lines)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(line, style: Theme.of(context).textTheme.bodySmall),
              ),
          ],
        ),
      ),
    );
  }
}

class _CareMetricTile extends StatelessWidget {
  final double width;
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _CareMetricTile({
    required this.width,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Card(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
            child: Column(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: context.sem.badgeTint,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 22, color: iconColor),
                ),
                const SizedBox(height: 10),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: context.sem.textSecondary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DualTrendCard extends StatelessWidget {
  final List<DailyLogEntry> dailyLogs;
  final double kcalTarget;

  const _DualTrendCard({required this.dailyLogs, required this.kcalTarget});

  @override
  Widget build(BuildContext context) {
    final recent = dailyLogs.length > 7 ? dailyLogs.sublist(dailyLogs.length - 7) : dailyLogs;
    final spotsPink = <FlSpot>[];
    final spotsTeal = <FlSpot>[];
    if (recent.isEmpty) {
      for (int i = 0; i < 7; i++) {
        spotsPink.add(FlSpot(i.toDouble(), 75));
        spotsTeal.add(FlSpot(i.toDouble(), 60));
      }
    } else {
      for (int i = 0; i < recent.length; i++) {
        final d = recent[i];
        final calPct = d.calTaken != null && kcalTarget > 0
            ? ((d.calTaken! / kcalTarget) * 100.0).clamp(20.0, 140.0)
            : 80.0;
        final sleepPct = d.sleepHrs != null
            ? ((d.sleepHrs! / 8.0) * 100.0).clamp(20.0, 120.0)
            : 85.0;
        spotsPink.add(FlSpot(i.toDouble(), CalcEngine.roundExact(calPct, 0)));
        spotsTeal.add(FlSpot(i.toDouble(), CalcEngine.roundExact(sleepPct, 0)));
      }
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Intake vs Recovery (%)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            SizedBox(
              height: 140,
              child: LineChart(
                LineChartData(
                  minY: 0,
                  maxY: 150,
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: true,
                    getDrawingHorizontalLine: (_) => FlLine(color: context.sem.gridLine, strokeWidth: 0.7, dashArray: const [4, 4]),
                    getDrawingVerticalLine: (_) => FlLine(color: context.sem.gridLine, strokeWidth: 0.7, dashArray: const [4, 4]),
                  ),
                  borderData: FlBorderData(show: false),
                  titlesData: const FlTitlesData(
                    topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 30)),
                    bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      spots: spotsPink,
                      isCurved: true,
                      color: AppColors.coralPink,
                      barWidth: 2.5,
                      dotData: const FlDotData(show: true),
                    ),
                    LineChartBarData(
                      spots: spotsTeal,
                      isCurved: true,
                      color: AppColors.primaryAccent,
                      barWidth: 2.5,
                      dotData: const FlDotData(show: true),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.circle, size: 9, color: AppColors.coralPink),
                SizedBox(width: 5),
                Text('Calorie Intake %', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                SizedBox(width: 16),
                Icon(Icons.circle, size: 9, color: AppColors.primaryAccent),
                SizedBox(width: 5),
                Text('Sleep / Recovery %', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CapsuleStepsCard extends StatelessWidget {
  final DateTime selectedDate;
  final List<WearableDailySnapshot> wearableSnapshots;
  final List<DailyLogEntry> dailyLogs;
  final int stepGoal;

  const _CapsuleStepsCard({
    required this.selectedDate,
    required this.wearableSnapshots,
    required this.dailyLogs,
    required this.stepGoal,
  });

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('yyyy-MM-dd');
    final wMap = {for (final w in wearableSnapshots) w.logDate: w};
    final dMap = {for (final d in dailyLogs) d.logDate: d};
    final letters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final todayKey = fmt.format(selectedDate);
    final todaySteps = wMap[todayKey]?.steps ?? dMap[todayKey]?.steps ?? 0;

    final bars = <BarChartGroupData>[];
    final labels = <String>[];
    for (int i = 6; i >= 0; i--) {
      final dt = selectedDate.subtract(Duration(days: i));
      final key = fmt.format(dt);
      final st = (wMap[key]?.steps ?? dMap[key]?.steps ?? 0).toDouble();
      final idx = 6 - i;
      labels.add(letters[(dt.weekday - 1).clamp(0, 6)]);
      bars.add(
        BarChartGroupData(
          x: idx,
          barRods: [
            BarChartRodData(
              toY: st > 0 ? st : (stepGoal * 0.12),
              width: 16,
              color: idx == 6 ? AppColors.primaryIndigo : AppColors.primaryAccent.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(12),
            ),
          ],
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('7-Day Activity', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                Text('${NumberFormat('#,##0').format(todaySteps)} steps', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.primaryIndigo)),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 140,
              child: BarChart(
                BarChartData(
                  gridData: const FlGridData(show: false),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (val, _) {
                          final idx = val.toInt();
                          if (idx < 0 || idx >= labels.length) return const SizedBox.shrink();
                          return Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(labels[idx], style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: context.sem.textSecondary)),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: bars,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Daily Target: ${NumberFormat('#,##0').format(stepGoal)} steps',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _HealthAlertsCard extends StatelessWidget {
  final int steps;
  final int stepsGoal;
  final double soyaGramsToday;
  final double soyaCapG;
  final String readinessStatus;
  final int calTaken;
  final int calTarget;

  const _HealthAlertsCard({
    required this.steps,
    required this.stepsGoal,
    required this.soyaGramsToday,
    required this.soyaCapG,
    required this.readinessStatus,
    required this.calTaken,
    required this.calTarget,
  });

  @override
  Widget build(BuildContext context) {
    final goalReached = steps >= stepsGoal;
    final soyaOver = soyaGramsToday > soyaCapG;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.favorite, size: 16, color: AppColors.primaryIndigo),
                const SizedBox(width: 6),
                const Expanded(child: Text('Health & Fitness Alerts', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700))),
                Container(
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(color: AppColors.coralPink, shape: BoxShape.circle),
                  child: const Text('2', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _AlertRow(
              icon: soyaOver ? Icons.warning_amber_rounded : Icons.restaurant_outlined,
              color: soyaOver ? AppColors.coralPink : AppColors.primaryIndigo,
              title: soyaOver
                  ? 'Soya Chunks HIGH: ${soyaGramsToday.truncate()}g (Cap ${soyaCapG.truncate()}g)'
                  : 'Nutrition Balance: $calTaken / $calTarget kcal',
              subtitle: soyaOver ? 'Reduce dry soya portion below cap' : 'Daily energy target synced cleanly',
            ),
            const SizedBox(height: 10),
            _AlertRow(
              icon: goalReached ? Icons.emoji_events_outlined : Icons.directions_walk,
              color: goalReached ? AppColors.optimal : AppColors.primaryAccent,
              title: goalReached
                  ? 'You reached daily activity goal!'
                  : 'Readiness: $readinessStatus',
              subtitle: goalReached
                  ? '${NumberFormat('#,##0').format(steps)} steps completed'
                  : 'Steps today: ${NumberFormat('#,##0').format(steps)} / ${NumberFormat('#,##0').format(stepsGoal)}',
            ),
          ],
        ),
      ),
    );
  }
}

class _AlertRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;

  const _AlertRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: context.sem.subtleSurface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: Icon(icon, size: 18, color: Colors.white),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
