import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/engines/calc_engine.dart';
import '../../domain/engines/workout_engine.dart';
import '../../domain/models/domain_models.dart';
import '../../providers/app_providers.dart';

class WorkoutsScreen extends ConsumerStatefulWidget {
  const WorkoutsScreen({super.key});

  @override
  ConsumerState<WorkoutsScreen> createState() => _WorkoutsScreenState();
}

class _WorkoutsScreenState extends ConsumerState<WorkoutsScreen> {
  bool _showLogger = false;
  int _selectedDayIndex = 0;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(fitnessControllerProvider);
    final summary = WorkoutSplitEngine.computePlanSummary(state.workoutDays, state.workoutExercises);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Workouts & Split Planner'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Plan')),
                ButtonSegment(value: true, label: Text('Log')),
              ],
              selected: {_showLogger},
              onSelectionChanged: (s) => setState(() => _showLogger = s.first),
            ),
          ),
        ],
      ),
      body: _showLogger
          ? _ActiveLoggerView(
              days: state.workoutDays,
              exercises: state.workoutExercises,
              selectedDayIndex: _selectedDayIndex,
              onSelectDay: (i) => setState(() => _selectedDayIndex = i),
            )
          : _PlanBuilderView(
              days: state.workoutDays,
              exercises: state.workoutExercises,
              summary: summary,
            ),
    );
  }
}

class _PlanBuilderView extends ConsumerWidget {
  final List<WorkoutDayConfig> days;
  final List<WorkoutExerciseConfig> exercises;
  final WorkoutPlanSummary summary;

