// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/models/domain_models.dart';
import '../../providers/app_providers.dart';

Future<void> showConnectWatchModal(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640, maxHeight: 740),
        child: const ConnectWatchModalBody(),
      ),
    ),
  );
}

class ConnectWatchModalBody extends ConsumerStatefulWidget {
  const ConnectWatchModalBody({super.key});

  @override
  ConsumerState<ConnectWatchModalBody> createState() => _ConnectWatchModalBodyState();
}

class _ConnectWatchModalBodyState extends ConsumerState<ConnectWatchModalBody> {
  late final TextEditingController _fitbitClientIdCtrl;
  late final TextEditingController _stravaClientIdCtrl;
  late final TextEditingController _stravaProxyCtrl;
  late final TextEditingController _stravaSecretCtrl;
  late final TextEditingController _stepsCtrl;
  late final TextEditingController _kcalCtrl;
  late final TextEditingController _distCtrl;
  late final TextEditingController _sleepCtrl;
  late final TextEditingController _rhrCtrl;
  late final TextEditingController _weightCtrl;
  late final TextEditingController _importCtrl;

  bool _showStravaDevSecret = false;
  int _manualTab = 0; // 0: Form, 1: CSV/JSON
  String? _localFeedback;

  @override
  void initState() {
    super.initState();
    final ctrl = ref.read(fitnessControllerProvider.notifier);
    final selectedDate = ref.read(selectedDateProvider);
    final dateStr = DateFormat('yyyy-MM-dd').format(selectedDate);
    final existing = ref.read(fitnessControllerProvider).wearableForDate(dateStr);

    _fitbitClientIdCtrl = TextEditingController(text: ctrl.fitbitService.configuredClientId);
    _stravaClientIdCtrl = TextEditingController(text: ctrl.stravaService.configuredClientId);
    _stravaProxyCtrl = TextEditingController(text: ctrl.stravaService.configuredProxyUrl);
    _stravaSecretCtrl = TextEditingController(text: ctrl.stravaService.localDevSecret);
    _showStravaDevSecret = ctrl.stravaService.localDevSecret.isNotEmpty &&
        ctrl.stravaService.configuredProxyUrl.isEmpty;

    _stepsCtrl = TextEditingController(text: (existing?.steps ?? 7500).toString());
    _kcalCtrl = TextEditingController(text: (existing?.activeCaloriesKcal ?? 320).toString());
    _distCtrl = TextEditingController(text: (existing?.distanceKm ?? 5.4).toString());
    _sleepCtrl = TextEditingController(text: (existing?.sleepHrs ?? 7.5).toString());
    _rhrCtrl = TextEditingController(text: (existing?.restingHeartRateBpm ?? 58).toString());
    _weightCtrl = TextEditingController(text: existing?.weightKg?.toString() ?? '');
    _importCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _fitbitClientIdCtrl.dispose();
    _stravaClientIdCtrl.dispose();
    _stravaProxyCtrl.dispose();
    _stravaSecretCtrl.dispose();
    _stepsCtrl.dispose();
    _kcalCtrl.dispose();
    _distCtrl.dispose();
    _sleepCtrl.dispose();
    _rhrCtrl.dispose();
    _weightCtrl.dispose();
    _importCtrl.dispose();
    super.dispose();
  }

  (String, Color) _oauthBadge(BuildContext context, OAuthProviderStatus status) {
    final sem = context.sem;
    switch (status.state) {
      case OAuthConnectionState.connected:
        return ('Connected', sem.optimal);
      case OAuthConnectionState.reconnectRequired:
        return ('Reconnect Required', sem.warning);
      case OAuthConnectionState.disconnected:
        return ('Not Connected', sem.textSecondary);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(fitnessControllerProvider);
    final controller = ref.read(fitnessControllerProvider.notifier);
    final selectedDate = ref.watch(selectedDateProvider);
    final dateStr = DateFormat('yyyy-MM-dd').format(selectedDate);
    final sem = context.sem;
    final isNativeMobile = controller.wearableService.isSupportedOnPlatform;
    final redirectUri = controller.fitbitService.bridge.redirectUri;

    final (fitbitLabel, fitbitColor) = _oauthBadge(context, state.fitbitStatus);
    final (stravaLabel, stravaColor) = _oauthBadge(context, state.stravaStatus);

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: BoxDecoration(
              color: sem.subtleSurface,
              border: Border(bottom: BorderSide(color: sem.border)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: sem.badgeTint, shape: BoxShape.circle),
                  child: Icon(Icons.watch, color: sem.accent, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Connect Watch & Fitness Trackers',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                      Text(
                        isNativeMobile
                            ? 'Apple Watch • Wear OS • Galaxy Watch • Garmin • Fitbit • Amazfit'
                            : 'Chrome Web Sync via Fitbit PKCE, Strava OAuth 2.0 & Manual/CSV Import',
                        style: TextStyle(fontSize: 11, color: sem.textSecondary),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),

          // Body
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_localFeedback != null) ...[
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: sem.badgeTint,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: sem.accent.withValues(alpha: 0.35)),
                      ),
                      child: Text(_localFeedback!, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    ),
                  ],

