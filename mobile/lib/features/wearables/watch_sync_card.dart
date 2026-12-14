// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/models/domain_models.dart';
import '../../providers/app_providers.dart';
import 'connect_watch_modal.dart';

class WatchSyncCard extends ConsumerWidget {
  const WatchSyncCard({super.key});

  String _formatLastSynced(DateTime? dt) {
    if (dt == null) return 'Not synced yet';
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Last synced: just now';
    if (diff.inMinutes < 60) return 'Last synced: ${diff.inMinutes} min ago';
    if (diff.inHours < 24) return 'Last synced: ${diff.inHours} hr ago';
    return 'Last synced: ${DateFormat('dd MMM HH:mm').format(dt)}';
  }

  (String, Color) _statusBadge(BuildContext context, WearableConnectionStatus status) {
    final sem = context.sem;
    switch (status) {
      case WearableConnectionStatus.connected:
        return ('Connected', sem.optimal);
      case WearableConnectionStatus.permissionDenied:
        return ('Permission Denied', sem.danger);
      case WearableConnectionStatus.healthConnectUnavailable:
        return ('Health Connect Missing', sem.warning);
      case WearableConnectionStatus.webFallback:
        return ('Watch Sync available on Android & iOS', sem.secondaryAccent);
      case WearableConnectionStatus.disconnected:
        return ('Not Connected', sem.textSecondary);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(fitnessControllerProvider);
    final controller = ref.read(fitnessControllerProvider.notifier);
    final selectedDate = ref.watch(selectedDateProvider);
    final dateStr = DateFormat('yyyy-MM-dd').format(selectedDate);

    final snap = state.wearableForDate(dateStr);
    final dailyMatches = state.dailyLogs.where((d) => d.logDate == dateStr);
    final daily = dailyMatches.isEmpty ? null : dailyMatches.first;

    final steps = snap?.steps ?? daily?.steps ?? 0;
    final stepsGoal = state.config.dailyStepsTarget > 0 ? state.config.dailyStepsTarget : 10000;
    final stepPct = (steps / stepsGoal).clamp(0.0, 1.0);

    final activeKcal = snap?.activeCaloriesKcal;
    final distanceKm = snap?.distanceKm;
    final restingHr = snap?.restingHeartRateBpm ?? daily?.restingHr;
    final avgHr = snap?.avgHeartRateBpm;
    final sleepHrs = snap?.sleepHrs ?? daily?.sleepHrs;
    final workouts = snap?.workouts ?? const <WearableWorkoutSummary>[];

    final (statusLabel, statusColor) = _statusBadge(context, state.wearableStatus);
    final providerLabel = state.wearableProviderBadge(dateStr);
    final numFmt = NumberFormat('#,##0');
    final sem = context.sem;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header + Status Pill + Sync Controls
            Wrap(
              spacing: 10,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(color: sem.badgeTint, shape: BoxShape.circle),
                      child: Icon(Icons.watch, color: sem.accent, size: 18),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Daily Activity & Watch Sync',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                        ),
                        Text(
                          'Connected devices • Health Connect & Apple HealthKit',
                          style: TextStyle(fontSize: 11, color: sem.textSecondary),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        statusLabel,
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: statusColor),
                      ),
                    ),
                    if (providerLabel != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: sem.badgeTint,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: sem.accent.withValues(alpha: 0.25)),
                        ),
                        child: Text(
                          providerLabel,
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: sem.accent),
                        ),
                      ),
                    Text(
                      _formatLastSynced(state.lastWearableSyncAt),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (state.wearableStatus == WearableConnectionStatus.healthConnectUnavailable)
                      FilledButton.tonalIcon(
                        icon: const Icon(Icons.download, size: 16),
                        label: const Text('Install Health Connect'),
                        onPressed: () => controller.installHealthConnect(),
                      )
                    else if (state.wearableStatus == WearableConnectionStatus.permissionDenied ||
                        state.wearableStatus == WearableConnectionStatus.disconnected)
                      FilledButton.icon(
                        icon: state.wearableSyncing
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Icon(Icons.link, size: 16),
                        label: const Text('Sync Now'),
                        onPressed: state.wearableSyncing
                            ? null
                            : () => controller.requestWearablePermissionsAndSync(selectedDate),
                      )
                    else if (state.wearableStatus == WearableConnectionStatus.connected)
                      FilledButton.icon(
                        icon: state.wearableSyncing
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Icon(Icons.sync, size: 16),
                        label: const Text('Sync Now'),
                        onPressed: state.wearableSyncing
                            ? null
                            : () => controller.syncWearables(anchorDate: selectedDate, force: true),
                      ),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.watch_outlined, size: 16),
                      label: const Text('Connect Watch'),
                      onPressed: () => showConnectWatchModal(context),
                    ),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.edit_note, size: 16),
                      label: Text(
                        state.wearableStatus == WearableConnectionStatus.webFallback
                            ? 'Manual / Import'
                            : 'Import / Edit',
                      ),
                      onPressed: () => _openManualOrImportDialog(
                        context,
                        ref,
                        selectedDate,
                        snap,
                      ),
                    ),
                  ],
                ),
              ],
            ),

            if (state.wearableMessage != null && state.wearableMessage!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                state.wearableMessage!,
                style: TextStyle(
                  fontSize: 12,
                  color: state.wearableStatus == WearableConnectionStatus.permissionDenied
                      ? sem.danger
                      : sem.textSecondary,
                ),
              ),
            ],
            const SizedBox(height: 12),

            // Steps Progress Bar
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${numFmt.format(steps)} / ${numFmt.format(stepsGoal)} steps',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                ),
                Text(
                  '${(stepPct * 100).round()}% of daily goal',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: stepPct >= 1.0 ? AppColors.optimal : AppColors.primaryAccent,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: stepPct,
                minHeight: 8,
                backgroundColor: sem.subtleSurface,
                color: stepPct >= 1.0 ? sem.optimal : sem.secondaryAccent,
              ),
            ),
            const SizedBox(height: 12),

            // Metrics Summary Pills
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _WatchMetricTile(
                  icon: Icons.local_fire_department_outlined,
                  label: 'Active Burn',
                  value: activeKcal != null ? '${activeKcal.truncate()} kcal' : '-',
                  color: AppColors.danger,
                ),
                _WatchMetricTile(
                  icon: Icons.route_outlined,
                  label: 'Distance',
                  value: distanceKm != null ? '$distanceKm km' : '-',
                  color: AppColors.primaryAccent,
                ),
                _WatchMetricTile(
                  icon: Icons.favorite_outline,
                  label: avgHr != null ? 'RHR / Avg HR' : 'Resting HR',
                  value: restingHr != null
                      ? '$restingHr${avgHr != null ? " / $avgHr" : ""} bpm'
                      : (avgHr != null ? '$avgHr bpm' : '-'),
                  color: AppColors.danger,
                ),
                _WatchMetricTile(
                  icon: Icons.bedtime_outlined,
                  label: 'Sleep',
                  value: sleepHrs != null ? '$sleepHrs hrs' : '-',
                  color: AppColors.primaryIndigo,
                ),
                if (snap?.weightKg != null)
                  _WatchMetricTile(
                    icon: Icons.monitor_weight_outlined,
                    label: 'Watch Weight',
                    value: '${snap!.weightKg} kg',
                    color: AppColors.optimal,
                  ),
              ],
            ),

            if (workouts.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                'SYNCED WATCH WORKOUTS',
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: sem.textSecondary),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final w in workouts)
                    Chip(
                      avatar: const Icon(Icons.directions_run, size: 15, color: AppColors.primaryIndigo),
                      label: Text('${w.type} • ${w.durationMinutes} min • ${w.caloriesKcal.truncate()} kcal'),
                    ),
                ],
              ),
            ],

            const Divider(height: 20),

            // Calorie Double-Counting Safeguard & Weight Sync Toggles
            Wrap(
              spacing: 16,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Switch(
                      value: state.config.addWatchCaloriesToBudget,
                      onChanged: (val) => controller.updateConfig(
                        state.config.copyWith(addWatchCaloriesToBudget: val),
                      ),
                    ),
                    const Flexible(
                      child: Text(
                        'Add Watch Active Calories to Daily Budget',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Tooltip(
                      message:
                          'Off by default to prevent double-counting calories, since your TDEE target already includes your daily activity multiplier.',
                      child: Icon(Icons.info_outline, size: 17, color: sem.textSecondary),
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Switch(
                      value: state.config.syncWatchWeightToBodyStats,
                      onChanged: (val) => controller.updateConfig(
                        state.config.copyWith(syncWatchWeightToBodyStats: val),
                      ),
                    ),
                    const Text(
                      'Sync Watch Weight to Body Stats',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openManualOrImportDialog(
    BuildContext context,
    WidgetRef ref,
    DateTime selectedDate,
    WearableDailySnapshot? existing,
  ) async {
    final stepsCtrl = TextEditingController(text: (existing?.steps ?? 7500).toString());
    final kcalCtrl = TextEditingController(text: (existing?.activeCaloriesKcal ?? 320).toString());
    final distCtrl = TextEditingController(text: (existing?.distanceKm ?? 5.4).toString());
    final sleepCtrl = TextEditingController(text: (existing?.sleepHrs ?? 7.5).toString());
    final rhrCtrl = TextEditingController(text: (existing?.restingHeartRateBpm ?? 58).toString());
    final weightCtrl = TextEditingController(text: existing?.weightKg?.toString() ?? '');
    final importCtrl = TextEditingController();
    int tab = 0; // 0: Manual, 1: JSON/CSV Import

    try {
      final dateStr = DateFormat('yyyy-MM-dd').format(selectedDate);
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setLocal) => AlertDialog(
            title: Text('Activity & Watch Data ($dateStr)'),
            content: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      children: [
                        AppPill(label: 'Manual Entry', selected: tab == 0, onTap: () => setLocal(() => tab = 0)),
                        AppPill(label: 'JSON / CSV Import', selected: tab == 1, onTap: () => setLocal(() => tab = 1)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (tab == 0) ...[
                      Row(
                        children: [
                          Expanded(child: TextField(controller: stepsCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Steps', isDense: true))),
                          const SizedBox(width: 8),
                          Expanded(child: TextField(controller: kcalCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Active Calories', isDense: true))),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(child: TextField(controller: distCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Distance (km)', isDense: true))),
                          const SizedBox(width: 8),
                          Expanded(child: TextField(controller: sleepCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Sleep (hrs)', isDense: true))),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(child: TextField(controller: rhrCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Resting HR (bpm)', isDense: true))),
                          const SizedBox(width: 8),
                          Expanded(child: TextField(controller: weightCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Weight (kg opt.)', isDense: true))),
                        ],
                      ),
                    ] else ...[
                      TextField(
                        controller: importCtrl,
                        maxLines: 5,
                        decoration: const InputDecoration(
                          labelText: 'Paste CSV or JSON rows',
                          hintText: 'date,steps,active_calories_kcal,distance_km,sleep_hrs,resting_hr\n2026-12-13,8420,350,6.2,7.5,58',
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextButton(
                        onPressed: () {
                          importCtrl.text =
                              'date,steps,active_calories_kcal,distance_km,sleep_hrs,resting_hr\n$dateStr,8420,350,6.2,7.5,58';
                        },
                        child: const Text('Fill Sample CSV Row'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(tab == 0 ? 'Save Activity' : 'Import Data'),
              ),
            ],
          ),
        ),
      );

      if (ok != true) return;
      final controller = ref.read(fitnessControllerProvider.notifier);
      if (tab == 0) {
        await controller.saveManualWearableActivity(WearableDailySnapshot(
          logDate: dateStr,
          steps: int.tryParse(stepsCtrl.text),
          activeCaloriesKcal: double.tryParse(kcalCtrl.text),
          distanceKm: double.tryParse(distCtrl.text),
          sleepHrs: double.tryParse(sleepCtrl.text),
          restingHeartRateBpm: int.tryParse(rhrCtrl.text),
          weightKg: double.tryParse(weightCtrl.text),
          source: 'manual',
          syncedAtIso: DateTime.now().toUtc().toIso8601String(),
        ));
      } else {
        final count = await controller.importWearableText(importCtrl.text, selectedDate);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(count > 0 ? 'Imported $count day(s) of activity' : 'Could not parse any rows')),
          );
        }
      }
    } finally {
      stepsCtrl.dispose();
      kcalCtrl.dispose();
      distCtrl.dispose();
      sleepCtrl.dispose();
      rhrCtrl.dispose();
      weightCtrl.dispose();
      importCtrl.dispose();
    }
  }
}

class _WatchMetricTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _WatchMetricTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final sem = context.sem;
    return Container(
      width: 162,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: sem.subtleSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: sem.border),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(color: sem.card, shape: BoxShape.circle),
            child: Icon(icon, size: 16, color: color),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: sem.textSecondary)),
                Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
