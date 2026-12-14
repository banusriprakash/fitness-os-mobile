import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:health/health.dart';
import 'package:intl/intl.dart';

import '../../domain/engines/calc_engine.dart';
import '../../domain/models/domain_models.dart';
import 'wearable_service.dart';

class MobileHealthService extends WearableService {
  final Health _health = Health();
  bool _configured = false;

  static const List<HealthDataType> _desiredTypes = [
    HealthDataType.STEPS,
    HealthDataType.ACTIVE_ENERGY_BURNED,
    HealthDataType.DISTANCE_WALKING_RUNNING,
    HealthDataType.DISTANCE_DELTA,
    HealthDataType.HEART_RATE,
    HealthDataType.RESTING_HEART_RATE,
    HealthDataType.SLEEP_ASLEEP,
    HealthDataType.SLEEP_SESSION,
    HealthDataType.WORKOUT,
    HealthDataType.WEIGHT,
  ];

  @override
  bool get isSupportedOnPlatform => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  @override
  String get platformLabel => Platform.isIOS ? 'Apple HealthKit' : 'Android Health Connect';

  Future<void> _ensureConfigured() async {
    if (_configured) return;
    await _health.configure();
    _configured = true;
  }

  List<HealthDataType> _supportedTypes() {
    return _desiredTypes.where(_health.isDataTypeAvailable).toList();
  }

  @override
  Future<WearableConnectionStatus> checkAvailability() async {
    if (!isSupportedOnPlatform) return WearableConnectionStatus.webFallback;
    try {
      await _ensureConfigured();
      if (Platform.isAndroid) {
        final available = await _health.isHealthConnectAvailable();
        if (!available) return WearableConnectionStatus.healthConnectUnavailable;
      }
      final types = _supportedTypes();
      final has = await _health.hasPermissions(
        types,
        permissions: List.filled(types.length, HealthDataAccess.READ),
      );
      if (has == true) return WearableConnectionStatus.connected;
      if (Platform.isIOS) {
        // Apple HealthKit deliberately hides READ grant status (returns null);
        // keep disconnected/connectable cleanly without claiming denial.
        return WearableConnectionStatus.disconnected;
      }
      return WearableConnectionStatus.disconnected;
    } catch (_) {
      return WearableConnectionStatus.disconnected;
    }
  }

  @override
  Future<WearableConnectionStatus> requestPermissions() async {
    if (!isSupportedOnPlatform) return WearableConnectionStatus.webFallback;
    try {
      await _ensureConfigured();
      if (Platform.isAndroid) {
        final available = await _health.isHealthConnectAvailable();
        if (!available) return WearableConnectionStatus.healthConnectUnavailable;
      }
      final types = _supportedTypes();
      final granted = await _health.requestAuthorization(
        types,
        permissions: List.filled(types.length, HealthDataAccess.READ),
      );
      if (granted) return WearableConnectionStatus.connected;
      return WearableConnectionStatus.permissionDenied;
    } catch (_) {
      return WearableConnectionStatus.permissionDenied;
    }
  }

