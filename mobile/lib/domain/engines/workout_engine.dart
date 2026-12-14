import '../models/domain_models.dart';
import 'calc_engine.dart';

const List<String> muscleGroupsList = [
  'Chest',
  'Back',
  'Shoulders',
  'Biceps',
  'Triceps',
  'Quads',
  'Hamstrings',
  'Glutes',
  'Calves',
  'Core',
];

const Map<String, ({String name, int defaultDays})> splitDefinitions = {
  'PPL': (name: 'Push / Pull / Legs', defaultDays: 6),
  'BRO_SPLIT': (name: 'Bro Split (5-Day)', defaultDays: 5),
  'UPPER_LOWER': (name: 'Upper / Lower Split', defaultDays: 4),
  'FULL_BODY': (name: 'Full Body Workout', defaultDays: 3),
  'ARNOLD': (name: 'Arnold Split', defaultDays: 6),
  'PHUL': (name: 'PHUL (Power Hypertrophy Upper Lower)', defaultDays: 4),
  'PHAT': (name: 'PHAT (Power Hypertrophy Adaptive)', defaultDays: 5),
  'CUSTOM': (name: 'Custom Workout Split', defaultDays: 4),
};

class MuscleVolumeRow {
  final String muscle;
  final int directSets;
  final double indirectSets;
  final double effectiveSets;
  final String landmark;
  final String status;

  const MuscleVolumeRow({
    required this.muscle,
    required this.directSets,
    required this.indirectSets,
    required this.effectiveSets,
    this.landmark = '10 - 20 sets (MAV)',
    required this.status,
  });
}

class WorkoutDaySummary {
  final WorkoutDayConfig day;
  final int exerciseCount;
  final int totalSets;
  final int estimatedMinutes;

  const WorkoutDaySummary({
    required this.day,
    required this.exerciseCount,
    required this.totalSets,
    required this.estimatedMinutes,
  });
}

class WorkoutPlanSummary {
  final int trainingDaysCount;
  final int totalWeeklySets;
  final int estimatedWeeklyMinutes;
  final List<WorkoutDaySummary> days;
  final List<MuscleVolumeRow> weeklyVolume;

  const WorkoutPlanSummary({
    required this.trainingDaysCount,
    required this.totalWeeklySets,
    required this.estimatedWeeklyMinutes,
    required this.days,
    required this.weeklyVolume,
  });
}

class WorkoutSplitEngine {
  static String classifyVolumeStatus(double effectiveSets) {
    if (effectiveSets <= 0.0) return 'No Volume Logged';
    if (effectiveSets < 6.0) return 'Below MEV (Maintenance)';
    if (effectiveSets < 10.0) return 'MEV (Minimum Effective)';
    if (effectiveSets <= 20.0) return 'MAV (Optimal Hypertrophy)';
    return 'MRV (High Fatigue / Overreaching)';
  }

  static int estimateSessionMinutes(String dayType, int exerciseCount, int totalSets) {
    final dt = dayType.trim().toUpperCase();
    if (dt == 'REST') return 0;
    if (dt == 'ACTIVE_RECOVERY') return 30;
    return CalcEngine.roundExact((totalSets * 3.2) + (exerciseCount * 2.0), 0).truncate();
  }

  static List<MuscleVolumeRow> computeWeeklyVolume(
    Iterable<WorkoutDayConfig> days,
    Iterable<WorkoutExerciseConfig> exercises,
  ) {
    final trainingDayIds = days
        .where((d) => d.dayType.trim().toUpperCase() == 'TRAINING')
        .map((d) => d.dayId)
        .toSet();

    final direct = <String, int>{for (final m in muscleGroupsList) m: 0};
    final indirect = <String, double>{for (final m in muscleGroupsList) m: 0.0};

    for (final ex in exercises) {
      if (!trainingDayIds.contains(ex.dayId)) continue;
      if (direct.containsKey(ex.primaryMuscle)) {
        direct[ex.primaryMuscle] = direct[ex.primaryMuscle]! + ex.targetSets;
      }
      final sec = ex.secondaryMuscle;
      if (sec != null && sec != ex.primaryMuscle && indirect.containsKey(sec)) {
        indirect[sec] = indirect[sec]! + (0.5 * ex.targetSets);
      }
    }

    return [
      for (final m in muscleGroupsList)
        () {
          final dSets = direct[m]!;
          final iSets = CalcEngine.roundExact(indirect[m]!, 1);
          final eff = CalcEngine.roundExact(dSets + iSets, 1);
          return MuscleVolumeRow(
            muscle: m,
            directSets: dSets,
            indirectSets: iSets,
            effectiveSets: eff,
            status: classifyVolumeStatus(eff),
          );
        }(),
    ];
  }

