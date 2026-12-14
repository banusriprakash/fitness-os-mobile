import 'package:fl_chart/fl_chart.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/engines/calc_engine.dart';
import '../../providers/app_providers.dart';

class TrendsScreen extends ConsumerWidget {
  const TrendsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(fitnessControllerProvider);

    final weightPoints = <FlSpot>[];
    for (final dl in state.dailyLogs) {
      if (dl.weightKg != null && dl.weightKg! > 0) {
        weightPoints.add(FlSpot(dl.dayNumber.toDouble(), dl.weightKg!));
      }
    }

    final caloriePoints = <FlSpot>[];
    for (final dl in state.dailyLogs) {
      if (dl.calTaken != null && dl.calTaken! > 0) {
        caloriePoints.add(FlSpot(dl.dayNumber.toDouble(), dl.calTaken!));
      }
    }

    // Build PR Leaderboard from workoutLogs
    final prByExercise = <String, ({double peak1rm, String bestDate, String coach, double tonnage})>{};
    double lifetimeTonnage = 0.0;
    for (final log in state.workoutLogs) {
      lifetimeTonnage += log.totalTonnageKg;
      final cur = prByExercise[log.exerciseName];
      if (cur == null || log.estimated1RmKg > cur.peak1rm) {
        prByExercise[log.exerciseName] = (
          peak1rm: log.estimated1RmKg,
          bestDate: log.logDate,
          coach: log.coachCommand,
          tonnage: log.totalTonnageKg,
        );
      }
    }
    final sortedPrs = prByExercise.entries.toList()
      ..sort((a, b) => b.value.peak1rm.compareTo(a.value.peak1rm));

    return Scaffold(
      appBar: AppBar(title: const Text('Trends & Strength PRs')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Bodyweight + OLS Trend Chart
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Bodyweight Trend (kg)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 190,
                    child: weightPoints.isEmpty
                        ? const Center(child: Text('Log morning weigh-ins to see your trend line.'))
                        : LineChart(
                            LineChartData(
                              gridData: const FlGridData(show: true),
                              borderData: FlBorderData(show: false),
                              titlesData: const FlTitlesData(
                                topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                              ),
                              lineBarsData: [
                                LineChartBarData(
                                  spots: weightPoints,
                                  isCurved: true,
                                  color: AppColors.primaryAccent,
                                  barWidth: 3,
                                  dotData: const FlDotData(show: true),
                                ),
                              ],
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Rolling Calories Chart
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Logged Calorie Intake (kcal)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 170,
                    child: caloriePoints.isEmpty
                        ? const Center(child: Text('Log meals to chart daily calorie intake.'))
                        : LineChart(
                            LineChartData(
                              gridData: const FlGridData(show: true),
                              borderData: FlBorderData(show: false),
                              titlesData: const FlTitlesData(
                                topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                              ),
                              lineBarsData: [
                                LineChartBarData(
                                  spots: caloriePoints,
                                  isCurved: false,
                                  color: AppColors.optimal,
                                  barWidth: 2.5,
                                ),
                              ],
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Strength Benchmarks / PR Leaderboard
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Strength PRs (Epley e1RM)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                      Text(
                        'Lifetime: ${CalcEngine.roundExact(lifetimeTonnage, 0).truncate()} kg',
                        style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.primaryAccent),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (sortedPrs.isEmpty)
                    const Text('Complete a workout set in Workouts -> Log to populate PRs.')
                  else
                    for (final pr in sortedPrs)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(pr.key, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text('Best: ${pr.value.bestDate} • ${pr.value.coach}'),
                        trailing: Text(
                          '${pr.value.peak1rm} kg',
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.optimal),
                        ),
                      ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