                  // Mobile Health Connect / Apple HealthKit Card
                  if (isNativeMobile) ...[
                    _ProviderContainer(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.health_and_safety_outlined, color: sem.accent, size: 20),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  controller.wearableService.platformLabel,
                                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                                ),
                              ),
                              _StatusBadge(
                                label: state.wearableStatus == WearableConnectionStatus.connected
                                    ? 'Connected'
                                    : (state.wearableStatus == WearableConnectionStatus.healthConnectUnavailable
                                        ? 'Health Connect Missing'
                                        : 'Not Connected'),
                                color: state.wearableStatus == WearableConnectionStatus.connected
                                    ? sem.optimal
                                    : sem.warning,
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Reads de-duplicated Steps, Active Energy Burned, Distance, Resting HR, Sleep, Workouts & optional Weight.',
                            style: TextStyle(fontSize: 12, color: sem.textSecondary),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (state.wearableStatus == WearableConnectionStatus.healthConnectUnavailable)
                                FilledButton.icon(
                                  icon: const Icon(Icons.download, size: 16),
                                  label: const Text('Install Health Connect'),
                                  onPressed: () => controller.installHealthConnect(),
                                )
                              else
                                FilledButton.icon(
                                  icon: const Icon(Icons.link, size: 16),
                                  label: Text(
                                    state.wearableStatus == WearableConnectionStatus.connected
                                        ? 'Sync Now'
                                        : 'Link with ${controller.wearableService.platformLabel}',
                                  ),
                                  onPressed: state.wearableSyncing
                                      ? null
                                      : () => controller.requestWearablePermissionsAndSync(selectedDate),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ] else ...[
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: sem.badgeTint,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: sem.accent.withValues(alpha: 0.25)),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.info_outline, size: 18, color: sem.accent),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Direct Health Connect / Apple HealthKit runs on Android & iOS builds. In Chrome Web, sync live via Fitbit or Strava below (Redirect URI: $redirectUri) or enter activity manually.',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  // Option 1: Fitbit (Steps, HR, Sleep, Calories)
                  _ProviderContainer(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.directions_run_rounded, color: sem.accent, size: 20),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                '1. Fitbit (Steps, HR, Sleep, Calories)',
                                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                              ),
                            ),
                            _StatusBadge(label: fitbitLabel, color: fitbitColor),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Uses OAuth 2.0 Authorization Code + PKCE (S256). Zero client secret stored in code.',
                          style: TextStyle(fontSize: 11, color: sem.textSecondary),
                        ),
                        if (state.fitbitStatus.lastError != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            state.fitbitStatus.lastError!,
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: sem.danger),
                          ),
                        ],
                        const SizedBox(height: 10),
                        TextField(
                          controller: _fitbitClientIdCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Fitbit OAuth 2.0 Client ID',
                            hintText: 'Paste Fitbit Client ID (or pass --dart-define=FITBIT_CLIENT_ID=...)',
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (!state.fitbitStatus.isConnected)
                              FilledButton.icon(
                                icon: const Icon(Icons.login, size: 16),
                                label: Text(
                                  state.fitbitStatus.needsReconnect ? 'Reconnect Fitbit' : 'Connect Fitbit',
                                ),
                                onPressed: () {
                                  try {
                                    controller.startFitbitAuth(_fitbitClientIdCtrl.text);
                                  } catch (e) {
                                    setState(() => _localFeedback = e.toString());
                                  }
                                },
                              ),
                            if (state.fitbitStatus.isConnected) ...[
                              FilledButton.icon(
                                icon: const Icon(Icons.sync, size: 16),
                                label: const Text('Sync Now'),
                                onPressed: state.wearableSyncing
                                    ? null
                                    : () async {
                                        final r = await controller.syncFitbitOnly(selectedDate);
                                        if (mounted) setState(() => _localFeedback = r.message);
                                      },
                              ),
                              OutlinedButton.icon(
                                icon: const Icon(Icons.link_off, size: 16),
                                label: const Text('Disconnect'),
                                onPressed: () {
                                  controller.disconnectFitbit();
                                  setState(() => _localFeedback = 'Fitbit disconnected cleanly.');
                                },
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Option 2: Strava (Workouts, Runs, Rides, HR)
                  _ProviderContainer(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.pedal_bike_rounded, color: AppColors.coralPink, size: 20),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                '2. Strava (Workouts, Runs, Rides, HR)',
                                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                              ),
                            ),
                            _StatusBadge(label: stravaLabel, color: stravaColor),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Recommended: Configure a Token Exchange Proxy URL (see docs/strava_proxy.md). Deduplicates workouts by activity ID.',
                          style: TextStyle(fontSize: 11, color: sem.textSecondary),
                        ),
                        if (state.stravaStatus.lastError != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            state.stravaStatus.lastError!,
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: sem.danger),
                          ),
                        ],
                        const SizedBox(height: 10),
                        TextField(
                          controller: _stravaClientIdCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Strava Client ID',
                            hintText: 'e.g. 123456',
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _stravaProxyCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Token Exchange Proxy URL (Recommended)',
                            hintText: 'https://your-worker.workers.dev or Apps Script /exec URL',
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 6),
                        InkWell(
                          onTap: () => setState(() => _showStravaDevSecret = !_showStravaDevSecret),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _showStravaDevSecret ? Icons.expand_less : Icons.expand_more,
                                size: 16,
                                color: sem.textSecondary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Local-Only Dev Mode (Browser localStorage secret)',
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: sem.textSecondary),
                              ),
                            ],
                          ),
                        ),
                        if (_showStravaDevSecret) ...[
                          const SizedBox(height: 8),
                          TextField(
                            controller: _stravaSecretCtrl,
                            obscureText: true,
                            decoration: const InputDecoration(
                              labelText: 'Strava Client Secret (Local Browser Dev Only)',
                              hintText: 'Stored ONLY in browser localStorage, never committed to git',
                              isDense: true,
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (!state.stravaStatus.isConnected)
                              FilledButton.icon(
                                icon: const Icon(Icons.login, size: 16),
                                label: Text(
                                  state.stravaStatus.needsReconnect ? 'Reconnect Strava' : 'Connect Strava',
                                ),
                                onPressed: () {
                                  try {
                                    controller.startStravaAuth(
                                      clientId: _stravaClientIdCtrl.text,
                                      proxyUrl: _stravaProxyCtrl.text,
                                      localDevSecret: _stravaSecretCtrl.text,
                                    );
                                  } catch (e) {
                                    setState(() => _localFeedback = e.toString());
                                  }
                                },
                              ),
                            if (state.stravaStatus.isConnected) ...[
                              FilledButton.icon(
                                icon: const Icon(Icons.sync, size: 16),
                                label: const Text('Sync Now'),
                                onPressed: state.wearableSyncing
                                    ? null
                                    : () async {
                                        final r = await controller.syncStravaOnly(selectedDate);
                                        if (mounted) setState(() => _localFeedback = r.message);
                                      },
                              ),
                              OutlinedButton.icon(
                                icon: const Icon(Icons.link_off, size: 16),
                                label: const Text('Disconnect'),
                                onPressed: () {
                                  controller.disconnectStrava();
                                  setState(() => _localFeedback = 'Strava disconnected cleanly.');
                                },
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Option 3: Manual / CSV Import
                  _ProviderContainer(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '3. Manual / CSV Import',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            AppPill(
                              label: 'Manual Entry ($dateStr)',
                              selected: _manualTab == 0,
                              onTap: () => setState(() => _manualTab = 0),
                            ),
                            AppPill(
                              label: 'JSON / CSV Import',
                              selected: _manualTab == 1,
                              onTap: () => setState(() => _manualTab = 1),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (_manualTab == 0) ...[
                          Row(
                            children: [
                              Expanded(child: TextField(controller: _stepsCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Steps', isDense: true))),
                              const SizedBox(width: 8),
                              Expanded(child: TextField(controller: _kcalCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Active Calories', isDense: true))),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(child: TextField(controller: _distCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Distance (km)', isDense: true))),
                              const SizedBox(width: 8),
                              Expanded(child: TextField(controller: _sleepCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Sleep (hrs)', isDense: true))),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(child: TextField(controller: _rhrCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Resting HR (bpm)', isDense: true))),
                              const SizedBox(width: 8),
                              Expanded(child: TextField(controller: _weightCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Weight (kg opt.)', isDense: true))),
                            ],
                          ),
                          const SizedBox(height: 10),
                          FilledButton(
                            onPressed: () async {
                              await controller.saveManualWearableActivity(WearableDailySnapshot(
                                logDate: dateStr,
                                steps: int.tryParse(_stepsCtrl.text),
                                activeCaloriesKcal: double.tryParse(_kcalCtrl.text),
                                distanceKm: double.tryParse(_distCtrl.text),
                                sleepHrs: double.tryParse(_sleepCtrl.text),
                                restingHeartRateBpm: int.tryParse(_rhrCtrl.text),
                                weightKg: double.tryParse(_weightCtrl.text),
                                source: 'manual',
                                syncedAtIso: DateTime.now().toUtc().toIso8601String(),
                              ));
                              if (mounted) {
                                setState(() => _localFeedback = 'Saved manual wearable entry for $dateStr');
                              }
                            },
                            child: const Text('Save Manual Activity'),
                          ),
                        ] else ...[
                          TextField(
                            controller: _importCtrl,
                            maxLines: 4,
                            decoration: const InputDecoration(
                              labelText: 'Paste CSV or JSON rows',
                              hintText: 'date,steps,active_calories_kcal,distance_km,sleep_hrs,resting_hr\n2026-12-13,8420,350,6.2,7.5,58',
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            children: [
                              OutlinedButton(
                                onPressed: () {
                                  _importCtrl.text =
                                      'date,steps,active_calories_kcal,distance_km,sleep_hrs,resting_hr\n$dateStr,8420,350,6.2,7.5,58';
                                },
                                child: const Text('Fill Sample CSV Row'),
                              ),
                              FilledButton(
                                onPressed: () async {
                                  final cnt = await controller.importWearableText(_importCtrl.text, selectedDate);
                                  if (mounted) {
                                    setState(() => _localFeedback = cnt > 0
                                        ? 'Imported $cnt day(s) of activity'
                                        : 'Could not parse any valid rows');
                                  }
                                },
                                child: const Text('Import Rows'),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Calorie Double-Counting Safeguard & Weight Sync Toggles
                  _ProviderContainer(
                    child: Column(
                      children: [
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text(
                            'Add Watch Active Calories to Daily Budget',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                          ),
                          subtitle: const Text(
                            'OFF by default to prevent double-counting calories, since TDEE already includes your activity multiplier.',
                            style: TextStyle(fontSize: 11),
                          ),
                          value: state.config.addWatchCaloriesToBudget,
                          onChanged: (val) => controller.updateConfig(
                            state.config.copyWith(addWatchCaloriesToBudget: val),
                          ),
                        ),
                        const Divider(height: 8),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text(
                            'Sync Watch Weight to Body Stats',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                          ),
                          value: state.config.syncWatchWeightToBodyStats,
                          onChanged: (val) => controller.updateConfig(
                            state.config.copyWith(syncWatchWeightToBodyStats: val),
                          ),
                        ),
                      ],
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

class _ProviderContainer extends StatelessWidget {
  final Widget child;

  const _ProviderContainer({required this.child});

  @override
  Widget build(BuildContext context) {
    final sem = context.sem;
    return Material(
      color: sem.subtleSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: sem.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: SizedBox(width: double.infinity, child: child),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _StatusBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 7, height: 7, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 5),
          Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color)),
        ],
      ),
    );
  }
}
