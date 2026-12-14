// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/engines/calc_engine.dart';
import '../../domain/engines/workout_engine.dart';
import '../../domain/models/domain_models.dart';
import '../../providers/app_providers.dart';

class WorkoutsHubModule extends ConsumerStatefulWidget {
  const WorkoutsHubModule({super.key});

  @override
  ConsumerState<WorkoutsHubModule> createState() => _WorkoutsHubModuleState();
}

class _WorkoutsHubModuleState extends ConsumerState<WorkoutsHubModule> {
  int _subTab = 0;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(fitnessControllerProvider);
    final selectedDate = ref.watch(selectedDateProvider);
    final startDate = DateTime.tryParse(state.config.programStartDate) ?? DateTime(2026, 12, 12);
    final dayNum = (selectedDate.difference(startDate).inDays + 1).clamp(1, 365);

    final days = List<WorkoutDayConfig>.from(state.workoutDays)..sort((a, b) => a.dayOrder.compareTo(b.dayOrder));
    final todayDay = days.isEmpty ? null : days[(dayNum - 1) % days.length];
    final todayExCount = todayDay == null
        ? 0
        : state.workoutExercises.where((e) => e.dayId == todayDay.dayId).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Sub-view selector bar
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text('WORKOUTS VIEW:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: context.sem.textSecondary)),
                      AppPill(
                        icon: Icons.fitness_center,
                        label: 'Workout Exercises',
                        count: todayExCount,
                        selected: _subTab == 0,
                        onTap: () => setState(() => _subTab = 0),
                      ),
                      AppPill(
                        icon: Icons.fact_check_outlined,
                        label: 'Daily Check-In',
                        count: 365,
                        selected: _subTab == 1,
                        onTap: () => setState(() => _subTab = 1),
                      ),
                      AppPill(
                        icon: Icons.checklist_rtl,
                        label: '365 Meal Log',
                        count: 365,
                        selected: _subTab == 2,
                        onTap: () => setState(() => _subTab = 2),
                      ),
                      AppPill(
                        icon: Icons.emoji_events_outlined,
                        label: 'Strength Hub',
                        count: state.strengthBenchmarks.length,
                        selected: _subTab == 3,
                        onTap: () => setState(() => _subTab = 3),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppColors.primaryIndigo.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Active Day: Day $dayNum',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.primaryIndigo),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        if (_subTab == 0) _WorkoutExercisesView(dayNum: dayNum, selectedDate: selectedDate),
        if (_subTab == 1) _DailyCheckIn365View(dayNum: dayNum, selectedDate: selectedDate),
        if (_subTab == 2) _MealLog365View(dayNum: dayNum, selectedDate: selectedDate),
        if (_subTab == 3) const _StrengthHubSubView(),
      ],
    );
  }
}

class _WorkoutExercisesView extends ConsumerStatefulWidget {
  final int dayNum;
  final DateTime selectedDate;

  const _WorkoutExercisesView({required this.dayNum, required this.selectedDate});

  @override
  ConsumerState<_WorkoutExercisesView> createState() => _WorkoutExercisesViewState();
}

class _WorkoutExercisesViewState extends ConsumerState<_WorkoutExercisesView> {
  final _searchCtrl = TextEditingController();
  // Default strictly to 'Today' so only that day's workout is shown!
  String _splitFilter = 'Today';
  String? _overrideDayId;

  final _wtCtrl = TextEditingController();
  final _stepsCtrl = TextEditingController();
  final _sleepCtrl = TextEditingController();
  final _waterCtrl = TextEditingController();
  final _soreCtrl = TextEditingController();
  final _rhrCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    _wtCtrl.dispose();
    _stepsCtrl.dispose();
    _sleepCtrl.dispose();
    _waterCtrl.dispose();
    _soreCtrl.dispose();
    _rhrCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(fitnessControllerProvider);
    final controller = ref.read(fitnessControllerProvider.notifier);
    final dateStr = DateFormat('yyyy-MM-dd').format(widget.selectedDate);

    final todayMeals = state.nutritionLogs.where((m) => m.logDate == dateStr).toList();
    final calTaken = CalcEngine.roundExact(todayMeals.fold(0.0, (s, e) => s + e.caloriesKcal), 0);
    final protTaken = CalcEngine.roundExact(todayMeals.fold(0.0, (s, e) => s + e.proteinG), 1);
    final carbTaken = CalcEngine.roundExact(todayMeals.fold(0.0, (s, e) => s + e.carbsG), 1);
    final fatTaken = CalcEngine.roundExact(todayMeals.fold(0.0, (s, e) => s + e.fatG), 1);