  const _PlanBuilderView({
    required this.days,
    required this.exercises,
    required this.summary,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeSplit = days.isNotEmpty ? days.first.templateId : 'PPL';
    final controller = ref.read(fitnessControllerProvider.notifier);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Split Methodology & Training Days Selector
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: splitDefinitions.containsKey(activeSplit) ? activeSplit : 'PPL',
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Split Methodology'),
                  items: splitDefinitions.entries
                      .map((e) => DropdownMenuItem(value: e.key, child: Text('${e.key} • ${e.value.name}')))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) {
                      controller.applySplit(val);
                    }
                  },
                ),
                const SizedBox(height: 12),
                Text(
                  'Training Days / Week (${summary.trainingDaysCount} active • ${summary.estimatedWeeklyMinutes} min/wk)',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  children: [
                    for (int n = 2; n <= 7; n++)
                      ChoiceChip(
                        label: Text('$n d'),
                        selected: summary.trainingDaysCount == n,
                        onSelected: (_) => controller.scaleTrainingDays(n),
                      ),
                    ActionChip(
                      avatar: const Icon(Icons.add, size: 16),
                      label: const Text('Add Day'),
                      onPressed: days.length >= 7
                          ? null
                          : () {
                              final nextOrder = days.length + 1;
                              final nextDays = [
                                ...days,
                                WorkoutDayConfig(
                                  dayId: 'DAY_$nextOrder',
                                  templateId: activeSplit,
                                  dayOrder: nextOrder,
                                  dayLabel: 'Day $nextOrder',
                                  dayType: 'TRAINING',
                                  muscleGroupsCsv: 'Chest, Back',
                                ),
                              ];
                              controller.saveWorkoutPlan(nextDays, exercises);
                            },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Live Weekly Effective Set Volume Strip (Green 10-20 MAV, Amber >20 MRV)
        const Text('Weekly Effective Set Volume (Training Days Only)', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        SizedBox(
          height: 86,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final row in summary.weeklyVolume)
                Container(
                  width: 118,
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _volumeBg(context, row.effectiveSets),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _volumeColor(context, row.effectiveSets).withValues(alpha: 0.4)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        row.muscle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${row.effectiveSets} sets',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: _volumeColor(context, row.effectiveSets),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Day Cards + Inline Exercise Prescription Editor
        for (int idx = 0; idx < summary.days.length; idx++)
          _DayCard(
            daySummary: summary.days[idx],
            allDays: days,
            exercises: exercises.where((e) => e.dayId == summary.days[idx].day.dayId).toList(),
            allExercises: exercises,
            canMoveUp: idx > 0,
            canMoveDown: idx < summary.days.length - 1,
          ),
      ],
    );
  }

  static Color _volumeColor(BuildContext context, double sets) {
    if (sets >= 10 && sets <= 20) return context.sem.optimal;
    if (sets > 20) return context.sem.warning;
    return context.sem.textSecondary;
  }

  static Color _volumeBg(BuildContext context, double sets) {
    if (sets >= 10 && sets <= 20) return context.sem.optimal.withValues(alpha: 0.10);
    if (sets > 20) return context.sem.warning.withValues(alpha: 0.12);
    return context.sem.card;
  }
}

class _DayCard extends ConsumerWidget {
  final WorkoutDaySummary daySummary;
  final List<WorkoutDayConfig> allDays;
  final List<WorkoutExerciseConfig> exercises;
  final List<WorkoutExerciseConfig> allExercises;
  final bool canMoveUp;
  final bool canMoveDown;

  const _DayCard({
    required this.daySummary,
    required this.allDays,
    required this.exercises,
    required this.allExercises,
    required this.canMoveUp,
    required this.canMoveDown,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final day = daySummary.day;
    final controller = ref.read(fitnessControllerProvider.notifier);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ExpansionTile(
        initiallyExpanded: day.dayType == 'TRAINING' && day.dayOrder == 1,
        title: Row(
          children: [
            Expanded(
              child: Text(
                'Day ${day.dayOrder}: ${day.dayLabel}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            Text(
              '${daySummary.estimatedMinutes}m',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        subtitle: Text('${day.dayType} • ${daySummary.totalSets} sets • ${day.muscleGroupsCsv}'),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Day Type Toggle + Rename + Reorder
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final dt in const ['TRAINING', 'REST', 'ACTIVE_RECOVERY'])
                      ChoiceChip(
                        label: Text(dt.replaceAll('_', ' ')),
                        selected: day.dayType == dt,
                        onSelected: (_) {
                          final updated = [
                            for (final d in allDays)
                              d.dayId == day.dayId ? d.copyWith(dayType: dt) : d,
                          ];
                          controller.saveWorkoutPlan(updated, allExercises);
                        },
                      ),
                    IconButton(
                      tooltip: 'Rename Day',
                      icon: const Icon(Icons.edit, size: 18),
                      onPressed: () => _renameDay(context, ref, day),
                    ),
                    IconButton(
                      tooltip: 'Move Up',
                      icon: const Icon(Icons.arrow_upward, size: 18),
                      onPressed: canMoveUp ? () => _swapOrder(ref, day.dayOrder, day.dayOrder - 1) : null,
                    ),
                    IconButton(
                      tooltip: 'Move Down',
                      icon: const Icon(Icons.arrow_downward, size: 18),
                      onPressed: canMoveDown ? () => _swapOrder(ref, day.dayOrder, day.dayOrder + 1) : null,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                // Clickable Muscle Group Chips
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final m in muscleGroupsList)
                      FilterChip(
                        label: Text(m, style: const TextStyle(fontSize: 11)),
                        selected: day.muscleGroupsCsv.toLowerCase().contains(m.toLowerCase()),
                        onSelected: (sel) {
                          final current = day.muscleGroupsCsv
                              .split(',')
                              .map((s) => s.trim())
                              .where((s) => s.isNotEmpty)
                              .toSet();
                          if (sel) {
                            current.add(m);
                          } else {
                            current.remove(m);
                          }
                          final updated = [
                            for (final d in allDays)
                              d.dayId == day.dayId ? d.copyWith(muscleGroupsCsv: current.join(', ')) : d,
                          ];
                          controller.saveWorkoutPlan(updated, allExercises);
                        },
                      ),
                  ],
                ),
                const Divider(),
                // Exercises in this day
                for (final ex in exercises)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(ex.exerciseName, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(
                      '${ex.primaryMuscle}${ex.secondaryMuscle != null ? "/${ex.secondaryMuscle}" : ""} • ${ex.targetSets}x${ex.targetReps} • ${ex.intensityType} ${ex.intensityTarget}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          onPressed: () => _editExerciseDialog(context, ref, day.dayId, ex),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, size: 18),
                          onPressed: () {
                            final nextEx = allExercises.where((e) => e.exerciseId != ex.exerciseId).toList();
                            controller.saveWorkoutPlan(allDays, nextEx);
                          },
                        ),
                      ],
                    ),
                  ),
                TextButton.icon(
                  icon: const Icon(Icons.add),
                  label: const Text('Add Exercise'),
                  onPressed: () => _editExerciseDialog(context, ref, day.dayId, null),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _swapOrder(WidgetRef ref, int orderA, int orderB) {
    final sorted = List<WorkoutDayConfig>.from(allDays)..sort((a, b) => a.dayOrder.compareTo(b.dayOrder));
    final idxA = sorted.indexWhere((d) => d.dayOrder == orderA);
    final idxB = sorted.indexWhere((d) => d.dayOrder == orderB);
    if (idxA < 0 || idxB < 0) return;
    final tmp = sorted[idxA];
    sorted[idxA] = sorted[idxB].copyWith(dayOrder: orderA);
    sorted[idxB] = tmp.copyWith(dayOrder: orderB);
    ref.read(fitnessControllerProvider.notifier).saveWorkoutPlan(sorted, allExercises);
  }

  Future<void> _renameDay(BuildContext context, WidgetRef ref, WorkoutDayConfig day) async {
    final ctrl = TextEditingController(text: day.dayLabel);
    final res = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename Workout Day'),
        content: TextField(controller: ctrl, decoration: const InputDecoration(labelText: 'Day Label')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('Save')),
        ],
      ),
    );
    if (res != null && res.isNotEmpty) {
      final updated = [
        for (final d in allDays) d.dayId == day.dayId ? d.copyWith(dayLabel: res) : d,
      ];
      await ref.read(fitnessControllerProvider.notifier).saveWorkoutPlan(updated, allExercises);
    }
  }

  Future<void> _editExerciseDialog(
    BuildContext context,
    WidgetRef ref,
    String dayId,
    WorkoutExerciseConfig? existing,
  ) async {
    final nameCtrl = TextEditingController(text: existing?.exerciseName ?? '');
    final setsCtrl = TextEditingController(text: (existing?.targetSets ?? 3).toString());
    final repsCtrl = TextEditingController(text: existing?.targetReps ?? '6-8');
    final loadCtrl = TextEditingController(text: (existing?.targetLoadLbs ?? 100.0).toString());
    final intValCtrl = TextEditingController(text: (existing?.intensityTarget ?? 8.5).toString());
    String primary = existing?.primaryMuscle ?? 'Chest';
    String? secondary = existing?.secondaryMuscle;
    String intType = existing?.intensityType ?? 'RPE';

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(existing == null ? 'Add Exercise' : 'Edit Exercise'),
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
                    Expanded(child: TextField(controller: loadCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Load (LBS)'))),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: intType,
                        decoration: const InputDecoration(labelText: 'Intensity'),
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

    if (saved == true && nameCtrl.text.trim().isNotEmpty) {
      final ex = WorkoutExerciseConfig(
        exerciseId: existing?.exerciseId ?? 'EX_${DateTime.now().microsecondsSinceEpoch}',
        dayId: dayId,
        exerciseOrder: existing?.exerciseOrder ?? (exercises.length + 1),
        exerciseName: nameCtrl.text.trim(),
        primaryMuscle: primary,
        secondaryMuscle: secondary,
        targetSets: int.tryParse(setsCtrl.text) ?? 3,
        targetReps: repsCtrl.text.trim().isEmpty ? '8-12' : repsCtrl.text.trim(),
        targetLoadLbs: double.tryParse(loadCtrl.text) ?? 0.0,
        intensityType: intType,
        intensityTarget: double.tryParse(intValCtrl.text) ?? 8.0,
      );
      final nextEx = existing == null
          ? [...allExercises, ex]
          : [for (final item in allExercises) item.exerciseId == existing.exerciseId ? ex : item];
      await ref.read(fitnessControllerProvider.notifier).saveWorkoutPlan(allDays, nextEx);
    }
  }
}

class _ActiveLoggerView extends ConsumerStatefulWidget {
  final List<WorkoutDayConfig> days;
  final List<WorkoutExerciseConfig> exercises;
  final int selectedDayIndex;
  final ValueChanged<int> onSelectDay;

  const _ActiveLoggerView({
    required this.days,
    required this.exercises,
    required this.selectedDayIndex,
    required this.onSelectDay,
  });

  @override
  ConsumerState<_ActiveLoggerView> createState() => _ActiveLoggerViewState();
}

class _ActiveLoggerViewState extends ConsumerState<_ActiveLoggerView> {
  String _unit = 'LBS';
  int _restSeconds = 0;
  Timer? _restTimer;

  @override
  void dispose() {
    _restTimer?.cancel();
    super.dispose();
  }

  void _startRestTimer(int seconds) {
    _restTimer?.cancel();
    setState(() => _restSeconds = seconds);
    _restTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_restSeconds <= 1) {
        t.cancel();
        setState(() => _restSeconds = 0);
      } else {
        setState(() => _restSeconds--);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(fitnessControllerProvider);
    final selectedDate = ref.watch(selectedDateProvider);
    final dateStr = DateFormat('yyyy-MM-dd').format(selectedDate);
    final todayMatches = state.dailyLogs.where((d) => d.logDate == dateStr);
    final todayDaily = todayMatches.isEmpty ? null : todayMatches.first;
    final readiness = CalcEngine.evaluateReadiness(todayDaily?.sleepHrs, todayDaily?.soreness, todayDaily?.restingHr);

    final trainingDays = widget.days.where((d) => d.dayType == 'TRAINING').toList();
    if (trainingDays.isEmpty) {
      return const Center(child: Text('No active training days configured.'));
    }
    final activeDay = trainingDays[widget.selectedDayIndex.clamp(0, trainingDays.length - 1)];
    final dayExercises = widget.exercises.where((e) => e.dayId == activeDay.dayId).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (readiness.deloadRecommended)
          Card(
            color: AppColors.warning.withValues(alpha: 0.14),
            margin: const EdgeInsets.only(bottom: 12),
            child: const Padding(
              padding: EdgeInsets.all(12),
              child: Row(
                children: [
                  Icon(Icons.bolt, color: AppColors.warning),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'CNS Readiness Override: Deload recommended today (-20% sets or RPE 6-7).',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          ),

        // Day Selector + KG/LBS Toggle + Live Rest Timer
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<int>(
                initialValue: widget.selectedDayIndex.clamp(0, trainingDays.length - 1),
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Active Split Day'),
                items: [
                  for (int i = 0; i < trainingDays.length; i++)
                    DropdownMenuItem(value: i, child: Text(trainingDays[i].dayLabel)),
                ],
                onChanged: (i) {
                  if (i != null) widget.onSelectDay(i);
                },
              ),
            ),
            const SizedBox(width: 8),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'LBS', label: Text('LBS')),
                ButtonSegment(value: 'KG', label: Text('KG')),
              ],
              selected: {_unit},
              onSelectionChanged: (s) => setState(() => _unit = s.first),
            ),
          ],
        ),
        const SizedBox(height: 10),

        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _restSeconds > 0 ? 'Rest Timer: ${_restSeconds}s' : 'Rest Timer Ready',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Wrap(
                  spacing: 6,
                  children: [
                    ActionChip(label: const Text('90s'), onPressed: () => _startRestTimer(90)),
                    ActionChip(label: const Text('120s'), onPressed: () => _startRestTimer(120)),
                    if (_restSeconds > 0)
                      ActionChip(label: const Text('Stop'), onPressed: () => setState(() => _restSeconds = 0)),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        if (dayExercises.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('No exercises assigned to this day yet. Add exercises in Plan mode.'),
            ),
          )
        else
          for (final ex in dayExercises)
            _ExerciseLoggerCard(
              day: activeDay,
              exercise: ex,
              unit: _unit,
              logDate: selectedDate,
              priorLogs: state.workoutLogs.where((l) => l.exerciseName == ex.exerciseName).toList(),
              onSetLogged: () => _startRestTimer(90),
            ),
      ],
    );
  }
}

