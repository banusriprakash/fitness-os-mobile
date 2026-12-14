// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/engines/workout_engine.dart';
import '../../domain/models/domain_models.dart';
import '../../providers/app_providers.dart';

class WorkoutPlanModule extends ConsumerWidget {
  const WorkoutPlanModule({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(fitnessControllerProvider);
    final controller = ref.read(fitnessControllerProvider.notifier);
    final summary = WorkoutSplitEngine.computePlanSummary(state.workoutDays, state.workoutExercises);
    final activeSplit = state.workoutDays.isNotEmpty ? state.workoutDays.first.templateId : 'PPL';
    final dayById = {for (final d in state.workoutDays) d.dayId: d};
    final orderedExercises = List<WorkoutExerciseConfig>.from(state.workoutExercises)
      ..sort((a, b) {
        final da = dayById[a.dayId]?.dayOrder ?? 99;
        final db = dayById[b.dayId]?.dayOrder ?? 99;
        if (da != db) return da.compareTo(db);
        return a.exerciseOrder.compareTo(b.exerciseOrder);
      });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Split Methodology & Training Days Selector
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Wrap(
              spacing: 12,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 300,
                  child: DropdownButtonFormField<String>(
                    key: ValueKey('split_method_$activeSplit'),
                    initialValue: splitDefinitions.containsKey(activeSplit) ? activeSplit : 'PPL',
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Split Methodology', isDense: true),
                    items: splitDefinitions.entries
                        .map((e) => DropdownMenuItem(value: e.key, child: Text('${e.key} • ${e.value.name}')))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) controller.applySplit(v);
                    },
                  ),
                ),
                for (int n = 2; n <= 7; n++)
                  AppPill(
                    label: '$n Days',
                    selected: summary.trainingDaysCount == n,
                    onTap: () => controller.scaleTrainingDays(n),
                  ),
                Chip(label: Text('${summary.totalWeeklySets} sets • ${summary.estimatedWeeklyMinutes} min/wk')),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Weekly Hypertrophy Volume Tracker Table (matches Reference Image 5)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Weekly Hypertrophy Volume Tracker (Optimal Zone: 10-20 Sets / Week)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    columns: const [
                      DataColumn(label: Text('MUSCLE GROUP')),
                      DataColumn(label: Text('TARGET LANDMARK')),
                      DataColumn(label: Text('DIRECT')),
                      DataColumn(label: Text('INDIRECT (0.5X)')),
                      DataColumn(label: Text('EFFECTIVE SETS')),
                      DataColumn(label: Text('VOLUME STATUS BADGE')),
                    ],
                    rows: [
                      for (final row in summary.weeklyVolume)
                        DataRow(cells: [
                          DataCell(Text(row.muscle, style: const TextStyle(fontWeight: FontWeight.w700))),
                          DataCell(Text(row.landmark)),
                          DataCell(Text('${row.directSets}')),
                          DataCell(Text('${row.indirectSets}')),
                          DataCell(Text('${row.effectiveSets}', style: const TextStyle(fontWeight: FontWeight.w700))),
                          DataCell(Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: _badgeColor(context, row.effectiveSets).withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              row.status,
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: _badgeColor(context, row.effectiveSets)),
                            ),
                          )),
                        ]),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Day Config Strip
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final ds in summary.days)
                  InputChip(
                    label: Text('D${ds.day.dayOrder}: ${ds.day.dayLabel} (${ds.day.dayType})'),
                    selected: ds.day.dayType == 'TRAINING',
                    onSelected: (_) {
                      final nextType = ds.day.dayType == 'TRAINING'
                          ? 'REST'
                          : (ds.day.dayType == 'REST' ? 'ACTIVE_RECOVERY' : 'TRAINING');
                      final updated = [
                        for (final d in state.workoutDays)
                          d.dayId == ds.day.dayId ? d.copyWith(dayType: nextType) : d,
                      ];
                      controller.saveWorkoutPlan(updated, state.workoutExercises);
                    },
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Routine Exercise Schedule Table (matches Reference Image 5 bottom table)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Routine Exercise Schedule', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    FilledButton.icon(
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('Add Exercise'),
                      onPressed: () => _editExercise(context, ref, state, null),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    columns: const [
                      DataColumn(label: Text('DAY')),
                      DataColumn(label: Text('MUSCLE GROUP')),
                      DataColumn(label: Text('EXERCISE')),
                      DataColumn(label: Text('SETS')),
                      DataColumn(label: Text('REPS')),
                      DataColumn(label: Text('INTENSITY')),
                      DataColumn(label: Text('ACTIONS')),
                    ],
                    rows: [
                      for (final ex in orderedExercises)
                        () {
                          final day = dayById[ex.dayId];
                          final dayLabel = day != null ? 'D${day.dayOrder}: ${day.dayLabel}' : ex.dayId;
                          final isRest = day != null && day.dayType != 'TRAINING';
                          return DataRow(cells: [
                            DataCell(Text(
                              isRest ? '$dayLabel (REST)' : dayLabel,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: isRest ? context.sem.textSecondary : context.sem.accent,
                              ),
                            )),
                            DataCell(Text('${ex.primaryMuscle}${ex.secondaryMuscle != null ? " + ${ex.secondaryMuscle}" : ""}')),
                            DataCell(Text(ex.exerciseName, style: const TextStyle(fontWeight: FontWeight.w600))),
                            DataCell(Text('${ex.targetSets}')),
                            DataCell(Text(ex.targetReps)),
                            DataCell(Text('${ex.intensityType} ${ex.intensityTarget}')),
                            DataCell(Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(icon: const Icon(Icons.edit, size: 18), onPressed: () => _editExercise(context, ref, state, ex)),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline, size: 18),
                                  onPressed: () {
                                    final next = state.workoutExercises.where((e) => e.exerciseId != ex.exerciseId).toList();
                                    controller.saveWorkoutPlan(state.workoutDays, next);
                                  },
                                ),
                              ],
                            )),
                          ]);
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

  static Color _badgeColor(BuildContext context, double eff) {
    if (eff >= 10 && eff <= 20) return context.sem.optimal;
    if (eff > 20) return context.sem.warning;
    return context.sem.textSecondary;
  }

  Future<void> _editExercise(
    BuildContext context,
    WidgetRef ref,
    FitnessState state,
    WorkoutExerciseConfig? existing,
  ) async {
    final nameCtrl = TextEditingController(text: existing?.exerciseName ?? '');
    final setsCtrl = TextEditingController(text: (existing?.targetSets ?? 3).toString());
    final repsCtrl = TextEditingController(text: existing?.targetReps ?? '6-8');
    String dayId = existing?.dayId ?? (state.workoutDays.isNotEmpty ? state.workoutDays.first.dayId : 'DAY_1');
    String primary = existing?.primaryMuscle ?? 'Chest';

    try {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setLocal) => AlertDialog(
            title: Text(existing == null ? 'Add Planned Exercise' : 'Edit Planned Exercise'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: dayId,
                  decoration: const InputDecoration(labelText: 'Day'),
                  items: state.workoutDays.map((d) => DropdownMenuItem(value: d.dayId, child: Text('${d.dayId} (${d.dayLabel})'))).toList(),
                  onChanged: (v) => setLocal(() => dayId = v ?? dayId),
                ),
                const SizedBox(height: 8),
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Exercise Name')),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: primary,
                  decoration: const InputDecoration(labelText: 'Primary Muscle'),
                  items: muscleGroupsList.map((m) => DropdownMenuItem(value: m, child: Text(m))).toList(),
                  onChanged: (v) => setLocal(() => primary = v ?? 'Chest'),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: TextField(controller: setsCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Sets'))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: repsCtrl, decoration: const InputDecoration(labelText: 'Reps (e.g. 6-8)'))),
                  ],
                ),
              ],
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
          exerciseOrder: existing?.exerciseOrder ?? (state.workoutExercises.length + 1),
          exerciseName: nameCtrl.text.trim(),
          primaryMuscle: primary,
          secondaryMuscle: existing?.secondaryMuscle,
          targetSets: int.tryParse(setsCtrl.text) ?? 3,
          targetReps: repsCtrl.text.trim().isEmpty ? '8-12' : repsCtrl.text.trim(),
        );
        final next = existing == null
            ? [...state.workoutExercises, ex]
            : [for (final item in state.workoutExercises) item.exerciseId == existing.exerciseId ? ex : item];
        await ref.read(fitnessControllerProvider.notifier).saveWorkoutPlan(state.workoutDays, next);
      }
    } finally {
      nameCtrl.dispose();
      setsCtrl.dispose();
      repsCtrl.dispose();
    }
  }
}