    final chkMatches = state.mealChecklist.where((m) => m.dayNumber == widget.dayNum);
    final chk = chkMatches.isEmpty ? MealChecklistRow(dayNumber: widget.dayNum) : chkMatches.first;
    final checkedCount = [chk.preWorkout, chk.breakfast, chk.lunch, chk.snack, chk.dinner].where((x) => x).length;

    final days = List<WorkoutDayConfig>.from(state.workoutDays)..sort((a, b) => a.dayOrder.compareTo(b.dayOrder));
    final activeSplit = days.isNotEmpty ? days.first.templateId : 'PPL';
    final scheduledDay = days.isEmpty ? null : days[(widget.dayNum - 1) % days.length];
    final selectedDay = (_overrideDayId != null && days.any((d) => d.dayId == _overrideDayId))
        ? days.firstWhere((d) => d.dayId == _overrideDayId)
        : scheduledDay;

    final trainingDays = days.where((d) => d.dayType == 'TRAINING').toList();
    final validFilters = <String>{
      'Today',
      'All',
      if (activeSplit == 'PPL') ...const ['Push', 'Pull', 'Legs'],
      for (final d in trainingDays) d.dayId,
    };
    final effectiveFilter = validFilters.contains(_splitFilter) ? _splitFilter : 'Today';

    final liftUnit = state.config.liftingUnit;
    final q = _searchCtrl.text.trim().toLowerCase();

    final visibleExercises = state.workoutExercises.where((ex) {
      final exDayMatches = days.where((d) => d.dayId == ex.dayId);
      final dayObj = exDayMatches.isEmpty ? null : exDayMatches.first;
      final dayLabel = (dayObj?.dayLabel ?? '').toLowerCase();

      if (effectiveFilter == 'Today' && selectedDay != null && ex.dayId != selectedDay.dayId) {
        return false;
      } else if (effectiveFilter == 'Push' && !dayLabel.contains('push')) {
        return false;
      } else if (effectiveFilter == 'Pull' && !dayLabel.contains('pull')) {
        return false;
      } else if (effectiveFilter == 'Legs' && !dayLabel.contains('leg')) {
        return false;
      } else if (effectiveFilter.startsWith('DAY_') && ex.dayId != effectiveFilter) {
        return false;
      }

      if (q.isNotEmpty && !ex.exerciseName.toLowerCase().contains(q) && !ex.primaryMuscle.toLowerCase().contains(q)) {
        return false;
      }
      return true;
    }).toList();

