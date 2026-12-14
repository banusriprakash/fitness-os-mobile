// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/engines/calc_engine.dart';
import '../../providers/app_providers.dart';

class MoreScreen extends ConsumerStatefulWidget {
  const MoreScreen({super.key});

  @override
  ConsumerState<MoreScreen> createState() => _MoreScreenState();
}

class _MoreScreenState extends ConsumerState<MoreScreen> {
  final _navelCtrl = TextEditingController();
  final _chestCtrl = TextEditingController();
  final _bicepCtrl = TextEditingController();
  final _thighCtrl = TextEditingController();

  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  String _budgetCat = 'Chicken (₹)';

  @override
  void dispose() {
    _navelCtrl.dispose();
    _chestCtrl.dispose();
    _bicepCtrl.dispose();
    _thighCtrl.dispose();
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(fitnessControllerProvider);
    final selectedDate = ref.watch(selectedDateProvider);
    final themeMode = ref.watch(themeModeProvider);
    final monthKey = DateFormat('yyyy-MM').format(selectedDate);

    final monthEntries = state.budgetEntries.where((e) => e.monthKey == monthKey).toList();
    final budgetSummary = CalcEngine.calculateBudgetSummary(
      monthEntries,
      cap: state.config.monthlyGroceryCapInr,
    );

    final weightedLogs = state.dailyLogs.where((d) => d.weightKg != null && d.weightKg! > 0);
    final latestWeight = weightedLogs.isEmpty ? state.config.startWeightKg : weightedLogs.last.weightKg!;

    final latestBm = state.bodyMeasurements.isEmpty ? null : state.bodyMeasurements.last;
    final baselineBm = state.bodyMeasurements.isEmpty ? null : state.bodyMeasurements.first;
    final bodyMetrics = CalcEngine.calculateBodyMetrics(
      weightKg: latestBm?.weightKg ?? latestWeight,
      navelIn: latestBm?.navelIn,
      chestIn: latestBm?.chestIn,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Body, Budget & Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 1. Body Measurements Tracker
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Body Measurements (in)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Text(
                    'V-Taper: ${bodyMetrics.vTaperRatio ?? "-"} • Est. BF%: ${bodyMetrics.bodyFatPct != null ? "${bodyMetrics.bodyFatPct}%" : "-"}'
                    '${(latestBm?.navelIn != null && baselineBm?.navelIn != null) ? " • Navel Δ: ${CalcEngine.roundExact(latestBm!.navelIn! - baselineBm!.navelIn!, 2)} in" : ""}',
                    style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.primaryAccent),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: TextField(controller: _navelCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Navel (in)'))),
                      const SizedBox(width: 8),
                      Expanded(child: TextField(controller: _chestCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Chest (in)'))),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: TextField(controller: _bicepCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'R. Bicep (in)'))),
                      const SizedBox(width: 8),
                      Expanded(child: TextField(controller: _thighCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'R. Thigh (in)'))),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.tonal(
                      onPressed: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        await ref.read(fitnessControllerProvider.notifier).addBodyMeasurement(
                              date: selectedDate,
                              weightKg: latestWeight,
                              navelIn: double.tryParse(_navelCtrl.text),
                              chestIn: double.tryParse(_chestCtrl.text),
                              bicepIn: double.tryParse(_bicepCtrl.text),
                              thighIn: double.tryParse(_thighCtrl.text),
                            );
                        if (mounted) {
                          messenger.showSnackBar(
                            const SnackBar(content: Text('Body measurement saved')),
                          );
                        }
                      },
                      child: const Text('Save Measurements'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // 2. Monthly Food & Supplement Budget Tracker
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Food & Supp Budget ($monthKey)', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                      Chip(label: Text('${budgetSummary.status} (${budgetSummary.utilizationPct}%)')),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Groceries: ₹${budgetSummary.nonSupplementSpentInr.toStringAsFixed(0)} / ₹${budgetSummary.capInr.toStringAsFixed(0)} • Remaining: ₹${budgetSummary.remainingInr.toStringAsFixed(0)} (Whey: ₹${budgetSummary.wheySpentInr.toStringAsFixed(0)})',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: (budgetSummary.utilizationPct / 100.0).clamp(0.0, 1.0),
                      minHeight: 8,
                      color: budgetSummary.status == 'OVER BUDGET' ? AppColors.danger : AppColors.optimal,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _budgetCat,
                          decoration: const InputDecoration(labelText: 'Category'),
                          items: const ['Chicken (₹)', 'Eggs (₹)', 'Oats/Rice (₹)', 'Whey (₹)', 'Misc (₹)']
                              .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                              .toList(),
                          onChanged: (v) => setState(() => _budgetCat = v ?? 'Chicken (₹)'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _amountCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'Amount (₹)'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(controller: _noteCtrl, decoration: const InputDecoration(labelText: 'Note (Optional)')),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () async {
                        final amt = double.tryParse(_amountCtrl.text) ?? 0.0;
                        if (amt <= 0) return;
                        await ref.read(fitnessControllerProvider.notifier).addBudgetEntry(
                              date: selectedDate,
                              category: _budgetCat,
                              amountInr: amt,
                              note: _noteCtrl.text.trim(),
                            );
                        _amountCtrl.clear();
                        _noteCtrl.clear();
                      },
                      child: const Text('Log Expense'),
                    ),
                  ),
                  if (budgetSummary.byCategory.isNotEmpty) ...[
                    const Divider(height: 20),
                    for (final entry in budgetSummary.byCategory.entries)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(entry.key),
                          Text('₹${entry.value.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.w600)),
                        ],
                      ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // 3. Settings & Sync
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Settings & Offline Sync', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Dark Mode (Optional)'),
                    subtitle: const Text('Light theme is the high-contrast default'),
                    value: themeMode == ThemeMode.dark,
                    onChanged: (dark) {
                      final nextMode = dark ? ThemeMode.dark : ThemeMode.light;
                      ref.read(themeModeProvider.notifier).state = nextMode;
                      ref.read(fitnessControllerProvider.notifier).setThemeMode(nextMode);
                    },
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('Queued Offline Mutations: ${state.pendingSyncCount}'),
                    subtitle: Text(
                      state.lastSyncedAt != null
                          ? 'Last synced: ${DateFormat.Hm().format(state.lastSyncedAt!)}'
                          : (state.syncError ?? 'Tap Sync Now to connect to FastAPI'),
                    ),
                    trailing: FilledButton.icon(
                      icon: const Icon(Icons.sync),
                      label: const Text('Sync Now'),
                      onPressed: () => ref.read(fitnessControllerProvider.notifier).syncNow(),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.tune),
                          label: const Text('Edit Targets'),
                          onPressed: () => _openTargetsDialog(context, ref, state),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.download),
                          label: const Text('JSON Backup'),
                          onPressed: () {
                            final jsonStr = ref.read(fitnessControllerProvider.notifier).exportBackupJson();
                            showDialog<void>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('JSON Backup Snapshot'),
                                content: SingleChildScrollView(child: SelectableText(jsonStr)),
                                actions: [
                                  TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openTargetsDialog(BuildContext context, WidgetRef ref, FitnessState state) async {
    final kcalCtrl = TextEditingController(text: state.config.kcalTarget.truncate().toString());
    final protCtrl = TextEditingController(text: state.config.proteinTargetG.truncate().toString());
    final carbsCtrl = TextEditingController(text: state.config.carbsTargetG.truncate().toString());
    final fatCtrl = TextEditingController(text: state.config.fatTargetG.truncate().toString());
    final capCtrl = TextEditingController(text: state.config.monthlyGroceryCapInr.truncate().toString());
    final targetWCtrl = TextEditingController(text: state.config.targetWeightKg.toString());
    final urlCtrl = TextEditingController(text: ref.read(apiBaseUrlProvider));

    final save = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Global Targets & API Config'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: urlCtrl, decoration: const InputDecoration(labelText: 'FastAPI Base URL')),
              const SizedBox(height: 8),
              TextField(controller: kcalCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Calories Target (kcal)')),
              const SizedBox(height: 8),
              TextField(controller: protCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Protein Target (g)')),
              const SizedBox(height: 8),
              TextField(controller: carbsCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Carbs Target (g)')),
              const SizedBox(height: 8),
              TextField(controller: fatCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Fat Target (g)')),
              const SizedBox(height: 8),
              TextField(controller: targetWCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Target Weight (kg)')),
              const SizedBox(height: 8),
              TextField(controller: capCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Monthly Grocery Cap (₹)')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );

    if (save == true) {
      ref.read(apiBaseUrlProvider.notifier).state = urlCtrl.text.trim();
      await ref.read(fitnessControllerProvider.notifier).updateConfig(
            state.config.copyWith(
              kcalTarget: double.tryParse(kcalCtrl.text) ?? state.config.kcalTarget,
              proteinTargetG: double.tryParse(protCtrl.text) ?? state.config.proteinTargetG,
              carbsTargetG: double.tryParse(carbsCtrl.text) ?? state.config.carbsTargetG,
              fatTargetG: double.tryParse(fatCtrl.text) ?? state.config.fatTargetG,
              targetWeightKg: double.tryParse(targetWCtrl.text) ?? state.config.targetWeightKg,
              monthlyGroceryCapInr: double.tryParse(capCtrl.text) ?? state.config.monthlyGroceryCapInr,
            ),
          );
    }
  }
}