  @override
  Future<bool> openHealthConnectInstall() async {
    if (kIsWeb || !Platform.isAndroid) return false;
    try {
      await _ensureConfigured();
      await _health.installHealthConnect();
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<WearableSyncResult> fetchRangeSnapshots({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    if (!isSupportedOnPlatform) {
      return const WearableSyncResult(
        status: WearableConnectionStatus.webFallback,
        message: 'Watch Sync available on Android & iOS',
      );
    }

    try {
      await _ensureConfigured();
      if (Platform.isAndroid && !(await _health.isHealthConnectAvailable())) {
        return const WearableSyncResult(
          status: WearableConnectionStatus.healthConnectUnavailable,
          message: 'Health Connect is not installed or needs update on this Android device.',
        );
      }

      final types = _supportedTypes();
      if (Platform.isAndroid) {
        final has = await _health.hasPermissions(
          types,
          permissions: List.filled(types.length, HealthDataAccess.READ),
        );
        if (has != true) {
          final granted = await requestPermissions();
          if (granted != WearableConnectionStatus.connected) {
            return WearableSyncResult(
              status: granted,
              message: 'Health permissions were not granted.',
            );
          }
        }
      } else {
        // Ensure HealthKit sheet has been presented at least once cleanly.
        await _health.requestAuthorization(
          types,
          permissions: List.filled(types.length, HealthDataAccess.READ),
        );
      }

      final rangeStart = DateTime(startDate.year, startDate.month, startDate.day);
      final rangeEnd = DateTime(endDate.year, endDate.month, endDate.day, 23, 59, 59);
      final nowIso = DateTime.now().toUtc().toIso8601String();
      final fmt = DateFormat('yyyy-MM-dd');

      // Fetch non-step series in one batched query (sleep starts 6h prior to capture overnight sleep ending on rangeStart)
      final queryTypes = types.where((t) => t != HealthDataType.STEPS).toList();
      final points = queryTypes.isEmpty
          ? const <HealthDataPoint>[]
          : await _health.getHealthDataFromTypes(
              types: queryTypes,
              startTime: rangeStart.subtract(const Duration(hours: 6)),
              endTime: rangeEnd,
            );

      final snapshots = <WearableDailySnapshot>[];
      var cursor = rangeStart;
      while (!cursor.isAfter(rangeEnd)) {
        final dayKey = fmt.format(cursor);
        final dayStart = DateTime(cursor.year, cursor.month, cursor.day);
        final dayEnd = dayStart.add(const Duration(hours: 23, minutes: 59, seconds: 59));

        // 1. De-duplicated Steps across watch + phone via getTotalStepsInInterval
        int? totalSteps;
        try {
          totalSteps = await _health.getTotalStepsInInterval(dayStart, dayEnd);
        } catch (_) {
          totalSteps = null;
        }

        double activeKcal = 0.0;
        bool hasActiveKcal = false;
        double distMeters = 0.0;
        bool hasDist = false;
        final hrVals = <double>[];
        final rhrVals = <double>[];
        double sleepAsleepMins = 0.0;
        double sleepSessionMins = 0.0;
        double? latestWeightKg;
        DateTime? latestWeightDt;
        final workouts = <WearableWorkoutSummary>[];

        for (final p in points) {
          final inDay = !p.dateTo.isBefore(dayStart) && !p.dateFrom.isAfter(dayEnd);
          if (!inDay) continue;

          if (p.type == HealthDataType.ACTIVE_ENERGY_BURNED && p.value is NumericHealthValue) {
            activeKcal += (p.value as NumericHealthValue).numericValue.toDouble();
            hasActiveKcal = true;
          } else if ((p.type == HealthDataType.DISTANCE_WALKING_RUNNING ||
                  p.type == HealthDataType.DISTANCE_DELTA) &&
              p.value is NumericHealthValue) {
            distMeters += (p.value as NumericHealthValue).numericValue.toDouble();
            hasDist = true;
          } else if (p.type == HealthDataType.HEART_RATE && p.value is NumericHealthValue) {
            final hr = (p.value as NumericHealthValue).numericValue.toDouble();
            if (hr > 20 && hr < 250) hrVals.add(hr);
          } else if (p.type == HealthDataType.RESTING_HEART_RATE && p.value is NumericHealthValue) {
            final rhr = (p.value as NumericHealthValue).numericValue.toDouble();
            if (rhr > 25 && rhr < 200) rhrVals.add(rhr);
          } else if (p.type == HealthDataType.SLEEP_ASLEEP) {
            // Assign sleep to wake-up calendar day
            if (p.dateTo.year == dayStart.year &&
                p.dateTo.month == dayStart.month &&
                p.dateTo.day == dayStart.day) {
              sleepAsleepMins += p.dateTo.difference(p.dateFrom).inMinutes;
            }
          } else if (p.type == HealthDataType.SLEEP_SESSION) {
            if (p.dateTo.year == dayStart.year &&
                p.dateTo.month == dayStart.month &&
                p.dateTo.day == dayStart.day) {
              sleepSessionMins += p.dateTo.difference(p.dateFrom).inMinutes;
            }
          } else if (p.type == HealthDataType.WEIGHT && p.value is NumericHealthValue) {
            final w = (p.value as NumericHealthValue).numericValue.toDouble();
            if (w > 20 && (latestWeightDt == null || p.dateTo.isAfter(latestWeightDt))) {
              latestWeightKg = CalcEngine.roundExact(w, 1);
              latestWeightDt = p.dateTo;
            }
          } else if (p.type == HealthDataType.WORKOUT && p.value is WorkoutHealthValue) {
            final wv = p.value as WorkoutHealthValue;
            final durMins = p.dateTo.difference(p.dateFrom).inMinutes;
            workouts.add(WearableWorkoutSummary(
              type: wv.workoutActivityType.name.replaceAll('_', ' '),
              durationMinutes: durMins > 0 ? durMins : 0,
              caloriesKcal: (wv.totalEnergyBurned ?? 0).toDouble(),
              startedAtIso: p.dateFrom.toIso8601String(),
            ));
          }
        }

        final totalSleepMins = sleepAsleepMins > 0 ? sleepAsleepMins : sleepSessionMins;
        final double? sleepHrs = totalSleepMins > 0 ? CalcEngine.roundExact(totalSleepMins / 60.0, 2) : null;
        final int? avgHr = hrVals.isEmpty ? null : (hrVals.reduce((a, b) => a + b) / hrVals.length).round();
        final int? restHr = rhrVals.isEmpty ? null : (rhrVals.reduce((a, b) => a + b) / rhrVals.length).round();

        snapshots.add(WearableDailySnapshot(
          logDate: dayKey,
          steps: totalSteps,
          activeCaloriesKcal: hasActiveKcal ? CalcEngine.roundExact(activeKcal, 0) : null,
          distanceKm: hasDist ? CalcEngine.roundExact(distMeters / 1000.0, 2) : null,
          avgHeartRateBpm: avgHr,
          restingHeartRateBpm: restHr,
          sleepHrs: sleepHrs,
          weightKg: latestWeightKg,
          workouts: workouts,
          source: Platform.isIOS ? 'apple_healthkit' : 'health_connect',
          syncedAtIso: nowIso,
        ));

        cursor = cursor.add(const Duration(days: 1));
      }

      return WearableSyncResult(
        status: WearableConnectionStatus.connected,
        snapshots: snapshots,
        message: 'Synced ${snapshots.length} day(s) from $platformLabel',
      );
    } on UnsupportedError catch (e) {
      return WearableSyncResult(
        status: WearableConnectionStatus.healthConnectUnavailable,
        message: e.message,
      );
    } catch (e) {
      return WearableSyncResult(
        status: WearableConnectionStatus.disconnected,
        message: 'Wearable sync failed: $e',
      );
    }
  }
}