    final todayWearable = state.wearableForDate(dateStr);
    final dailyMatches = state.dailyLogs.where((d) => d.logDate == dateStr);
    final dailySteps = todayWearable?.steps ?? (dailyMatches.isEmpty ? null : dailyMatches.first.steps);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Daily Nutrition Rings Strip
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Text('Daily Nutrition Rings', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.primaryIndigo.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text('Day ${widget.dayNum}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.primaryIndigo)),
                        ),
                      ],
                    ),
                    TextButton.icon(
                      icon: const Icon(Icons.open_in_new, size: 15),
                      label: const Text('Open Macro Builder'),
                      onPressed: () => ref.read(activeModuleProvider.notifier).state = 2,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final cols = constraints.maxWidth >= 780 ? 4 : (constraints.maxWidth >= 420 ? 2 : 1);
                    final w = (constraints.maxWidth - (10 * (cols - 1))) / cols;
                    return Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        SizedBox(width: w, child: _RingCard(label: 'CALORIES', taken: calTaken, target: state.config.kcalTarget, unit: 'kcal', color: AppColors.danger)),
                        SizedBox(width: w, child: _RingCard(label: 'PROTEIN', taken: protTaken, target: state.config.proteinTargetG, unit: 'g', color: AppColors.primaryIndigo)),
                        SizedBox(width: w, child: _RingCard(label: 'CARBS', taken: carbTaken, target: state.config.carbsTargetG, unit: 'g', color: AppColors.primaryAccent)),
                        SizedBox(width: w, child: _RingCard(label: 'FATS', taken: fatTaken, target: state.config.fatTargetG, unit: 'g', color: AppColors.warning)),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 2. Day N Daily Vitals & Meals inline bar (proper field widths!)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text('Day ${widget.dayNum} Daily Vitals & Meals ($dateStr)', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.optimal.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text('$checkedCount/5 meals eaten', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.optimal)),
                    ),
                    if (dailySteps != null && dailySteps > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.primaryAccent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${NumberFormat('#,##0').format(dailySteps)} steps',
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.primaryAccent),
                        ),
                      ),
                    AppPill(
                      icon: Icons.done_all,
                      label: 'Check All Meals',
                      selected: checkedCount == 5,
                      activeColor: AppColors.optimal,
                      onTap: () => controller.toggleMealChecklist(
                        widget.dayNum,
                        preWorkout: true,
                        breakfast: true,
                        lunch: true,
                        snack: true,
                        dinner: true,
                      ),
                    ),
                    FilledButton.icon(
                      icon: const Icon(Icons.save_outlined, size: 15),
                      label: const Text('Save Vitals'),
                      onPressed: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        await controller.upsertDailyCheckIn(
                          date: widget.selectedDate,
                          weightKg: double.tryParse(_wtCtrl.text),
                          steps: int.tryParse(_stepsCtrl.text),
                          sleepHrs: double.tryParse(_sleepCtrl.text),
                          waterL: double.tryParse(_waterCtrl.text),
                          soreness: int.tryParse(_soreCtrl.text),
                          restingHr: int.tryParse(_rhrCtrl.text),
                        );
                        messenger.showSnackBar(const SnackBar(content: Text('Daily Vitals Saved')));
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    SizedBox(width: 122, child: TextField(controller: _wtCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Weight (kg)', isDense: true))),
                    SizedBox(width: 112, child: TextField(controller: _stepsCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Steps', isDense: true))),
                    SizedBox(width: 118, child: TextField(controller: _sleepCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Sleep (hrs)', isDense: true))),
                    SizedBox(width: 115, child: TextField(controller: _waterCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Water (L)', isDense: true))),
                    SizedBox(width: 122, child: TextField(controller: _soreCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Sore (1-10)', isDense: true))),
                    SizedBox(width: 122, child: TextField(controller: _rhrCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'RHR (bpm)', isDense: true))),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    AppPill(label: 'Pre-Workout', selected: chk.preWorkout, activeColor: AppColors.optimal, onTap: () => controller.toggleMealChecklist(widget.dayNum, preWorkout: !chk.preWorkout)),
                    AppPill(label: 'Breakfast', selected: chk.breakfast, activeColor: AppColors.optimal, onTap: () => controller.toggleMealChecklist(widget.dayNum, breakfast: !chk.breakfast)),
                    AppPill(label: 'Lunch', selected: chk.lunch, activeColor: AppColors.optimal, onTap: () => controller.toggleMealChecklist(widget.dayNum, lunch: !chk.lunch)),
                    AppPill(label: 'Snack', selected: chk.snack, activeColor: AppColors.optimal, onTap: () => controller.toggleMealChecklist(widget.dayNum, snack: !chk.snack)),
                    AppPill(label: 'Dinner', selected: chk.dinner, activeColor: AppColors.optimal, onTap: () => controller.toggleMealChecklist(widget.dayNum, dinner: !chk.dinner)),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 3. Today's Workout Header + Day Customizer + Filter Bar
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: 220,
                      child: TextField(
                        controller: _searchCtrl,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          hintText: 'Search exercises...',
                          prefixIcon: Icon(Icons.search, size: 18),
                          isDense: true,
                        ),
                      ),
                    ),
                    AppPill(
                      label: selectedDay != null ? 'Today: ${selectedDay.dayLabel}' : 'Today',
                      selected: effectiveFilter == 'Today',
                      onTap: () => setState(() => _splitFilter = 'Today'),
                    ),
                    AppPill(label: 'All ($activeSplit)', selected: effectiveFilter == 'All', onTap: () => setState(() => _splitFilter = 'All')),
                    if (activeSplit == 'PPL') ...[
                      AppPill(label: 'Push', selected: effectiveFilter == 'Push', onTap: () => setState(() => _splitFilter = 'Push')),
                      AppPill(label: 'Pull', selected: effectiveFilter == 'Pull', onTap: () => setState(() => _splitFilter = 'Pull')),
                      AppPill(label: 'Legs', selected: effectiveFilter == 'Legs', onTap: () => setState(() => _splitFilter = 'Legs')),
                    ] else
                      for (final d in trainingDays)
                        AppPill(
                          label: 'D${d.dayOrder}: ${d.dayLabel}',
                          selected: effectiveFilter == d.dayId,
                          onTap: () => setState(() => _splitFilter = d.dayId),
                        ),
                    if (days.isNotEmpty)
                      SizedBox(
                        width: 220,
                        child: DropdownButtonFormField<String>(
                          key: ValueKey('switch_day_${activeSplit}_${selectedDay?.dayId}_${selectedDay?.dayLabel}'),
                          initialValue: selectedDay?.dayId,
                          isExpanded: true,
                          decoration: const InputDecoration(labelText: 'Switch Day Routine', isDense: true),
                          items: days
                              .map((d) => DropdownMenuItem(value: d.dayId, child: Text('D${d.dayOrder}: ${d.dayLabel} (${d.dayType})')))
                              .toList(),
                          onChanged: (v) => setState(() {
                            _overrideDayId = v;
                            _splitFilter = 'Today';
                          }),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (selectedDay != null)
                      FilledButton.icon(
                        icon: const Icon(Icons.add, size: 16),
                        label: Text('Add Exercise to ${selectedDay.dayLabel.split(' ').first}'),
                        onPressed: () => _openExerciseEditor(context, ref, state, selectedDay.dayId, null),
                      ),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.tune, size: 15),
                      label: const Text('Edit Full Split Plan'),
                      onPressed: () => ref.read(activeModuleProvider.notifier).state = 1,
                    ),
                    AppPill(
                      icon: Icons.skip_next,
                      label: 'Skip & Move to Tomorrow',
                      selected: false,
                      onTap: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        await controller.skipWorkoutDay(widget.selectedDate);
                        ref.read(selectedDateProvider.notifier).state = widget.selectedDate.add(const Duration(days: 1));
                        setState(() => _overrideDayId = null);
                        messenger.showSnackBar(const SnackBar(content: Text('Marked today Rest and moved workout to tomorrow')));
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 4. Today's Customizable Exercise Cards (or Rest/Recovery Banner)
        if (selectedDay != null && selectedDay.dayType != 'TRAINING' && _splitFilter == 'Today')
          Card(
            color: AppColors.optimal.withValues(alpha: 0.08),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  const Icon(Icons.self_improvement, size: 32, color: AppColors.optimal),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${selectedDay.dayLabel} (${selectedDay.dayType})', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 4),
                        const Text('Scheduled recovery day. Use "Switch Day Routine" above if you want to train another split day, or add an optional exercise.'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          )
        else if (visibleExercises.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Wrap(
                spacing: 12,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text('No exercises configured for this view yet.'),
                  if (selectedDay != null)
                    FilledButton.icon(
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('Add First Exercise'),
                      onPressed: () => _openExerciseEditor(context, ref, state, selectedDay.dayId, null),
                    ),
                ],
              ),
            ),
          )
        else
          for (final ex in visibleExercises)
            _PrototypeExerciseCard(
              exercise: ex,
              dayLabel: days.where((d) => d.dayId == ex.dayId).isEmpty
                  ? 'Workout'
                  : days.firstWhere((d) => d.dayId == ex.dayId).dayLabel,
              liftUnit: liftUnit,
              logDate: widget.selectedDate,
              loggedHistory: state.workoutLogs.where((l) => l.exerciseName == ex.exerciseName).toList(),
              onEditExercise: () => _openExerciseEditor(context, ref, state, ex.dayId, ex),
              onDeleteExercise: () {
                final next = state.workoutExercises.where((e) => e.exerciseId != ex.exerciseId).toList();
                controller.saveWorkoutPlan(state.workoutDays, next);
              },
            ),
      ],
    );
  }

  Future<void> _openExerciseEditor(
    BuildContext context,
    WidgetRef ref,
    FitnessState state,
    String dayId,
    WorkoutExerciseConfig? existing,
  ) async {
    final nameCtrl = TextEditingController(text: existing?.exerciseName ?? '');
    final setsCtrl = TextEditingController(text: (existing?.targetSets ?? 3).toString());
    final repsCtrl = TextEditingController(text: existing?.targetReps ?? '8-12');
    final loadCtrl = TextEditingController(text: (existing?.targetLoadLbs ?? 100.0).toString());
    String primary = existing?.primaryMuscle ?? 'Chest';
    String? secondary = existing?.secondaryMuscle;
    String intType = existing?.intensityType ?? 'RPE';
    final intValCtrl = TextEditingController(text: (existing?.intensityTarget ?? 8.5).toString());

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(existing == null ? 'Add Exercise to Workout' : 'Customize Exercise'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Exercise Name')),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: primary,
                  decoration: const InputDecoration(labelText: 'Primary Muscle'),
                  items: muscleGroupsList.map((m) => DropdownMenuItem(value: m, child: Text(m))).toList(),
                  onChanged: (v) => setLocal(() => primary = v ?? 'Chest'),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String?>(
                  initialValue: secondary,
                  decoration: const InputDecoration(labelText: 'Secondary Muscle'),
                  items: [
                    const DropdownMenuItem<String?>(value: null, child: Text('None')),
                    ...muscleGroupsList.map((m) => DropdownMenuItem<String?>(value: m, child: Text(m))),
                  ],
                  onChanged: (v) => setLocal(() => secondary = v),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: TextField(controller: setsCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Sets'))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: repsCtrl, decoration: const InputDecoration(labelText: 'Reps (e.g. 6-8)'))),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: TextField(controller: loadCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Target Load (LBS)'))),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: intType,
                        decoration: const InputDecoration(labelText: 'Type'),
                        items: const ['RPE', 'RIR', 'PCT_1RM'].map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                        onChanged: (v) => setLocal(() => intType = v ?? 'RPE'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: intValCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Target'))),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
          ],
        ),
      ),
    );

    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      final ex = WorkoutExerciseConfig(
        exerciseId: existing?.exerciseId ?? 'EX_${DateTime.now().microsecondsSinceEpoch}',
        dayId: dayId,
        exerciseOrder: existing?.exerciseOrder ?? (state.workoutExercises.where((e) => e.dayId == dayId).length + 1),
        exerciseName: nameCtrl.text.trim(),
        primaryMuscle: primary,
        secondaryMuscle: secondary,
        targetSets: int.tryParse(setsCtrl.text) ?? 3,
        targetReps: repsCtrl.text.trim().isEmpty ? '8-12' : repsCtrl.text.trim(),
        targetLoadLbs: double.tryParse(loadCtrl.text) ?? 0.0,
        intensityType: intType,
        intensityTarget: double.tryParse(intValCtrl.text) ?? 8.5,
      );
      final next = existing == null
          ? [...state.workoutExercises, ex]
          : [for (final item in state.workoutExercises) item.exerciseId == existing.exerciseId ? ex : item];
      await ref.read(fitnessControllerProvider.notifier).saveWorkoutPlan(state.workoutDays, next);
    }
  }
}