  static WorkoutPlanSummary computePlanSummary(
    Iterable<WorkoutDayConfig> days,
    Iterable<WorkoutExerciseConfig> exercises,
  ) {
    final sortedDays = days.toList()..sort((a, b) => a.dayOrder.compareTo(b.dayOrder));
    final exList = exercises.toList();

    int totalTrainingDays = 0;
    int totalWeeklySets = 0;
    int totalWeeklyMinutes = 0;
    final summaries = <WorkoutDaySummary>[];

    for (final d in sortedDays) {
      final dayExs = exList.where((e) => e.dayId == d.dayId).toList();
      final exCount = dayExs.length;
      final setsSum = dayExs.fold(0, (s, e) => s + e.targetSets);
      final estMin = estimateSessionMinutes(d.dayType, exCount, setsSum);

      if (d.dayType.toUpperCase() == 'TRAINING') {
        totalTrainingDays++;
        totalWeeklySets += setsSum;
      }
      totalWeeklyMinutes += estMin;

      summaries.add(WorkoutDaySummary(
        day: d,
        exerciseCount: exCount,
        totalSets: setsSum,
        estimatedMinutes: estMin,
      ));
    }

    return WorkoutPlanSummary(
      trainingDaysCount: totalTrainingDays,
      totalWeeklySets: totalWeeklySets,
      estimatedWeeklyMinutes: totalWeeklyMinutes,
      days: summaries,
      weeklyVolume: computeWeeklyVolume(sortedDays, exList),
    );
  }

  static List<WorkoutDayConfig> scaleTrainingDays(
    List<WorkoutDayConfig> days,
    int targetTrainingDays,
  ) {
    if (targetTrainingDays < 1 || targetTrainingDays > 7) {
      throw ArgumentError('targetTrainingDays must be between 1 and 7');
    }
    final ordered = List<WorkoutDayConfig>.from(days)
      ..sort((a, b) => a.dayOrder.compareTo(b.dayOrder));

    final nonRest = ordered
        .where((d) =>
            !d.dayLabel.toLowerCase().contains('rest') &&
            !d.dayLabel.toLowerCase().contains('recovery'))
        .toList();
    final rest = ordered.where((d) => !nonRest.contains(d)).toList();
    final priority = [...nonRest, ...rest];
    final activeIds = priority.take(targetTrainingDays).map((d) => d.dayId).toSet();

    return [
      for (final d in ordered)
        activeIds.contains(d.dayId)
            ? d.copyWith(dayType: 'TRAINING')
            : (d.dayType == 'TRAINING' ? d.copyWith(dayType: 'REST') : d),
    ];
  }

  static List<WorkoutDayConfig> applySplitTemplate(
    String templateId,
    Iterable<SplitTemplateRow> templateRows, {
    int? targetTrainingDays,
  }) {
    final tid = templateId.trim().toUpperCase();
    final rows = templateRows.where((r) => r.templateId.toUpperCase() == tid).toList()
      ..sort((a, b) => a.dayOrder.compareTo(b.dayOrder));
    if (rows.isEmpty) {
      throw ArgumentError("No template rows found for '$tid'");
    }
    final days = [
      for (final r in rows)
        WorkoutDayConfig(
          dayId: 'DAY_${r.dayOrder}',
          templateId: tid,
          dayOrder: r.dayOrder,
          dayLabel: r.dayLabel,
          dayType: r.dayType.toUpperCase(),
          muscleGroupsCsv: r.muscleGroupsCsv,
        ),
    ];
    if (targetTrainingDays != null) {
      return scaleTrainingDays(days, targetTrainingDays);
    }
    return days;
  }

  static List<WorkoutExerciseConfig> generateExercisesForSplit(
    String templateId,
    List<WorkoutDayConfig> days,
  ) {
    final tid = templateId.trim().toUpperCase();
    final ordered = List<WorkoutDayConfig>.from(days)
      ..sort((a, b) => a.dayOrder.compareTo(b.dayOrder));

    final result = <WorkoutExerciseConfig>[];
    int exCounter = 1;

    for (final d in ordered) {
      if (d.dayType.trim().toUpperCase() != 'TRAINING') continue;
      final presets = _presetsForDay(tid, d);
      for (int i = 0; i < presets.length; i++) {
        final p = presets[i];
        result.add(WorkoutExerciseConfig(
          exerciseId: '${tid}_EX_$exCounter',
          dayId: d.dayId,
          exerciseOrder: i + 1,
          exerciseName: p.name,
          primaryMuscle: p.primary,
          secondaryMuscle: p.secondary,
          targetSets: p.sets,
          targetReps: p.reps,
          targetLoadLbs: p.loadLbs,
          intensityType: p.intensityType,
          intensityTarget: p.intensityTarget,
        ));
        exCounter++;
      }
    }
    return result;
  }

