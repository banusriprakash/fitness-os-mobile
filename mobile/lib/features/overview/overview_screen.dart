// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/engines/calc_engine.dart';
import '../../providers/app_providers.dart';

class OverviewScreen extends ConsumerStatefulWidget {
  const OverviewScreen({super.key});

  @override
  ConsumerState<OverviewScreen> createState() => _OverviewScreenState();
}

class _OverviewScreenState extends ConsumerState<OverviewScreen> {
  final _weightCtrl = TextEditingController();
  final _stepsCtrl = TextEditingController();
  final _sleepCtrl = TextEditingController(text: '7.5');
  final _waterCtrl = TextEditingController(text: '3.5');
  final _rhrCtrl = TextEditingController(text: '58');
  final _notesCtrl = TextEditingController();

  int _soreness = 2;
  String _digestion = 'Good';
  String _workoutStatus = 'Completed';
  ReadinessResult? _lastReadiness;

  @override
  void dispose() {
    _weightCtrl.dispose();
    _stepsCtrl.dispose();
    _sleepCtrl.dispose();
    _waterCtrl.dispose();
    _rhrCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(fitnessControllerProvider);
    final selectedDate = ref.watch(selectedDateProvider);
    final dateStr = DateFormat('yyyy-MM-dd').format(selectedDate);
    final startDate = DateTime.tryParse(state.config.programStartDate) ?? DateTime(2026, 12, 12);
    final programDay = (selectedDate.difference(startDate).inDays + 1).clamp(1, 365);

    final weightProgress = CalcEngine.calculateWeightProgress(
      state.dailyLogs.map((d) => (dayIndex: d.dayNumber.toDouble(), weightKg: d.weightKg)),
      windowDays: 28,
    );
    final nutritionAvgs = CalcEngine.calculateNutritionAverages(state.dailyLogs, windowDays: 7);

    final todayMatches = state.dailyLogs.where((d) => d.logDate == dateStr);
    final todayLog = todayMatches.isEmpty ? null : todayMatches.first;
    final currentReadiness = _lastReadiness ??
        CalcEngine.evaluateReadiness(
          todayLog?.sleepHrs ?? double.tryParse(_sleepCtrl.text),
          todayLog?.soreness ?? _soreness,
          todayLog?.restingHr ?? int.tryParse(_rhrCtrl.text),
        );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Overview & Check-In'),
        actions: [
          Chip(
            label: Text('Day $programDay', style: const TextStyle(fontWeight: FontWeight.w600)),
            backgroundColor: AppColors.primaryAccent.withValues(alpha: 0.12),
            side: BorderSide.none,
          ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: 'Previous Day',
            icon: const Icon(Icons.chevron_left),
            onPressed: () => ref.read(selectedDateProvider.notifier).state =
                selectedDate.subtract(const Duration(days: 1)),
          ),
          IconButton(
            tooltip: 'Next Day',
            icon: const Icon(Icons.chevron_right),
            onPressed: () => ref.read(selectedDateProvider.notifier).state =
                selectedDate.add(const Duration(days: 1)),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Readiness Banner
          Card(
            color: currentReadiness.deloadRecommended
                ? AppColors.warning.withValues(alpha: 0.12)
                : AppColors.optimal.withValues(alpha: 0.10),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Icon(
                    currentReadiness.deloadRecommended ? Icons.warning_amber_rounded : Icons.verified_rounded,
                    color: currentReadiness.deloadRecommended ? AppColors.warning : AppColors.optimal,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          currentReadiness.deloadRecommended
                              ? 'Deload Override (${currentReadiness.score}/100)'
                              : 'CNS Readiness: ${currentReadiness.status} (${currentReadiness.score}/100)',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 2),
                        Text(currentReadiness.reason, style: Theme.of(context).textTheme.bodySmall),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Lifetime KPI Cards (strictly formatted via CalcEngine.formatMetric)
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 2.0,
            children: [
              _KpiCard(
                label: 'Latest Weight',
                value: CalcEngine.formatMetric(weightProgress.latestWeight, 'weight'),
              ),
              _KpiCard(
                label: 'Net Progress',
                value: CalcEngine.formatMetric(weightProgress.netProgress, 'weight_delta'),
              ),
              _KpiCard(
                label: '28-Day OLS Trend',
                value: CalcEngine.formatMetric(weightProgress.weeklyTrendOls, 'weekly_trend'),
              ),
              _KpiCard(
                label: '7-Day Avg Calories',
                value: CalcEngine.formatMetric(nutritionAvgs.avgCalories.toDouble(), 'calories'),
              ),
              _KpiCard(
                label: '7-Day Avg Protein',
                value: CalcEngine.formatMetric(nutritionAvgs.avgProtein, 'macro'),
              ),
              _KpiCard(
                label: 'Tracked Days',
                value: '${weightProgress.trackedDays} d',
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Morning Check-In Form
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Morning Check-In • $dateStr',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _weightCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'Weight (kg)', hintText: '79.4'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _stepsCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Steps', hintText: '9000'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _sleepCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'Sleep (hrs)'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _waterCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'Water (L)'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _rhrCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Resting HR'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text('Soreness (1-10): $_soreness', style: const TextStyle(fontWeight: FontWeight.w600)),
                  Slider(
                    value: _soreness.toDouble(),
                    min: 1,
                    max: 10,
                    divisions: 9,
                    label: '$_soreness',
                    onChanged: (v) => setState(() => _soreness = v.round()),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _digestion,
                          decoration: const InputDecoration(labelText: 'Digestion'),
                          items: const ['Good', 'Fair', 'Bad', 'Bloated']
                              .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                              .toList(),
                          onChanged: (v) => setState(() => _digestion = v ?? 'Good'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _workoutStatus,
                          decoration: const InputDecoration(labelText: 'Workout'),
                          items: const ['Completed', 'Rest', 'Skipped']
                              .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                              .toList(),
                          onChanged: (v) => setState(() => _workoutStatus = v ?? 'Completed'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _notesCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: 'Daily Notes / Journal'),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      icon: const Icon(Icons.check_circle_outline),
                      label: const Text('Log Daily Check-In'),
                      onPressed: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        final res = await ref.read(fitnessControllerProvider.notifier).upsertDailyCheckIn(
                              date: selectedDate,
                              weightKg: double.tryParse(_weightCtrl.text),
                              steps: int.tryParse(_stepsCtrl.text),
                              workoutStatus: _workoutStatus,
                              sleepHrs: double.tryParse(_sleepCtrl.text),
                              waterL: double.tryParse(_waterCtrl.text),
                              soreness: _soreness,
                              digestion: _digestion,
                              restingHr: int.tryParse(_rhrCtrl.text),
                              notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
                            );
                        if (mounted) {
                          setState(() => _lastReadiness = res);
                          messenger.showSnackBar(
                            SnackBar(content: Text('Saved Check-In • Readiness: ${res.status}')),
                          );
                        }
                      },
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

class _KpiCard extends StatelessWidget {
  final String label;
  final String value;

  const _KpiCard({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 4),
            Text(
              value,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}