class _RingCard extends StatelessWidget {
  final String label;
  final double taken;
  final double target;
  final String unit;
  final Color color;

  const _RingCard({required this.label, required this.taken, required this.target, required this.unit, required this.color});

  @override
  Widget build(BuildContext context) {
    final pct = target > 0 ? (taken / target).clamp(0.0, 1.0) : 0.0;
    final left = (target - taken).clamp(0.0, target);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 38,
            height: 38,
            child: CircularProgressIndicator(value: pct, strokeWidth: 4.5, color: color, backgroundColor: color.withValues(alpha: 0.14)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: color)),
                Text('${taken.truncate()} / ${target.truncate()} $unit', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                Text('${left.truncate()} $unit left', style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PrototypeExerciseCard extends ConsumerWidget {
  final WorkoutExerciseConfig exercise;
  final String dayLabel;
  final String liftUnit;
  final DateTime logDate;
  final List<WorkoutSessionLog> loggedHistory;
  final VoidCallback onEditExercise;
  final VoidCallback onDeleteExercise;

  const _PrototypeExerciseCard({
    required this.exercise,
    required this.dayLabel,
    required this.liftUnit,
    required this.logDate,
    required this.loggedHistory,
    required this.onEditExercise,
    required this.onDeleteExercise,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dateStr = DateFormat('yyyy-MM-dd').format(logDate);
    final todayList = loggedHistory.where((l) => l.logDate == dateStr);
    final todayLog = todayList.isEmpty ? null : todayList.first;
    final prevList = loggedHistory.where((l) => l.logDate.compareTo(dateStr) < 0);
    final prevLog = prevList.isEmpty ? null : prevList.first;
    final coach = todayLog?.coachCommand ?? prevLog?.coachCommand ?? 'MAINTAIN 🛑';
    final isUp = coach.contains('UP');

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.primaryIndigo.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(dayLabel, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.primaryIndigo)),
                ),
                Text(exercise.exerciseName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                IconButton(tooltip: 'Customize Exercise', icon: const Icon(Icons.edit_note, size: 20), onPressed: onEditExercise),
                IconButton(tooltip: 'Remove from Day', icon: const Icon(Icons.delete_outline, size: 19), onPressed: onDeleteExercise),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: (isUp ? AppColors.optimal : AppColors.danger).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(coach, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: isUp ? AppColors.optimal : AppColors.danger)),
                ),
                FilledButton.icon(
                  icon: const Icon(Icons.edit, size: 14),
                  label: Text('Log Sets (${liftUnit.toLowerCase()})'),
                  onPressed: () => _openLogSetsDialog(context, ref, todayLog),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Target: ${exercise.targetSets} sets x ${exercise.targetReps} reps • ${exercise.primaryMuscle} • ${exercise.intensityType} ${exercise.intensityTarget} • Previous e1RM: ${prevLog != null ? "${prevLog.estimated1RmKg} kg" : "-"}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                for (int s = 1; s <= 4; s++)
                  Expanded(
                    child: Container(
                      margin: EdgeInsets.only(right: s < 4 ? 8 : 0),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Theme.of(context).scaffoldBackgroundColor,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: context.sem.border),
                      ),
                      child: Builder(builder: (_) {
                        final matched = (todayLog?.sets ?? []).where((x) => x.setNumber == s);
                        final setItem = matched.isEmpty ? null : matched.first;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Set $s', style: Theme.of(context).textTheme.bodySmall),
                            const SizedBox(height: 2),
                            Text(
                              setItem != null ? '${setItem.weight} ${setItem.unit} x ${setItem.reps}' : 'Not logged',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: setItem != null ? FontWeight.w700 : FontWeight.w400,
                                fontStyle: setItem != null ? FontStyle.normal : FontStyle.italic,
                              ),
                            ),
                          ],
                        );
                      }),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openLogSetsDialog(BuildContext context, WidgetRef ref, WorkoutSessionLog? existing) async {
    final wCtrls = List.generate(4, (i) {
      final s = (existing?.sets ?? []).where((x) => x.setNumber == i + 1);
      return TextEditingController(text: s.isEmpty ? (exercise.targetLoadLbs > 0 ? exercise.targetLoadLbs.toString() : '') : s.first.weight.toString());
    });
    final rCtrls = List.generate(4, (i) {
      final s = (existing?.sets ?? []).where((x) => x.setNumber == i + 1);
      return TextEditingController(text: s.isEmpty ? '' : s.first.reps.toString());
    });

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Log Sets • ${exercise.exerciseName}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (int i = 0; i < 4; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      SizedBox(width: 48, child: Text('Set ${i + 1}')),
                      Expanded(child: TextField(controller: wCtrls[i], keyboardType: TextInputType.number, decoration: InputDecoration(labelText: 'Wt ($liftUnit)', isDense: true))),
                      const SizedBox(width: 8),
                      Expanded(child: TextField(controller: rCtrls[i], keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Reps', isDense: true))),
                    ],
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save Sets')),
        ],
      ),
    );

