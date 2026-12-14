import 'package:fl_chart/fl_chart.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/engines/calc_engine.dart';
import '../../domain/models/domain_models.dart';
import '../../providers/app_providers.dart';

/// Module 6: Weekly Trends (52 Weeks) — Reference Image 10
class WeeklyTrendsModule extends ConsumerWidget {
  const WeeklyTrendsModule({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(fitnessControllerProvider);
    final dlByWeek = <int, List<DailyLogEntry>>{};
    final weightSpots = <FlSpot>[];

    for (final dl in state.dailyLogs) {
      final wk = ((dl.dayNumber - 1) ~/ 7) + 1;
      dlByWeek.putIfAbsent(wk, () => []).add(dl);
      if (dl.weightKg != null && dl.weightKg! > 0) {
        weightSpots.add(FlSpot(dl.dayNumber.toDouble(), dl.weightKg!));
      }
    }

    double? prevAvgW;
    final rows = <({int wk, double? avgW, double? trend, int workouts, double? avgSleep, double? avgSore})>[];
    for (int wk = 1; wk <= 52; wk++) {
      final items = dlByWeek[wk] ?? const [];
      final weights = items.where((x) => x.weightKg != null && x.weightKg! > 0).map((x) => x.weightKg!).toList();
      final sleeps = items.where((x) => x.sleepHrs != null && x.sleepHrs! > 0).map((x) => x.sleepHrs!).toList();
      final sores = items.where((x) => x.soreness != null).map((x) => x.soreness!.toDouble()).toList();
      final workouts = items.where((x) => x.workoutStatus == 'Completed').length;

      final avgW = weights.isEmpty ? null : CalcEngine.roundExact(weights.reduce((a, b) => a + b) / weights.length, 2);
      final delta = (avgW != null && prevAvgW != null) ? CalcEngine.roundExact(avgW - prevAvgW, 2) : null;
      if (avgW != null) prevAvgW = avgW;

      rows.add((
        wk: wk,
        avgW: avgW,
        trend: delta,
        workouts: workouts,
        avgSleep: sleeps.isEmpty ? null : CalcEngine.roundExact(sleeps.reduce((a, b) => a + b) / sleeps.length, 2),
        avgSore: sores.isEmpty ? null : CalcEngine.roundExact(sores.reduce((a, b) => a + b) / sores.length, 1),
      ));
    }

    return Column(
      children: [
        if (weightSpots.isNotEmpty)
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Bodyweight Trajectory (kg)', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 170,
                    child: LineChart(
                      LineChartData(
                        borderData: FlBorderData(show: false),
                        titlesData: const FlTitlesData(
                          topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                        ),
                        lineBarsData: [
                          LineChartBarData(spots: weightSpots, isCurved: true, color: AppColors.primaryAccent, barWidth: 3),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Weekly Trends (52 Weeks)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                Text('Aggregated 7-day biometric & workout rollups', style: TextStyle(fontSize: 12, color: context.sem.textSecondary)),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    columns: const [
                      DataColumn(label: Text('WEEK')),
                      DataColumn(label: Text('AVG WEIGHT (KG)')),
                      DataColumn(label: Text('TREND (KG)')),
                      DataColumn(label: Text('WORKOUTS DONE')),
                      DataColumn(label: Text('AVG SLEEP (HRS)')),
                      DataColumn(label: Text('AVG SORENESS')),
                    ],
                    rows: [
                      for (final r in rows)
                        DataRow(cells: [
                          DataCell(Text('Week ${r.wk}', style: const TextStyle(fontWeight: FontWeight.w600))),
                          DataCell(Text(r.avgW != null ? '${r.avgW}' : '-')),
                          DataCell(Text(r.wk == 1 ? 'Baseline' : (r.trend != null ? '${r.trend}' : '-'))),
                          DataCell(Text('${r.workouts} workouts')),
                          DataCell(Text(r.avgSleep != null ? '${r.avgSleep}' : '-')),
                          DataCell(Text(r.avgSore != null ? '${r.avgSore}' : '-')),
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

/// Module 7: Personal Records & 1-Year Milestones — Reference Image 11
class PersonalRecordsModule extends ConsumerWidget {
  const PersonalRecordsModule({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(fitnessControllerProvider);
    final weighted = state.dailyLogs.where((d) => d.weightKg != null && d.weightKg! > 0);
    final bw = weighted.isEmpty ? state.config.startWeightKg : weighted.last.weightKg!;

    String tier(double bench) {
      if (bench <= 0 || bw <= 0) return 'Pending Logs ⏳';
      final r = bench / bw;
      if (r >= 1.25) return 'Elite 🏆';
      if (r >= 1.0) return 'Advanced 🥇';
      if (r >= 0.75) return 'Intermediate 🟢';
      return 'Novice 🟡';
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Personal Records & 1-Year Milestones', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                      Text('Track compound lift Epley 1RM milestones against bodyweight ratios', style: TextStyle(fontSize: 12, color: context.sem.textSecondary)),
                    ],
                  ),
                ),
                FilledButton.tonal(
                  onPressed: () => ref.read(activeModuleProvider.notifier).state = 1,
                  child: const Text('Customize Routine Lifts'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (state.strengthBenchmarks.isEmpty)
              const Text('Tap Sync Now in the header to load your 13 milestone rows.')
            else
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  columns: const [
                    DataColumn(label: Text('MILESTONE')),
                    DataColumn(label: Text('DATE')),
                    DataColumn(label: Text('GOBLET SQUAT (KG)')),
                    DataColumn(label: Text('FLAT DB BENCH (KG)')),
                    DataColumn(label: Text('ONE-ARM ROW (KG)')),
                    DataColumn(label: Text('BENCH / BW')),
                    DataColumn(label: Text('STRENGTH TIER')),
                  ],
                  rows: [
                    for (final m in state.strengthBenchmarks)
                      DataRow(cells: [
                        DataCell(Text(m.milestoneLabel, style: const TextStyle(fontWeight: FontWeight.w600))),
                        DataCell(Text(m.milestoneDate)),
                        DataCell(Text('${m.gobletSquatMaxKg} kg')),
                        DataCell(Text('${m.flatBenchMaxKg} kg')),
                        DataCell(Text('${m.oneArmRowMaxKg} kg')),
                        DataCell(Text(m.flatBenchMaxKg > 0 ? '${CalcEngine.roundExact(m.flatBenchMaxKg / bw, 2)}x' : '-')),
                        DataCell(Text(tier(m.flatBenchMaxKg))),
                      ]),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Module 8: Body Stats (27 Biweekly Rows) — Reference Image 12
class BodyStatsModule extends ConsumerWidget {
  const BodyStatsModule({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(fitnessControllerProvider);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Body Stats (${state.bodyMeasurements.length} Checkpoints)', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                      Text('Biweekly tape measurements, V-Taper ratio, and YMCA Body Fat %', style: TextStyle(fontSize: 12, color: context.sem.textSecondary)),
                    ],
                  ),
                ),
                FilledButton.icon(
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('Log Tape Stats'),
                  onPressed: () => _openEdit(context, ref, null),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: const [
                  DataColumn(label: Text('WEEK')),
                  DataColumn(label: Text('DATE')),
                  DataColumn(label: Text('WEIGHT (KG)')),
                  DataColumn(label: Text('NAVEL (IN)')),
                  DataColumn(label: Text('CHEST (IN)')),
                  DataColumn(label: Text('R. BICEP (IN)')),
                  DataColumn(label: Text('R. THIGH (IN)')),
                  DataColumn(label: Text('V-TAPER')),
                  DataColumn(label: Text('EST. BF%')),
                  DataColumn(label: Text('ACTIONS')),
                ],
                rows: [
                  for (final bm in state.bodyMeasurements)
                    () {
                      final metrics = CalcEngine.calculateBodyMetrics(
                        weightKg: bm.weightKg ?? state.config.startWeightKg,
                        navelIn: bm.navelIn,
                        chestIn: bm.chestIn,
                      );
                      return DataRow(cells: [
                        DataCell(Text('Week ${bm.weekNumber}', style: const TextStyle(fontWeight: FontWeight.w600))),
                        DataCell(Text(bm.measuredDate)),
                        DataCell(Text(bm.weightKg?.toString() ?? '-')),
                        DataCell(Text(bm.navelIn?.toString() ?? '-')),
                        DataCell(Text(bm.chestIn?.toString() ?? '-')),
                        DataCell(Text(bm.rightBicepIn?.toString() ?? '-')),
                        DataCell(Text(bm.rightThighIn?.toString() ?? '-')),
                        DataCell(Text(metrics.vTaperRatio?.toString() ?? '-')),
                        DataCell(Text(metrics.bodyFatPct != null ? '${metrics.bodyFatPct}%' : '-')),
                        DataCell(IconButton(icon: const Icon(Icons.edit, size: 18), onPressed: () => _openEdit(context, ref, bm))),
                      ]);
                    }(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openEdit(BuildContext context, WidgetRef ref, BodyMeasurementEntry? existing) async {
    final navelCtrl = TextEditingController(text: existing?.navelIn?.toString() ?? '');
    final chestCtrl = TextEditingController(text: existing?.chestIn?.toString() ?? '');
    final bicepCtrl = TextEditingController(text: existing?.rightBicepIn?.toString() ?? '');
    final thighCtrl = TextEditingController(text: existing?.rightThighIn?.toString() ?? '');
    final dt = existing != null ? (DateTime.tryParse(existing.measuredDate) ?? DateTime.now()) : ref.read(selectedDateProvider);

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Edit Body Stats (${existing?.measuredDate ?? "Today"})'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: navelCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Navel (in)')),
            const SizedBox(height: 8),
            TextField(controller: chestCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Chest (in)')),
            const SizedBox(height: 8),
            TextField(controller: bicepCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Right Bicep (in)')),
            const SizedBox(height: 8),
            TextField(controller: thighCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Right Thigh (in)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );

    if (ok == true) {
      await ref.read(fitnessControllerProvider.notifier).addBodyMeasurement(
            date: dt,
            weightKg: existing?.weightKg,
            navelIn: double.tryParse(navelCtrl.text),
            chestIn: double.tryParse(chestCtrl.text),
            bicepIn: double.tryParse(bicepCtrl.text),
            thighIn: double.tryParse(thighCtrl.text),
          );
    }
  }
}

/// Module 9: Food & Supp Spend • Financial Dashboard — Reference Image 13
class FoodSpendModule extends ConsumerWidget {
  const FoodSpendModule({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(fitnessControllerProvider);
    final selectedDate = ref.watch(selectedDateProvider);
    final monthKey = '${selectedDate.year.toString().padLeft(4, '0')}-${selectedDate.month.toString().padLeft(2, '0')}';

    final monthEntries = state.budgetEntries.where((e) => e.monthKey == monthKey).toList();
    final summary = CalcEngine.calculateBudgetSummary(monthEntries, cap: state.config.monthlyGroceryCapInr);
    final ytdTotal = CalcEngine.roundExact(state.budgetEntries.fold(0.0, (s, e) => s + e.amountInr), 2);
    final totalProtG = state.dailyLogs.fold(0.0, (s, d) => s + (d.proteinTakenG ?? 0.0));
    final protRoi = (ytdTotal > 0 && totalProtG > 0) ? CalcEngine.roundExact((ytdTotal / totalProtG) * 100.0, 2) : 0.0;

    final startDt = DateTime.tryParse(state.config.programStartDate) ?? DateTime(2026, 12, 12);
    final cap = state.config.monthlyGroceryCapInr;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Financial Hero Banner
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(colors: [context.sem.heroGradientStart, context.sem.heroGradientEnd]),
          ),
          child: Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Food & Supp Spend • Financial Dashboard', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                    SizedBox(height: 2),
                    Text('52-week grocery & supplement tracker with monthly ₹6,000 non-supplement reset & Protein ROI', style: TextStyle(color: Color(0xFFCBD5E1), fontSize: 12)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              FilledButton.icon(
                icon: const Icon(Icons.add, size: 16),
                label: const Text('+ Log Expense'),
                onPressed: () => _openLogExpenseDialog(context, ref, selectedDate),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 3 KPI Cards: Budget Health, Total Spent (YTD), Protein ROI
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            SizedBox(
              width: 310,
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('BUDGET HEALTH ($monthKey)', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                          Chip(label: Text(summary.status, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700))),
                        ],
                      ),
                      Text('₹${summary.remainingInr.toStringAsFixed(2)}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      LinearProgressIndicator(
                        value: (summary.utilizationPct / 100.0).clamp(0.0, 1.0),
                        minHeight: 7,
                        color: summary.status == 'OVER BUDGET' ? AppColors.danger : AppColors.optimal,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            SizedBox(
              width: 260,
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('TOTAL SPENT (YTD)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      Text('₹${ytdTotal.toStringAsFixed(2)}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                      Text('Whey excluded from ₹${cap.truncate()} cap', style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ),
              ),
            ),
            SizedBox(
              width: 260,
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('PROTEIN ROI', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      Text('₹${protRoi.toStringAsFixed(2)} / 100g', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.optimal)),
                      Text('Efficiency per 100g protein consumed', style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // 52-Week Financial & Protein ROI Ledger Table
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('52-Week Financial & Protein ROI Ledger', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    columns: const [
                      DataColumn(label: Text('WEEK')),
                      DataColumn(label: Text('ANCHOR DATE')),
                      DataColumn(label: Text('CHICKEN (₹)')),
                      DataColumn(label: Text('EGGS (₹)')),
                      DataColumn(label: Text('OATS/RICE (₹)')),
                      DataColumn(label: Text('WHEY (₹)')),
                      DataColumn(label: Text('MISC (₹)')),
                      DataColumn(label: Text('TOTAL SPENT')),
                      DataColumn(label: Text('MONTHLY REM.')),
                    ],
                    rows: [
                      for (int wk = 1; wk <= 52; wk++)
                        () {
                          final anchor = startDt.add(Duration(days: (wk - 1) * 7));
                          final anchorStr = '${anchor.year}-${anchor.month.toString().padLeft(2, '0')}-${anchor.day.toString().padLeft(2, '0')}';
                          final wkItems = state.budgetEntries.where((b) => b.weekNumber == wk).toList();
                          double sumCat(String key) => wkItems
                              .where((b) => b.category.toLowerCase().contains(key))
                              .fold(0.0, (s, b) => s + b.amountInr);
                          final ch = sumCat('chicken');
                          final eg = sumCat('egg');
                          final oa = sumCat('oats');
                          final wh = sumCat('whey');
                          final mi = sumCat('misc');
                          final tot = ch + eg + oa + wh + mi;
                          final rem = cap + wh - tot;
                          return DataRow(cells: [
                            DataCell(Text('Week $wk', style: const TextStyle(fontWeight: FontWeight.w600))),
                            DataCell(Text(anchorStr)),
                            DataCell(Text(ch > 0 ? '₹${ch.toStringAsFixed(0)}' : '-')),
                            DataCell(Text(eg > 0 ? '₹${eg.toStringAsFixed(0)}' : '-')),
                            DataCell(Text(oa > 0 ? '₹${oa.toStringAsFixed(0)}' : '-')),
                            DataCell(Text(wh > 0 ? '₹${wh.toStringAsFixed(0)}' : '-')),
                            DataCell(Text(mi > 0 ? '₹${mi.toStringAsFixed(0)}' : '-')),
                            DataCell(Text('₹${tot.toStringAsFixed(0)}')),
                            DataCell(Text('₹${rem.toStringAsFixed(2)}', style: const TextStyle(color: AppColors.optimal, fontWeight: FontWeight.w600))),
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

  Future<void> _openLogExpenseDialog(BuildContext context, WidgetRef ref, DateTime selectedDate) async {
    final amtCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    String cat = 'Chicken (₹)';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Log Grocery / Supplement Expense'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: cat,
                decoration: const InputDecoration(labelText: 'Category'),
                items: const ['Chicken (₹)', 'Eggs (₹)', 'Oats/Rice (₹)', 'Whey (₹)', 'Misc (₹)']
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (v) => setLocal(() => cat = v ?? 'Chicken (₹)'),
              ),
              const SizedBox(height: 8),
              TextField(controller: amtCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Amount (₹)')),
              const SizedBox(height: 8),
              TextField(controller: noteCtrl, decoration: const InputDecoration(labelText: 'Note (Optional)')),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
          ],
        ),
      ),
    );

    if (ok == true) {
      final amt = double.tryParse(amtCtrl.text) ?? 0.0;
      if (amt > 0) {
        await ref.read(fitnessControllerProvider.notifier).addBudgetEntry(
              date: selectedDate,
              category: cat,
              amountInr: amt,
              note: noteCtrl.text.trim(),
            );
      }
    }
  }
}