  static List<({String name, String primary, String? secondary, int sets, String reps, double loadLbs, String intensityType, double intensityTarget})> _presetsForDay(
    String tid,
    WorkoutDayConfig day,
  ) {
    final lbl = day.dayLabel.toLowerCase();
    final ord = day.dayOrder;

    if (tid == 'PHUL') {
      if (lbl.contains('upper') && lbl.contains('power') || ord == 1) {
        return const [
          (name: 'Flat Barbell Bench Press', primary: 'Chest', secondary: 'Triceps', sets: 4, reps: '3-5', loadLbs: 155, intensityType: 'RPE', intensityTarget: 8.5),
          (name: 'Bent-Over Barbell Row', primary: 'Back', secondary: 'Biceps', sets: 4, reps: '3-5', loadLbs: 145, intensityType: 'RPE', intensityTarget: 8.5),
          (name: 'Overhead Barbell Press', primary: 'Shoulders', secondary: 'Triceps', sets: 3, reps: '5-8', loadLbs: 105, intensityType: 'RPE', intensityTarget: 8.0),
          (name: 'EZ-Bar Curl', primary: 'Biceps', secondary: null, sets: 3, reps: '6-10', loadLbs: 70, intensityType: 'RIR', intensityTarget: 1.5),
          (name: 'EZ-Bar Skullcrushers', primary: 'Triceps', secondary: null, sets: 3, reps: '6-10', loadLbs: 75, intensityType: 'RIR', intensityTarget: 1.5),
        ];
      }
      if (lbl.contains('lower') && lbl.contains('power') || ord == 2) {
        return const [
          (name: 'Barbell / Hack Squat', primary: 'Quads', secondary: 'Glutes', sets: 4, reps: '3-5', loadLbs: 205, intensityType: 'RPE', intensityTarget: 8.5),
          (name: 'Romanian Deadlift', primary: 'Hamstrings', secondary: 'Glutes', sets: 4, reps: '5-8', loadLbs: 185, intensityType: 'RPE', intensityTarget: 8.0),
          (name: '45-Degree Leg Press', primary: 'Quads', secondary: 'Glutes', sets: 3, reps: '8-10', loadLbs: 320, intensityType: 'RIR', intensityTarget: 1.5),
          (name: 'Seated Leg Curl', primary: 'Hamstrings', secondary: null, sets: 3, reps: '6-10', loadLbs: 110, intensityType: 'RPE', intensityTarget: 8.5),
          (name: 'Standing Calf Raise', primary: 'Calves', secondary: null, sets: 4, reps: '6-10', loadLbs: 150, intensityType: 'RIR', intensityTarget: 1.0),
        ];
      }
      if (lbl.contains('upper') && lbl.contains('hypertrophy') || ord == 4) {
        return const [
          (name: 'Incline Dumbbell Press', primary: 'Chest', secondary: 'Shoulders', sets: 4, reps: '8-12', loadLbs: 120, intensityType: 'RPE', intensityTarget: 8.5),
          (name: 'Wide Grip Lat Pulldown', primary: 'Back', secondary: 'Biceps', sets: 4, reps: '8-12', loadLbs: 130, intensityType: 'RPE', intensityTarget: 8.5),
          (name: 'Cable Lateral Raise', primary: 'Shoulders', secondary: null, sets: 3, reps: '12-15', loadLbs: 25, intensityType: 'RIR', intensityTarget: 1.0),
          (name: 'Chest-Supported Row', primary: 'Back', secondary: 'Biceps', sets: 3, reps: '10-12', loadLbs: 120, intensityType: 'RPE', intensityTarget: 8.5),
          (name: 'Incline Dumbbell Curl', primary: 'Biceps', secondary: null, sets: 3, reps: '10-12', loadLbs: 50, intensityType: 'RIR', intensityTarget: 1.0),
          (name: 'Overhead Cable Tricep Extension', primary: 'Triceps', secondary: null, sets: 3, reps: '10-12', loadLbs: 65, intensityType: 'RIR', intensityTarget: 1.0),
        ];
      }
      return const [
        (name: 'Bulgarian Split Squat', primary: 'Quads', secondary: 'Glutes', sets: 3, reps: '8-12', loadLbs: 90, intensityType: 'RPE', intensityTarget: 8.5),
        (name: 'Seated Leg Curl', primary: 'Hamstrings', secondary: null, sets: 4, reps: '10-12', loadLbs: 100, intensityType: 'RPE', intensityTarget: 8.5),
        (name: 'Leg Extension', primary: 'Quads', secondary: null, sets: 3, reps: '12-15', loadLbs: 120, intensityType: 'RIR', intensityTarget: 1.0),
        (name: 'Seated Calf Raise', primary: 'Calves', secondary: null, sets: 4, reps: '12-15', loadLbs: 90, intensityType: 'RIR', intensityTarget: 1.0),
        (name: 'Standing Cable Crunch', primary: 'Core', secondary: null, sets: 3, reps: '12-15', loadLbs: 90, intensityType: 'RPE', intensityTarget: 8.5),
      ];
    }

    if (tid == 'UPPER_LOWER') {
      if (lbl.contains('upper') && (lbl.contains('a') || ord <= 2)) {
        return const [
          (name: 'Smith Machine Chest Press', primary: 'Chest', secondary: 'Triceps', sets: 4, reps: '6-8', loadLbs: 150, intensityType: 'RPE', intensityTarget: 8.5),
          (name: 'Bent-Over Barbell Row', primary: 'Back', secondary: 'Biceps', sets: 4, reps: '6-8', loadLbs: 145, intensityType: 'RPE', intensityTarget: 8.5),
          (name: 'Seated Smith Overhead Press', primary: 'Shoulders', secondary: 'Triceps', sets: 3, reps: '8-10', loadLbs: 115, intensityType: 'RPE', intensityTarget: 8.0),
          (name: 'Wide Grip Lat Pulldown', primary: 'Back', secondary: 'Biceps', sets: 3, reps: '8-12', loadLbs: 130, intensityType: 'RPE', intensityTarget: 8.5),
          (name: 'Incline Dumbbell Curl', primary: 'Biceps', secondary: null, sets: 3, reps: '10-12', loadLbs: 50, intensityType: 'RIR', intensityTarget: 1.0),
          (name: 'EZ-Bar Skullcrushers', primary: 'Triceps', secondary: null, sets: 3, reps: '10-12', loadLbs: 75, intensityType: 'RPE', intensityTarget: 8.5),
        ];
      }
      if (lbl.contains('upper')) {
        return const [
          (name: 'Incline Dumbbell Press', primary: 'Chest', secondary: 'Shoulders', sets: 4, reps: '8-10', loadLbs: 120, intensityType: 'RPE', intensityTarget: 8.5),
          (name: 'Chest-Supported Row', primary: 'Back', secondary: 'Biceps', sets: 4, reps: '8-10', loadLbs: 125, intensityType: 'RPE', intensityTarget: 8.5),
          (name: 'Cable Lateral Raise', primary: 'Shoulders', secondary: null, sets: 3, reps: '12-15', loadLbs: 25, intensityType: 'RIR', intensityTarget: 1.0),
          (name: 'Pec Deck Fly', primary: 'Chest', secondary: null, sets: 3, reps: '12-15', loadLbs: 110, intensityType: 'RIR', intensityTarget: 1.0),
          (name: 'Hammer Curl', primary: 'Biceps', secondary: null, sets: 3, reps: '10-12', loadLbs: 55, intensityType: 'RIR', intensityTarget: 1.0),
          (name: 'Overhead Cable Tricep Extension', primary: 'Triceps', secondary: null, sets: 3, reps: '10-12', loadLbs: 65, intensityType: 'RPE', intensityTarget: 8.5),
        ];
      }
      if (lbl.contains('lower') && (lbl.contains('a') || ord <= 3)) {
        return const [
          (name: 'Barbell / Hack Squat', primary: 'Quads', secondary: 'Glutes', sets: 4, reps: '6-8', loadLbs: 195, intensityType: 'RPE', intensityTarget: 8.0),
          (name: 'Romanian Deadlift', primary: 'Hamstrings', secondary: 'Glutes', sets: 3, reps: '8-10', loadLbs: 175, intensityType: 'RPE', intensityTarget: 8.0),
          (name: 'Seated Leg Curl', primary: 'Hamstrings', secondary: null, sets: 3, reps: '10-12', loadLbs: 105, intensityType: 'RPE', intensityTarget: 8.5),
          (name: 'Standing Calf Raise', primary: 'Calves', secondary: null, sets: 4, reps: '12-15', loadLbs: 145, intensityType: 'RIR', intensityTarget: 1.0),
          (name: 'Standing Cable Crunch', primary: 'Core', secondary: null, sets: 3, reps: '12-15', loadLbs: 90, intensityType: 'RPE', intensityTarget: 8.5),
        ];
      }
      return const [
        (name: 'Bulgarian Split Squat', primary: 'Quads', secondary: 'Glutes', sets: 4, reps: '8-10', loadLbs: 95, intensityType: 'RPE', intensityTarget: 8.5),
        (name: 'Leg Extension', primary: 'Quads', secondary: null, sets: 3, reps: '12-15', loadLbs: 120, intensityType: 'RIR', intensityTarget: 1.0),
        (name: 'Seated Leg Curl', primary: 'Hamstrings', secondary: null, sets: 4, reps: '10-12', loadLbs: 105, intensityType: 'RPE', intensityTarget: 8.5),
        (name: 'Standing Calf Raise', primary: 'Calves', secondary: null, sets: 4, reps: '12-15', loadLbs: 145, intensityType: 'RIR', intensityTarget: 1.0),
        (name: 'Standing Cable Crunch', primary: 'Core', secondary: null, sets: 3, reps: '12-15', loadLbs: 90, intensityType: 'RPE', intensityTarget: 8.5),
      ];
    }

    if (tid == 'PPL') {
      if (lbl.contains('push') && lbl.contains('b')) {
        return const [
          (name: 'Incline Dumbbell Press', primary: 'Chest', secondary: 'Shoulders', sets: 4, reps: '8-10', loadLbs: 120, intensityType: 'RPE', intensityTarget: 8.5),
          (name: 'Pec Deck Fly', primary: 'Chest', secondary: null, sets: 3, reps: '12-15', loadLbs: 110, intensityType: 'RIR', intensityTarget: 1.0),
          (name: 'Cable Lateral Raise', primary: 'Shoulders', secondary: null, sets: 3, reps: '12-15', loadLbs: 25, intensityType: 'RIR', intensityTarget: 1.0),
          (name: 'Overhead Cable Tricep Extension', primary: 'Triceps', secondary: null, sets: 3, reps: '10-12', loadLbs: 65, intensityType: 'RPE', intensityTarget: 8.5),
        ];
      }
      if (lbl.contains('push')) {
        return const [
          (name: 'Smith Machine Chest Press', primary: 'Chest', secondary: 'Triceps', sets: 4, reps: '6-8', loadLbs: 150, intensityType: 'RPE', intensityTarget: 8.5),
          (name: 'Seated Smith Overhead Press', primary: 'Shoulders', secondary: 'Triceps', sets: 3, reps: '8-10', loadLbs: 120, intensityType: 'RPE', intensityTarget: 8.0),
          (name: 'Cable Lateral Raise', primary: 'Shoulders', secondary: null, sets: 3, reps: '12-15', loadLbs: 25, intensityType: 'RIR', intensityTarget: 1.0),
          (name: 'EZ-Bar Skullcrushers', primary: 'Triceps', secondary: null, sets: 3, reps: '10-12', loadLbs: 75, intensityType: 'RPE', intensityTarget: 8.5),
        ];
      }
      if (lbl.contains('pull') && lbl.contains('b')) {
        return const [
          (name: 'Chest-Supported Row', primary: 'Back', secondary: 'Biceps', sets: 4, reps: '8-10', loadLbs: 120, intensityType: 'RPE', intensityTarget: 8.5),
          (name: 'Wide Grip Lat Pulldown', primary: 'Back', secondary: 'Biceps', sets: 3, reps: '10-12', loadLbs: 130, intensityType: 'RPE', intensityTarget: 8.5),
          (name: 'Seated Rear Pec Fly', primary: 'Shoulders', secondary: 'Back', sets: 3, reps: '12-15', loadLbs: 80, intensityType: 'RPE', intensityTarget: 8.5),
          (name: 'Hammer Curl', primary: 'Biceps', secondary: null, sets: 3, reps: '10-12', loadLbs: 55, intensityType: 'RIR', intensityTarget: 1.0),
        ];
      }
      if (lbl.contains('pull')) {
        return const [
          (name: 'Close-Grip Pull-Ups', primary: 'Back', secondary: 'Biceps', sets: 4, reps: '6-10', loadLbs: 180, intensityType: 'RIR', intensityTarget: 1.0),
          (name: 'Single-Arm Dumbbell Row', primary: 'Back', secondary: 'Biceps', sets: 3, reps: '8-12', loadLbs: 70, intensityType: 'RPE', intensityTarget: 8.5),
          (name: 'Seated Rear Pec Fly', primary: 'Shoulders', secondary: 'Back', sets: 3, reps: '12-15', loadLbs: 80, intensityType: 'RPE', intensityTarget: 8.5),
          (name: 'Incline Dumbbell Curl', primary: 'Biceps', secondary: null, sets: 3, reps: '10-12', loadLbs: 50, intensityType: 'RPE', intensityTarget: 8.5),
        ];
      }
      if (lbl.contains('legs') && lbl.contains('b')) {
        return const [
          (name: 'Seated Leg Curl', primary: 'Hamstrings', secondary: null, sets: 4, reps: '10-12', loadLbs: 105, intensityType: 'RPE', intensityTarget: 8.5),
          (name: 'Bulgarian Split Squat', primary: 'Quads', secondary: 'Glutes', sets: 3, reps: '8-10', loadLbs: 90, intensityType: 'RPE', intensityTarget: 8.5),
          (name: 'Leg Extension', primary: 'Quads', secondary: null, sets: 3, reps: '12-15', loadLbs: 120, intensityType: 'RPE', intensityTarget: 8.5),
          (name: 'Standing Calf Raise', primary: 'Calves', secondary: null, sets: 4, reps: '12-15', loadLbs: 145, intensityType: 'RIR', intensityTarget: 1.0),
        ];
      }
      return const [
        (name: 'Barbell / Hack Squat', primary: 'Quads', secondary: 'Glutes', sets: 4, reps: '6-8', loadLbs: 195, intensityType: 'RPE', intensityTarget: 8.0),
        (name: 'Romanian Deadlift', primary: 'Hamstrings', secondary: 'Glutes', sets: 3, reps: '8-10', loadLbs: 175, intensityType: 'RPE', intensityTarget: 8.0),
        (name: 'Standing Calf Raise', primary: 'Calves', secondary: null, sets: 4, reps: '12-15', loadLbs: 145, intensityType: 'RIR', intensityTarget: 1.0),
        (name: 'Standing Cable Crunch', primary: 'Core', secondary: null, sets: 3, reps: '12-15', loadLbs: 90, intensityType: 'RPE', intensityTarget: 8.5),
      ];
    }

    if (tid == 'BRO_SPLIT') {
      if (lbl.contains('chest')) {
        return const [
          (name: 'Smith Machine Chest Press', primary: 'Chest', secondary: 'Triceps', sets: 4, reps: '6-8', loadLbs: 150, intensityType: 'RPE', intensityTarget: 8.5),
          (name: 'Incline Dumbbell Press', primary: 'Chest', secondary: 'Shoulders', sets: 4, reps: '8-10', loadLbs: 120, intensityType: 'RPE', intensityTarget: 8.5),
          (name: 'Pec Deck Fly', primary: 'Chest', secondary: null, sets: 3, reps: '12-15', loadLbs: 110, intensityType: 'RIR', intensityTarget: 1.0),
        ];
      }
      if (lbl.contains('back')) {
        return const [
          (name: 'Close-Grip Pull-Ups', primary: 'Back', secondary: 'Biceps', sets: 4, reps: '6-10', loadLbs: 180, intensityType: 'RIR', intensityTarget: 1.0),
          (name: 'Chest-Supported Row', primary: 'Back', secondary: 'Biceps', sets: 4, reps: '8-10', loadLbs: 120, intensityType: 'RPE', intensityTarget: 8.5),
          (name: 'Wide Grip Lat Pulldown', primary: 'Back', secondary: 'Biceps', sets: 3, reps: '10-12', loadLbs: 130, intensityType: 'RPE', intensityTarget: 8.5),
        ];
      }
      if (lbl.contains('shoulder')) {
        return const [
          (name: 'Seated Smith Overhead Press', primary: 'Shoulders', secondary: 'Triceps', sets: 4, reps: '6-8', loadLbs: 120, intensityType: 'RPE', intensityTarget: 8.5),
          (name: 'Cable Lateral Raise', primary: 'Shoulders', secondary: null, sets: 4, reps: '12-15', loadLbs: 25, intensityType: 'RIR', intensityTarget: 1.0),
          (name: 'Seated Rear Pec Fly', primary: 'Shoulders', secondary: 'Back', sets: 3, reps: '12-15', loadLbs: 80, intensityType: 'RPE', intensityTarget: 8.5),
        ];
      }
      if (lbl.contains('arm')) {
        return const [
          (name: 'EZ-Bar Curl', primary: 'Biceps', secondary: null, sets: 4, reps: '8-12', loadLbs: 70, intensityType: 'RPE', intensityTarget: 8.5),
          (name: 'Incline Dumbbell Curl', primary: 'Biceps', secondary: null, sets: 3, reps: '10-12', loadLbs: 50, intensityType: 'RIR', intensityTarget: 1.0),
          (name: 'EZ-Bar Skullcrushers', primary: 'Triceps', secondary: null, sets: 4, reps: '8-12', loadLbs: 75, intensityType: 'RPE', intensityTarget: 8.5),
          (name: 'Overhead Cable Tricep Extension', primary: 'Triceps', secondary: null, sets: 3, reps: '10-12', loadLbs: 65, intensityType: 'RIR', intensityTarget: 1.0),
        ];
      }
      if (lbl.contains('leg')) {
        return const [
          (name: 'Barbell / Hack Squat', primary: 'Quads', secondary: 'Glutes', sets: 4, reps: '6-8', loadLbs: 195, intensityType: 'RPE', intensityTarget: 8.5),
          (name: 'Romanian Deadlift', primary: 'Hamstrings', secondary: 'Glutes', sets: 4, reps: '8-10', loadLbs: 175, intensityType: 'RPE', intensityTarget: 8.0),
          (name: 'Leg Extension', primary: 'Quads', secondary: null, sets: 3, reps: '12-15', loadLbs: 120, intensityType: 'RIR', intensityTarget: 1.0),
          (name: 'Standing Calf Raise', primary: 'Calves', secondary: null, sets: 4, reps: '12-15', loadLbs: 145, intensityType: 'RIR', intensityTarget: 1.0),
        ];
      }
    }

    if (tid == 'FULL_BODY') {
      if (ord == 1 || lbl.contains('a')) {
        return const [
          (name: 'Barbell / Hack Squat', primary: 'Quads', secondary: 'Glutes', sets: 4, reps: '6-8', loadLbs: 195, intensityType: 'RPE', intensityTarget: 8.0),
          (name: 'Flat Barbell Bench Press', primary: 'Chest', secondary: 'Triceps', sets: 4, reps: '6-8', loadLbs: 150, intensityType: 'RPE', intensityTarget: 8.5),
          (name: 'Chest-Supported Row', primary: 'Back', secondary: 'Biceps', sets: 4, reps: '8-10', loadLbs: 120, intensityType: 'RPE', intensityTarget: 8.5),
          (name: 'Cable Lateral Raise', primary: 'Shoulders', secondary: null, sets: 3, reps: '12-15', loadLbs: 25, intensityType: 'RIR', intensityTarget: 1.0),
          (name: 'Standing Calf Raise', primary: 'Calves', secondary: null, sets: 3, reps: '12-15', loadLbs: 145, intensityType: 'RIR', intensityTarget: 1.0),
        ];
      }
      if (ord == 3 || lbl.contains('b')) {
        return const [
          (name: 'Romanian Deadlift', primary: 'Hamstrings', secondary: 'Glutes', sets: 4, reps: '6-8', loadLbs: 185, intensityType: 'RPE', intensityTarget: 8.0),
          (name: 'Incline Dumbbell Press', primary: 'Chest', secondary: 'Shoulders', sets: 3, reps: '8-10', loadLbs: 120, intensityType: 'RPE', intensityTarget: 8.5),
          (name: 'Wide Grip Lat Pulldown', primary: 'Back', secondary: 'Biceps', sets: 4, reps: '8-12', loadLbs: 130, intensityType: 'RPE', intensityTarget: 8.5),
          (name: 'Incline Dumbbell Curl', primary: 'Biceps', secondary: null, sets: 3, reps: '10-12', loadLbs: 50, intensityType: 'RIR', intensityTarget: 1.0),
          (name: 'EZ-Bar Skullcrushers', primary: 'Triceps', secondary: null, sets: 3, reps: '10-12', loadLbs: 75, intensityType: 'RIR', intensityTarget: 1.0),
        ];
      }
      return const [
        (name: 'Bulgarian Split Squat', primary: 'Quads', secondary: 'Glutes', sets: 3, reps: '8-12', loadLbs: 90, intensityType: 'RPE', intensityTarget: 8.5),
        (name: 'Seated Smith Overhead Press', primary: 'Shoulders', secondary: 'Triceps', sets: 4, reps: '8-10', loadLbs: 115, intensityType: 'RPE', intensityTarget: 8.0),
        (name: 'Single-Arm Dumbbell Row', primary: 'Back', secondary: 'Biceps', sets: 3, reps: '8-12', loadLbs: 70, intensityType: 'RPE', intensityTarget: 8.5),
        (name: 'Pec Deck Fly', primary: 'Chest', secondary: null, sets: 3, reps: '12-15', loadLbs: 110, intensityType: 'RIR', intensityTarget: 1.0),
        (name: 'Standing Cable Crunch', primary: 'Core', secondary: null, sets: 3, reps: '12-15', loadLbs: 90, intensityType: 'RPE', intensityTarget: 8.5),
      ];
    }

    if (tid == 'ARNOLD') {
      if (lbl.contains('chest') || lbl.contains('back')) {
        return const [
          (name: 'Incline Dumbbell Press', primary: 'Chest', secondary: 'Shoulders', sets: 4, reps: '8-10', loadLbs: 120, intensityType: 'RPE', intensityTarget: 8.5),
          (name: 'Close-Grip Pull-Ups', primary: 'Back', secondary: 'Biceps', sets: 4, reps: '6-10', loadLbs: 180, intensityType: 'RIR', intensityTarget: 1.0),
          (name: 'Pec Deck Fly', primary: 'Chest', secondary: null, sets: 3, reps: '12-15', loadLbs: 110, intensityType: 'RIR', intensityTarget: 1.0),
          (name: 'Chest-Supported Row', primary: 'Back', secondary: 'Biceps', sets: 4, reps: '8-10', loadLbs: 120, intensityType: 'RPE', intensityTarget: 8.5),
        ];
      }
      if (lbl.contains('shoulder') || lbl.contains('arm')) {
        return const [
          (name: 'Seated Smith Overhead Press', primary: 'Shoulders', secondary: 'Triceps', sets: 4, reps: '8-10', loadLbs: 115, intensityType: 'RPE', intensityTarget: 8.5),
          (name: 'Cable Lateral Raise', primary: 'Shoulders', secondary: null, sets: 4, reps: '12-15', loadLbs: 25, intensityType: 'RIR', intensityTarget: 1.0),
          (name: 'EZ-Bar Curl', primary: 'Biceps', secondary: null, sets: 3, reps: '8-12', loadLbs: 70, intensityType: 'RIR', intensityTarget: 1.0),
          (name: 'Overhead Cable Tricep Extension', primary: 'Triceps', secondary: null, sets: 3, reps: '10-12', loadLbs: 65, intensityType: 'RIR', intensityTarget: 1.0),
        ];
      }
      return const [
        (name: 'Barbell / Hack Squat', primary: 'Quads', secondary: 'Glutes', sets: 4, reps: '6-8', loadLbs: 195, intensityType: 'RPE', intensityTarget: 8.5),
        (name: 'Romanian Deadlift', primary: 'Hamstrings', secondary: 'Glutes', sets: 4, reps: '8-10', loadLbs: 175, intensityType: 'RPE', intensityTarget: 8.0),
        (name: 'Standing Calf Raise', primary: 'Calves', secondary: null, sets: 4, reps: '12-15', loadLbs: 145, intensityType: 'RIR', intensityTarget: 1.0),
        (name: 'Standing Cable Crunch', primary: 'Core', secondary: null, sets: 3, reps: '12-15', loadLbs: 90, intensityType: 'RPE', intensityTarget: 8.5),
      ];
    }

    if (tid == 'PHAT') {
      if (lbl.contains('upper') && lbl.contains('power')) {
        return const [
          (name: 'Flat Barbell Bench Press', primary: 'Chest', secondary: 'Triceps', sets: 4, reps: '3-5', loadLbs: 155, intensityType: 'RPE', intensityTarget: 8.5),
          (name: 'Bent-Over Barbell Row', primary: 'Back', secondary: 'Biceps', sets: 4, reps: '3-5', loadLbs: 145, intensityType: 'RPE', intensityTarget: 8.5),
          (name: 'Seated Smith Overhead Press', primary: 'Shoulders', secondary: 'Triceps', sets: 3, reps: '6-8', loadLbs: 115, intensityType: 'RPE', intensityTarget: 8.0),
          (name: 'EZ-Bar Curl', primary: 'Biceps', secondary: null, sets: 3, reps: '6-10', loadLbs: 70, intensityType: 'RIR', intensityTarget: 1.5),
          (name: 'EZ-Bar Skullcrushers', primary: 'Triceps', secondary: null, sets: 3, reps: '6-10', loadLbs: 75, intensityType: 'RIR', intensityTarget: 1.5),
        ];
      }
      if (lbl.contains('lower') && lbl.contains('power')) {
        return const [
          (name: 'Barbell / Hack Squat', primary: 'Quads', secondary: 'Glutes', sets: 4, reps: '3-5', loadLbs: 205, intensityType: 'RPE', intensityTarget: 8.5),
          (name: 'Romanian Deadlift', primary: 'Hamstrings', secondary: 'Glutes', sets: 4, reps: '5-8', loadLbs: 185, intensityType: 'RPE', intensityTarget: 8.0),
          (name: 'Standing Calf Raise', primary: 'Calves', secondary: null, sets: 4, reps: '6-10', loadLbs: 150, intensityType: 'RIR', intensityTarget: 1.0),
        ];
      }
      if (lbl.contains('back') && lbl.contains('shoulder')) {
        return const [
          (name: 'Wide Grip Lat Pulldown', primary: 'Back', secondary: 'Biceps', sets: 4, reps: '8-12', loadLbs: 130, intensityType: 'RPE', intensityTarget: 8.5),
          (name: 'Chest-Supported Row', primary: 'Back', secondary: 'Biceps', sets: 4, reps: '8-12', loadLbs: 120, intensityType: 'RPE', intensityTarget: 8.5),
          (name: 'Cable Lateral Raise', primary: 'Shoulders', secondary: null, sets: 4, reps: '12-15', loadLbs: 25, intensityType: 'RIR', intensityTarget: 1.0),
          (name: 'Seated Rear Pec Fly', primary: 'Shoulders', secondary: 'Back', sets: 3, reps: '12-15', loadLbs: 80, intensityType: 'RPE', intensityTarget: 8.5),
        ];
      }
      if (lbl.contains('chest') && lbl.contains('arm')) {
        return const [
          (name: 'Incline Dumbbell Press', primary: 'Chest', secondary: 'Shoulders', sets: 4, reps: '8-12', loadLbs: 120, intensityType: 'RPE', intensityTarget: 8.5),
          (name: 'Pec Deck Fly', primary: 'Chest', secondary: null, sets: 3, reps: '12-15', loadLbs: 110, intensityType: 'RIR', intensityTarget: 1.0),
          (name: 'Incline Dumbbell Curl', primary: 'Biceps', secondary: null, sets: 3, reps: '10-12', loadLbs: 50, intensityType: 'RIR', intensityTarget: 1.0),
          (name: 'Overhead Cable Tricep Extension', primary: 'Triceps', secondary: null, sets: 3, reps: '10-12', loadLbs: 65, intensityType: 'RIR', intensityTarget: 1.0),
        ];
      }
      return const [
        (name: 'Bulgarian Split Squat', primary: 'Quads', secondary: 'Glutes', sets: 3, reps: '8-12', loadLbs: 90, intensityType: 'RPE', intensityTarget: 8.5),
        (name: 'Seated Leg Curl', primary: 'Hamstrings', secondary: null, sets: 4, reps: '10-12', loadLbs: 105, intensityType: 'RPE', intensityTarget: 8.5),
        (name: 'Leg Extension', primary: 'Quads', secondary: null, sets: 3, reps: '12-15', loadLbs: 120, intensityType: 'RIR', intensityTarget: 1.0),
        (name: 'Standing Calf Raise', primary: 'Calves', secondary: null, sets: 4, reps: '12-15', loadLbs: 145, intensityType: 'RIR', intensityTarget: 1.0),
      ];
    }

    // CUSTOM / fallback: map from muscleGroupsCsv
    final muscles = day.muscleGroupsCsv
        .split(',')
        .map((m) => m.trim())
        .where((m) => muscleGroupsList.contains(m))
        .toList();
    if (muscles.isEmpty) {
      return const [
        (name: 'Smith Machine Chest Press', primary: 'Chest', secondary: 'Triceps', sets: 4, reps: '8-10', loadLbs: 145, intensityType: 'RPE', intensityTarget: 8.0),
        (name: 'Chest-Supported Row', primary: 'Back', secondary: 'Biceps', sets: 4, reps: '8-10', loadLbs: 120, intensityType: 'RPE', intensityTarget: 8.0),
        (name: 'Barbell / Hack Squat', primary: 'Quads', secondary: 'Glutes', sets: 4, reps: '8-10', loadLbs: 185, intensityType: 'RPE', intensityTarget: 8.0),
      ];
    }
    return [
      for (final m in muscles)
        _defaultExerciseForMuscle(m),
    ];
  }