    if (ok == true) {
      final sets = <WorkoutSetInput>[];
      for (int i = 0; i < 4; i++) {
        final w = double.tryParse(wCtrls[i].text) ?? 0.0;
        final r = int.tryParse(rCtrls[i].text) ?? 0;
        if (w > 0 && r > 0) {
          sets.add(WorkoutSetInput(setNumber: i + 1, weight: w, reps: r, unit: liftUnit));
        }
      }
      if (sets.isNotEmpty) {
        await ref.read(fitnessControllerProvider.notifier).logWorkoutSets(
              date: logDate,
              dayLabel: 'Day ${exercise.dayId}',
              splitName: dayLabel,
              exerciseName: exercise.exerciseName,
              targetSets: exercise.targetSets,
              targetReps: exercise.targetReps,
              sets: sets,
            );
      }
    }
  }
}

class _DailyCheckIn365View extends ConsumerStatefulWidget {
  final int dayNum;
  final DateTime selectedDate;

  const _DailyCheckIn365View({required this.dayNum, required this.selectedDate});

  @override
  ConsumerState<_DailyCheckIn365View> createState() => _DailyCheckIn365ViewState();
}

class _DailyCheckIn365ViewState extends ConsumerState<_DailyCheckIn365View> {
  final _searchCtrl = TextEditingController();
  int _page = 0;
  final int _pageSize = 25;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(fitnessControllerProvider);
    final dateStr = DateFormat('yyyy-MM-dd').format(widget.selectedDate);
    final match = state.dailyLogs.where((d) => d.dayNumber == widget.dayNum);
    final cur = match.isEmpty ? DailyLogEntry(dayNumber: widget.dayNum, logDate: dateStr) : match.first;

    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = state.dailyLogs.where((d) {
      if (q.isEmpty) return true;
      return 'day ${d.dayNumber}'.contains(q) || d.logDate.contains(q) || (d.workoutStatus ?? '').toLowerCase().contains(q);
    }).toList();
    final totalPages = (filtered.length / _pageSize).ceil().clamp(1, 999);
    final safePage = _page.clamp(0, totalPages - 1);
    final pageRows = filtered.skip(safePage * _pageSize).take(_pageSize).toList();

