import 'dart:convert';

import 'package:intl/intl.dart';

import '../../domain/models/domain_models.dart';

abstract class WearableService {
  bool get isSupportedOnPlatform;
  String get platformLabel;

  Future<WearableConnectionStatus> checkAvailability();

  Future<WearableConnectionStatus> requestPermissions();

  Future<bool> openHealthConnectInstall();

  Future<WearableSyncResult> fetchRangeSnapshots({
    required DateTime startDate,
    required DateTime endDate,
  });

  Future<WearableSyncResult> fetchDaySnapshot(DateTime date) {
    final dayStart = DateTime(date.year, date.month, date.day);
    return fetchRangeSnapshots(startDate: dayStart, endDate: dayStart);
  }
}

class WearableImportParser {
  static String fmtDate(DateTime dt) => DateFormat('yyyy-MM-dd').format(dt);

  /// Parses JSON (object or list) or CSV (`date,steps,active_calories_kcal,distance_km,sleep_hrs,resting_hr,weight_kg`).
  static List<WearableDailySnapshot> parseSnapshots(
    String rawText, {
    String defaultDate = '',
    String source = 'import',
  }) {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty) return const [];
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final fallbackDate = defaultDate.isNotEmpty ? defaultDate : fmtDate(DateTime.now());

    if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
      final decoded = jsonDecode(trimmed);
      final List<dynamic> list = decoded is List ? decoded : <dynamic>[decoded];
      final out = <WearableDailySnapshot>[];
      for (final item in list) {
        if (item is! Map) continue;
        final m = Map<String, dynamic>.from(item);
        final rawDate = (m['log_date'] ?? m['date'] ?? fallbackDate).toString().trim();
        if (rawDate.isEmpty) continue;
        out.add(WearableDailySnapshot(
          logDate: rawDate,
          steps: _toInt(m['steps']),
          activeCaloriesKcal: _toDouble(m['active_calories_kcal'] ?? m['active_kcal'] ?? m['calories']),
          distanceKm: _toDouble(m['distance_km'] ?? m['distance']),
          avgHeartRateBpm: _toInt(m['avg_heart_rate_bpm'] ?? m['avg_hr']),
          restingHeartRateBpm: _toInt(m['resting_heart_rate_bpm'] ?? m['resting_hr']),
          sleepHrs: _toDouble(m['sleep_hrs'] ?? m['sleep']),
          weightKg: _toDouble(m['weight_kg'] ?? m['weight']),
          source: (m['source'] as String?) ?? source,
          syncedAtIso: nowIso,
        ));
      }
      return out;
    }

    // CSV parsing
    final lines = trimmed
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    if (lines.isEmpty) return const [];

    final firstCols = lines.first.split(',').map((c) => c.trim().toLowerCase()).toList();
    final hasHeader = firstCols.any((c) => c.contains('date') || c.contains('step'));
    final headers = hasHeader
        ? firstCols
        : const ['date', 'steps', 'active_calories_kcal', 'distance_km', 'sleep_hrs', 'resting_hr', 'weight_kg'];
    final dataLines = hasHeader ? lines.skip(1) : lines;

    int colIdx(List<String> candidates) {
      for (final c in candidates) {
        final idx = headers.indexWhere((h) => h == c || h.contains(c));
        if (idx >= 0) return idx;
      }
      return -1;
    }

    final iDate = colIdx(['log_date', 'date']);
    final iSteps = colIdx(['steps', 'step']);
    final iCal = colIdx(['active_calories_kcal', 'active_kcal', 'calories', 'kcal']);
    final iDist = colIdx(['distance_km', 'distance']);
    final iSleep = colIdx(['sleep_hrs', 'sleep']);
    final iRhr = colIdx(['resting_hr', 'resting_heart_rate', 'rhr']);
    final iHr = colIdx(['avg_hr', 'heart_rate']);
    final iWeight = colIdx(['weight_kg', 'weight']);

    final out = <WearableDailySnapshot>[];
    for (final line in dataLines) {
      final parts = line.split(',').map((p) => p.trim()).toList();
      if (parts.isEmpty) continue;
      String? at(int idx) => (idx >= 0 && idx < parts.length && parts[idx].isNotEmpty) ? parts[idx] : null;
      final d = at(iDate) ?? fallbackDate;
      out.add(WearableDailySnapshot(
        logDate: d,
        steps: _toInt(at(iSteps)),
        activeCaloriesKcal: _toDouble(at(iCal)),
        distanceKm: _toDouble(at(iDist)),
        sleepHrs: _toDouble(at(iSleep)),
        restingHeartRateBpm: _toInt(at(iRhr)),
        avgHeartRateBpm: _toInt(at(iHr)),
        weightKg: _toDouble(at(iWeight)),
        source: source,
        syncedAtIso: nowIso,
      ));
    }
    return out;
  }

  static int? _toInt(dynamic v) {
    if (v == null) return null;
    if (v is num) return v.toInt();
    return int.tryParse(v.toString().trim());
  }

  static double? _toDouble(dynamic v) {
    if (v == null) return null;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString().trim());
  }
}