class _ExerciseLoggerCard extends ConsumerStatefulWidget {
  final WorkoutDayConfig day;
  final WorkoutExerciseConfig exercise;
  final String unit;
  final DateTime logDate;
  final List<WorkoutSessionLog> priorLogs;
  final VoidCallback onSetLogged;

  const _ExerciseLoggerCard({
    required this.day,
    required this.exercise,
    required this.unit,
    required this.logDate,
    required this.priorLogs,
    required this.onSetLogged,
  });

  @override
  ConsumerState<_ExerciseLoggerCard> createState() => _ExerciseLoggerCardState();
}

class _ExerciseLoggerCardState extends ConsumerState<_ExerciseLoggerCard> {
  final _weightCtrl = TextEditingController(text: '100');
  final _repsCtrl = TextEditingController(text: '8');
  final List<WorkoutSetInput> _sets = [];

  @override
  void dispose() {
    _weightCtrl.dispose();
    _repsCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final prev = widget.priorLogs.isEmpty ? null : widget.priorLogs.first;
    final tonnage = CalcEngine.sessionTonnageKg(_sets);
    double peak1rm = 0.0;
    int maxReps = 0;
    for (final s in _sets) {
      final wKg = s.unit == 'LBS' ? s.weight * lbsToKg : s.weight;
      final e1rm = CalcEngine.estimate1RM(wKg, s.reps);
      if (e1rm > peak1rm) peak1rm = e1rm;
      if (s.reps > maxReps) maxReps = s.reps;
    }
    final coach = _sets.isEmpty
        ? (prev?.coachCommand ?? 'READY')
        : CalcEngine.evaluateCoachCommand(peak1rm, prev?.estimated1RmKg, maxReps);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(widget.exercise.exerciseName, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                ),
                Chip(label: Text(coach, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700))),
              ],
            ),
            Text(
              'Target: ${widget.exercise.targetSets}x${widget.exercise.targetReps} • Prev e1RM: ${prev != null ? "${prev.estimated1RmKg} kg" : "-"}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _weightCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(labelText: 'Weight (${widget.unit})'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _repsCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Reps'),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonal(
                  onPressed: () {
                    final w = double.tryParse(_weightCtrl.text) ?? 0.0;
                    final r = int.tryParse(_repsCtrl.text) ?? 0;
                    if (w <= 0 || r <= 0) return;
                    setState(() {
                      _sets.add(WorkoutSetInput(
                        setNumber: _sets.length + 1,
                        weight: w,
                        reps: r,
                        unit: widget.unit,
                      ));
                    });
                    widget.onSetLogged();
                  },
                  child: const Text('+ Set'),
                ),
              ],
            ),
            if (_sets.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                children: [
                  for (final s in _sets)
                    Chip(label: Text('S${s.setNumber}: ${s.weight} ${s.unit} x ${s.reps}')),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Tonnage: $tonnage kg • e1RM: $peak1rm kg', style: const TextStyle(fontWeight: FontWeight.w600)),
                  FilledButton(
                    onPressed: () async {
                      await ref.read(fitnessControllerProvider.notifier).logWorkoutSets(
                            date: widget.logDate,
                            dayLabel: 'Day ${widget.day.dayOrder}',
                            splitName: widget.day.dayLabel,
                            exerciseName: widget.exercise.exerciseName,
                            targetSets: widget.exercise.targetSets,
                            targetReps: widget.exercise.targetReps,
                            sets: List<WorkoutSetInput>.from(_sets),
                          );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Saved ${widget.exercise.exerciseName} • $coach')),
                        );
                      }
                    },
                    child: const Text('Save Exercise'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