    return Column(
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Chip(label: Text('Day ${cur.dayNumber}')),
                    const SizedBox(width: 8),
                    Expanded(child: Text('Daily Check-In Detail • ${cur.logDate}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
                    FilledButton.icon(
                      icon: const Icon(Icons.edit, size: 16),
                      label: Text('Edit Day ${cur.dayNumber}'),
                      onPressed: () => ref.read(activeModuleProvider.notifier).state = 5,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text('ACTIVITY & PHYSICAL VITALS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: context.sem.textSecondary)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _DetailBox(label: 'Weight (kg)', val: cur.weightKg?.toString() ?? '-'),
                    _DetailBox(label: 'Steps', val: cur.steps?.toString() ?? '-'),
                    _DetailBox(label: 'Sleep (hrs)', val: cur.sleepHrs?.toString() ?? '-'),
                    _DetailBox(label: 'Water (L)', val: cur.waterL?.toString() ?? '-'),
                    _DetailBox(label: 'Soreness (1-10)', val: cur.soreness?.toString() ?? '-'),
                    _DetailBox(label: 'Resting HR', val: cur.restingHr?.toString() ?? '-'),
                  ],
                ),
                const SizedBox(height: 12),
                Text('NUTRITION & CALORIC BALANCE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: context.sem.textSecondary)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _DetailBox(label: 'Protein Target', val: '${(cur.proteinTargetG ?? state.config.proteinTargetG).truncate()}g'),
                    _DetailBox(label: 'Protein Taken', val: cur.proteinTakenG != null ? '${cur.proteinTakenG}g' : '-'),
                    _DetailBox(label: 'Cal. Target', val: '${(cur.calTarget ?? state.config.kcalTarget).truncate()} kcal'),
                    _DetailBox(label: 'Cal. Taken', val: cur.calTaken != null ? '${cur.calTaken!.truncate()} kcal' : '-'),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text('Daily Check-In Overview (${filtered.length} Days)', style: const TextStyle(fontWeight: FontWeight.w700))),
                    SizedBox(
                      width: 200,
                      child: TextField(
                        controller: _searchCtrl,
                        onChanged: (_) => setState(() => _page = 0),
                        decoration: const InputDecoration(hintText: 'Search daily logs...', isDense: true, prefixIcon: Icon(Icons.search, size: 16)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(icon: const Icon(Icons.chevron_left), onPressed: safePage > 0 ? () => setState(() => _page = safePage - 1) : null),
                    Text('${safePage + 1}/$totalPages'),
                    IconButton(icon: const Icon(Icons.chevron_right), onPressed: safePage < totalPages - 1 ? () => setState(() => _page = safePage + 1) : null),
                  ],
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    columns: const [
                      DataColumn(label: Text('DAY')),
                      DataColumn(label: Text('DATE')),
                      DataColumn(label: Text('WEIGHT')),
                      DataColumn(label: Text('STEPS')),
                      DataColumn(label: Text('WORKOUT')),
                      DataColumn(label: Text('PROTEIN')),
                      DataColumn(label: Text('CALORIES')),
                      DataColumn(label: Text('SLEEP')),
                      DataColumn(label: Text('READINESS')),
                    ],
                    rows: [
                      for (final r in pageRows)
                        DataRow(cells: [
                          DataCell(Text('Day ${r.dayNumber}')),
                          DataCell(Text(r.logDate)),
                          DataCell(Text(r.weightKg?.toString() ?? '-')),
                          DataCell(Text(r.steps?.toString() ?? '-')),
                          DataCell(Text(r.workoutStatus ?? '-')),
                          DataCell(Text(r.proteinTakenG?.toString() ?? '-')),
                          DataCell(Text(r.calTaken?.truncate().toString() ?? '-')),
                          DataCell(Text(r.sleepHrs?.toString() ?? '-')),
                          DataCell(Text(r.aiAction ?? '-')),
                        ]),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _DetailBox extends StatelessWidget {
  final String label;
  final String val;

  const _DetailBox({required this.label, required this.val});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 145,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: context.sem.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 2),
          Text(val, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _MealLog365View extends ConsumerStatefulWidget {
  final int dayNum;
  final DateTime selectedDate;

  const _MealLog365View({required this.dayNum, required this.selectedDate});

  @override
  ConsumerState<_MealLog365View> createState() => _MealLog365ViewState();
}

class _MealLog365ViewState extends ConsumerState<_MealLog365View> {
  int _page = 0;
  final int _pageSize = 25;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(fitnessControllerProvider);
    final controller = ref.read(fitnessControllerProvider.notifier);

    const totalDays = 365;
    final totalPages = (totalDays / _pageSize).ceil();
    final safePage = _page.clamp(0, totalPages - 1);
    final startDay = safePage * _pageSize + 1;
    final endDay = (startDay + _pageSize - 1).clamp(1, totalDays);

    final chkMap = {for (final c in state.mealChecklist) c.dayNumber: c};
    final dlMap = {for (final d in state.dailyLogs) d.dayNumber: d};

    return Column(
      children: [
        Card(
          color: AppColors.optimal.withValues(alpha: 0.08),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Icon(Icons.check_circle, color: AppColors.optimal),
                Text('365 Meal Log • Macro Builder Synchronized (Day ${widget.dayNum})', style: const TextStyle(fontWeight: FontWeight.w700)),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: AppColors.optimal),
                  onPressed: () => controller.autoFillMealChecklist(widget.dayNum, widget.selectedDate),
                  child: Text('Auto-fill Day ${widget.dayNum}'),
                ),
                OutlinedButton(
                  onPressed: () => ref.read(activeModuleProvider.notifier).state = 2,
                  child: const Text('Open Macro Builder'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    const Expanded(child: Text('365 Meal Log (365 Days)', style: TextStyle(fontWeight: FontWeight.w700))),
                    Text('Page ${safePage + 1} of $totalPages'),
                    IconButton(icon: const Icon(Icons.chevron_left), onPressed: safePage > 0 ? () => setState(() => _page = safePage - 1) : null),
                    IconButton(icon: const Icon(Icons.chevron_right), onPressed: safePage < totalPages - 1 ? () => setState(() => _page = safePage + 1) : null),
                  ],
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    columns: const [
                      DataColumn(label: Text('DAY')),
                      DataColumn(label: Text('PRE-WORKOUT')),
                      DataColumn(label: Text('BREAKFAST')),
                      DataColumn(label: Text('LUNCH')),
                      DataColumn(label: Text('SNACK')),
                      DataColumn(label: Text('DINNER')),
                      DataColumn(label: Text('PROTEIN')),
                      DataColumn(label: Text('CALORIES')),
                    ],
                    rows: [
                      for (int d = startDay; d <= endDay; d++)
                        () {
                          final row = chkMap[d] ?? MealChecklistRow(dayNumber: d);
                          final dl = dlMap[d];
                          return DataRow(
                            selected: d == widget.dayNum,
                            cells: [
                              DataCell(Text('Day $d${d == widget.dayNum ? " (Active)" : ""}')),
                              DataCell(_YnBtn(val: row.preWorkout, onTap: () => controller.toggleMealChecklist(d, preWorkout: !row.preWorkout))),
                              DataCell(_YnBtn(val: row.breakfast, onTap: () => controller.toggleMealChecklist(d, breakfast: !row.breakfast))),
                              DataCell(_YnBtn(val: row.lunch, onTap: () => controller.toggleMealChecklist(d, lunch: !row.lunch))),
                              DataCell(_YnBtn(val: row.snack, onTap: () => controller.toggleMealChecklist(d, snack: !row.snack))),
                              DataCell(_YnBtn(val: row.dinner, onTap: () => controller.toggleMealChecklist(d, dinner: !row.dinner))),
                              DataCell(Text('${dl?.proteinTakenG ?? 0} g')),
                              DataCell(Text('${dl?.calTaken?.truncate() ?? 0} kcal')),
                            ],
                          );
                        }(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _YnBtn extends StatelessWidget {
  final bool val;
  final VoidCallback onTap;

  const _YnBtn({required this.val, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: val ? context.sem.optimal.withValues(alpha: 0.16) : context.sem.subtleSurface,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: val ? context.sem.optimal : context.sem.border),
        ),
        child: Text(val ? 'Y' : 'N', style: TextStyle(fontWeight: FontWeight.w700, color: val ? context.sem.optimal : context.sem.textSecondary)),
      ),
    );
  }
}

class _StrengthHubSubView extends ConsumerWidget {
  const _StrengthHubSubView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(fitnessControllerProvider);
    final sessions = state.workoutLogs.map((w) => w.logDate).toSet().length;
    final tonnage = CalcEngine.roundExact(state.workoutLogs.fold(0.0, (s, w) => s + w.totalTonnageKg), 1);
    final peak1rm = state.workoutLogs.isEmpty
        ? 0.0
        : state.workoutLogs.map((w) => w.estimated1RmKg).reduce((a, b) => a > b ? a : b);

    return Column(
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _DetailBox(label: 'Sessions Active', val: '$sessions Days'),
            _DetailBox(label: 'Lifetime Tonnage', val: '$tonnage kg'),
            _DetailBox(label: 'Peak Est. 1RM', val: '$peak1rm kg'),
            _DetailBox(label: 'Milestones', val: '${state.strengthBenchmarks.length}'),
          ],
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('View full 13-Milestone Strength Benchmarks Table', style: TextStyle(fontWeight: FontWeight.w600)),
                FilledButton(
                  onPressed: () => ref.read(activeModuleProvider.notifier).state = 7,
                  child: const Text('Open Personal Records'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