  static ({String name, String primary, String? secondary, int sets, String reps, double loadLbs, String intensityType, double intensityTarget}) _defaultExerciseForMuscle(
    String muscle,
  ) {
    switch (muscle) {
      case 'Chest':
        return (name: 'Incline Dumbbell Press', primary: 'Chest', secondary: 'Triceps', sets: 4, reps: '8-10', loadLbs: 120, intensityType: 'RPE', intensityTarget: 8.5);
      case 'Back':
        return (name: 'Wide Grip Lat Pulldown', primary: 'Back', secondary: 'Biceps', sets: 4, reps: '8-12', loadLbs: 130, intensityType: 'RPE', intensityTarget: 8.5);
      case 'Shoulders':
        return (name: 'Cable Lateral Raise', primary: 'Shoulders', secondary: null, sets: 3, reps: '12-15', loadLbs: 25, intensityType: 'RIR', intensityTarget: 1.0);
      case 'Biceps':
        return (name: 'Incline Dumbbell Curl', primary: 'Biceps', secondary: null, sets: 3, reps: '10-12', loadLbs: 50, intensityType: 'RIR', intensityTarget: 1.0);
      case 'Triceps':
        return (name: 'Overhead Cable Tricep Extension', primary: 'Triceps', secondary: null, sets: 3, reps: '10-12', loadLbs: 65, intensityType: 'RIR', intensityTarget: 1.0);
      case 'Quads':
        return (name: 'Barbell / Hack Squat', primary: 'Quads', secondary: 'Glutes', sets: 4, reps: '6-8', loadLbs: 195, intensityType: 'RPE', intensityTarget: 8.5);
      case 'Hamstrings':
        return (name: 'Romanian Deadlift', primary: 'Hamstrings', secondary: 'Glutes', sets: 3, reps: '8-10', loadLbs: 175, intensityType: 'RPE', intensityTarget: 8.0);
      case 'Glutes':
        return (name: 'Bulgarian Split Squat', primary: 'Glutes', secondary: 'Quads', sets: 3, reps: '8-12', loadLbs: 90, intensityType: 'RPE', intensityTarget: 8.5);
      case 'Calves':
        return (name: 'Standing Calf Raise', primary: 'Calves', secondary: null, sets: 4, reps: '12-15', loadLbs: 145, intensityType: 'RIR', intensityTarget: 1.0);
      default:
        return (name: 'Standing Cable Crunch', primary: 'Core', secondary: null, sets: 3, reps: '12-15', loadLbs: 90, intensityType: 'RPE', intensityTarget: 8.5);
    }
  }
}
