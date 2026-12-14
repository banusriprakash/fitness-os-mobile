import 'dart:convert';
import 'dart:math';

import 'package:dio/dio.dart';

import '../../domain/engines/calc_engine.dart';
import '../../domain/models/domain_models.dart';
import 'web_oauth_bridge.dart';

class StravaWebService {
  static const String envClientId = String.fromEnvironment('STRAVA_CLIENT_ID');
  static const String envProxyUrl = String.fromEnvironment('STRAVA_PROXY_URL');

  static const _kClientId = 'strava_client_id';
  static const _kProxyUrl = 'strava_proxy_url';
  static const _kDevSecret = 'strava_local_dev_secret';
  static const _kState = 'strava_oauth_state';
  static const _kAccessToken = 'strava_access_token';
  static const _kRefreshToken = 'strava_refresh_token';
  static const _kExpiresAt = 'strava_expires_at';
  static const _kAthleteName = 'strava_athlete_name';
  static const _kReconnect = 'strava_reconnect_required';
  static const _kLastErr = 'strava_last_error';

  final WebOAuthBridge bridge;
  final Dio _dio;

  StravaWebService({
    WebOAuthBridge? bridge,
    Dio? dio,
  })  : bridge = bridge ?? createWebOAuthBridge(),
        _dio = dio ?? Dio(BaseOptions(connectTimeout: const Duration(seconds: 12), receiveTimeout: const Duration(seconds: 12)));

  String get configuredClientId {
    final s = bridge.getItem(_kClientId)?.trim() ?? '';
    return s.isNotEmpty ? s : envClientId.trim();
  }

  String get configuredProxyUrl {
    final s = bridge.getItem(_kProxyUrl)?.trim() ?? '';
    return s.isNotEmpty ? s : envProxyUrl.trim();
  }

  String get localDevSecret => bridge.getItem(_kDevSecret)?.trim() ?? '';

  void saveConfig({
    String? clientId,
    String? proxyUrl,
    String? localDevSecret,
  }) {
    if (clientId != null) {
      final v = clientId.trim();
      v.isEmpty ? bridge.removeItem(_kClientId) : bridge.setItem(_kClientId, v);
    }
    if (proxyUrl != null) {
      final v = proxyUrl.trim();
      v.isEmpty ? bridge.removeItem(_kProxyUrl) : bridge.setItem(_kProxyUrl, v);
    }
    if (localDevSecret != null) {
      final v = localDevSecret.trim();
      v.isEmpty ? bridge.removeItem(_kDevSecret) : bridge.setItem(_kDevSecret, v);
    }
  }

  OAuthProviderStatus getStatus() {
    final token = bridge.getItem(_kAccessToken);
    final reconnect = bridge.getItem(_kReconnect) == 'true';
    final exp = int.tryParse(bridge.getItem(_kExpiresAt) ?? '');
    final OAuthConnectionState connState;
    if (reconnect) {
      connState = OAuthConnectionState.reconnectRequired;
    } else if (token != null && token.isNotEmpty) {
      connState = OAuthConnectionState.connected;
    } else {
      connState = OAuthConnectionState.disconnected;
    }

    return OAuthProviderStatus(
      provider: 'strava',
      state: connState,
      clientId: configuredClientId,
      proxyUrl: configuredProxyUrl,
      hasLocalDevSecret: localDevSecret.isNotEmpty,
      expiresAtEpochSec: exp,
      accountLabel: bridge.getItem(_kAthleteName),
      lastError: bridge.getItem(_kLastErr),
    );
  }

  static String _generateState([Random? rng]) {
    final r = rng ?? Random.secure();
    final bytes = List<int>.generate(16, (_) => r.nextInt(256));
    return 'strava_${base64UrlEncode(bytes).replaceAll('=', '')}';
  }

  void startAuth({
    String? clientIdOverride,
    String? proxyUrlOverride,
    String? localDevSecretOverride,
  }) {
    saveConfig(
      clientId: clientIdOverride,
      proxyUrl: proxyUrlOverride,
      localDevSecret: localDevSecretOverride,
    );
    final cid = configuredClientId;
    if (cid.isEmpty) {
      throw StateError('Strava Client ID is required.');
    }
    if (configuredProxyUrl.isEmpty && localDevSecret.isEmpty) {
      throw StateError('Provide a Token Exchange Proxy URL (recommended) or Local Dev Client Secret.');
    }

    final state = _generateState();
    bridge.setItem(_kState, state);
    bridge.removeItem(_kLastErr);

    final uri = Uri.https('www.strava.com', '/oauth/authorize', {
      'client_id': cid,
      'response_type': 'code',
      'redirect_uri': bridge.redirectUri,
      'approval_prompt': 'auto',
      'scope': 'read,activity:read_all',
      'state': state,
    });
    bridge.navigateToAuthUrl(uri.toString());
  }

  Future<bool> handleCallbackIfPresent(Map<String, String> query) async {
    final code = query['code'];
    final state = query['state'] ?? '';
    final error = query['error'];

    if (!state.startsWith('strava_')) return false;

    final expectedState = bridge.getItem(_kState);
    bridge.removeItem(_kState);
    bridge.clearUrlQueryParams();

    if (error != null && error.isNotEmpty) {
      bridge.setItem(_kLastErr, 'Strava authorization declined: $error');
      bridge.setItem(_kReconnect, 'true');
      return false;
    }

    if (code == null || code.isEmpty || expectedState == null || expectedState != state) {
      bridge.setItem(_kLastErr, 'Invalid or expired Strava OAuth state parameter.');
      bridge.setItem(_kReconnect, 'true');
      return false;
    }

    try {
      final data = await _exchangeToken(grantType: 'authorization_code', code: code);
      if (data == null) return false;
      _persistTokenResponse(data);
      return true;
    } catch (e) {
      bridge.setItem(_kLastErr, 'Strava token exchange failed: $e');
      bridge.setItem(_kReconnect, 'true');
      return false;
    }
  }

  Future<Map<String, dynamic>?> _exchangeToken({
    required String grantType,
    String? code,
    String? refreshToken,
  }) async {
    final proxy = configuredProxyUrl;
    if (proxy.isNotEmpty) {
      final resp = await _dio.post<Map<String, dynamic>>(
        proxy,
        data: {
          'grant_type': grantType,
          'client_id': configuredClientId,
          'redirect_uri': bridge.redirectUri,
          if (code != null) 'code': code,
          if (refreshToken != null) 'refresh_token': refreshToken,
        },
        options: Options(contentType: Headers.jsonContentType),
      );
      return resp.data;
    }

    final secret = localDevSecret;
    final cid = configuredClientId;
    if (cid.isEmpty || secret.isEmpty) {
      bridge.setItem(_kReconnect, 'true');
      bridge.setItem(_kLastErr, 'Strava requires a Token Exchange Proxy URL or Local Dev Secret.');
      return null;
    }

    final resp = await _dio.post<Map<String, dynamic>>(
      'https://www.strava.com/oauth/token',
      data: {
        'client_id': cid,
        'client_secret': secret,
        'grant_type': grantType,
        if (code != null) 'code': code,
        if (refreshToken != null) 'refresh_token': refreshToken,
      },
      options: Options(contentType: Headers.jsonContentType),
    );
    return resp.data;
  }

  void _persistTokenResponse(Map<String, dynamic> data) {
    final access = (data['access_token'] as String?) ?? '';
    final refresh = (data['refresh_token'] as String?) ?? (bridge.getItem(_kRefreshToken) ?? '');
    final expiresAt = (data['expires_at'] as num?)?.toInt() ??
        ((DateTime.now().millisecondsSinceEpoch ~/ 1000) + ((data['expires_in'] as num?)?.toInt() ?? 21600));
    final athlete = data['athlete'];
    String? label;
    if (athlete is Map) {
      final fn = (athlete['firstname'] ?? '').toString().trim();
      final ln = (athlete['lastname'] ?? '').toString().trim();
      final joined = '$fn $ln'.trim();
      if (joined.isNotEmpty) label = joined;
    }

    if (access.isNotEmpty) bridge.setItem(_kAccessToken, access);
    if (refresh.isNotEmpty) bridge.setItem(_kRefreshToken, refresh);
    bridge.setItem(_kExpiresAt, expiresAt.toString());
    if (label != null) bridge.setItem(_kAthleteName, label);
    bridge.removeItem(_kReconnect);
    bridge.removeItem(_kLastErr);
  }

  Future<String?> ensureValidAccessToken() async {
    final token = bridge.getItem(_kAccessToken);
    if (token == null || token.isEmpty) return null;

    final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final expSec = int.tryParse(bridge.getItem(_kExpiresAt) ?? '') ?? 0;
    if (expSec > nowSec + 60) {
      return token;
    }

    final refresh = bridge.getItem(_kRefreshToken);
    if (refresh == null || refresh.isEmpty) {
      bridge.setItem(_kReconnect, 'true');
      bridge.setItem(_kLastErr, 'Reconnect Required: Strava session expired.');
      return null;
    }

    try {
      final data = await _exchangeToken(grantType: 'refresh_token', refreshToken: refresh);
      final nextAccess = (data?['access_token'] as String?) ?? '';
      if (nextAccess.isEmpty || data == null) {
        bridge.setItem(_kReconnect, 'true');
        bridge.setItem(_kLastErr, 'Reconnect Required: Strava refresh failed.');
        return null;
      }
      _persistTokenResponse(data);
      return nextAccess;
    } catch (e) {
      bridge.setItem(_kReconnect, 'true');
      bridge.setItem(_kLastErr, 'Reconnect Required: Strava token refresh failed ($e)');
      return null;
    }
  }

  Future<WearableSyncResult> fetchRangeSnapshots({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final token = await ensureValidAccessToken();
    if (token == null) {
      final st = getStatus();
      return WearableSyncResult(
        status: WearableConnectionStatus.webFallback,
        message: st.needsReconnect ? 'Strava: Reconnect Required' : 'Strava not connected.',
      );
    }

    final rangeStart = DateTime(startDate.year, startDate.month, startDate.day);
    final rangeEnd = DateTime(endDate.year, endDate.month, endDate.day, 23, 59, 59);
    final afterEpoch = rangeStart.millisecondsSinceEpoch ~/ 1000;
    final beforeEpoch = rangeEnd.millisecondsSinceEpoch ~/ 1000;

    try {
      final resp = await _dio.get<List<dynamic>>(
        'https://www.strava.com/api/v3/athlete/activities',
        queryParameters: {
          'after': afterEpoch,
          'before': beforeEpoch,
          'per_page': 100,
        },
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      final snapshots = mapActivitiesToSnapshots(resp.data ?? const []);
      bridge.removeItem(_kLastErr);
      return WearableSyncResult(
        status: WearableConnectionStatus.connected,
        snapshots: snapshots,
        message: 'Synced ${snapshots.length} active day(s) via Strava',
      );
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        bridge.setItem(_kReconnect, 'true');
        bridge.setItem(_kLastErr, 'Reconnect Required: Strava session unauthorized (401).');
        return const WearableSyncResult(
          status: WearableConnectionStatus.webFallback,
          message: 'Strava: Reconnect Required',
        );
      }
      return WearableSyncResult(
        status: WearableConnectionStatus.webFallback,
        message: 'Strava sync error: ${e.message ?? e}',
      );
    } catch (e) {
      return WearableSyncResult(
        status: WearableConnectionStatus.webFallback,
        message: 'Strava sync error: $e',
      );
    }
  }

  /// Aggregates Strava athlete activities by calendar day while deduplicating by external activity ID.
  static List<WearableDailySnapshot> mapActivitiesToSnapshots(List<dynamic> rawActivities) {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final seenIds = <String>{};
    final byDate = <String, List<Map<String, dynamic>>>{};

    for (final item in rawActivities) {
      if (item is! Map) continue;
      final a = Map<String, dynamic>.from(item);
      final idStr = a['id']?.toString();
      if (idStr != null && idStr.isNotEmpty) {
        final extKey = 'strava:$idStr';
        if (!seenIds.add(extKey)) continue;
      }
      final startLocal = (a['start_date_local'] ?? a['start_date'] ?? '').toString();
      if (startLocal.length < 10) continue;
      final dateStr = startLocal.substring(0, 10);
      byDate.putIfAbsent(dateStr, () => []).add(a);
    }

    final snapshots = <WearableDailySnapshot>[];
    for (final entry in byDate.entries) {
      double distMeters = 0.0;
      double totalKcal = 0.0;
      bool hasKcal = false;
      final hrs = <double>[];
      final workouts = <WearableWorkoutSummary>[];

      for (final a in entry.value) {
        final idStr = a['id']?.toString();
        final extId = (idStr != null && idStr.isNotEmpty) ? 'strava:$idStr' : null;
        final type = (a['sport_type'] ?? a['type'] ?? 'Workout').toString();
        final movingSec = ((a['moving_time'] as num?) ?? 0).toDouble();
        final durMin = (movingSec / 60.0).round();
        final dist = ((a['distance'] as num?) ?? 0).toDouble();
        distMeters += dist;

        double cal = ((a['calories'] as num?) ?? 0).toDouble();
        if (cal <= 0 && a['kilojoules'] is num) {
          cal = (a['kilojoules'] as num).toDouble() * 0.239006;
        }
        if (cal > 0) {
          totalKcal += cal;
          hasKcal = true;
        }
        if (a['average_heartrate'] is num) {
          final hr = (a['average_heartrate'] as num).toDouble();
          if (hr > 25 && hr < 240) hrs.add(hr);
        }

        workouts.add(WearableWorkoutSummary(
          type: type,
          durationMinutes: durMin,
          caloriesKcal: CalcEngine.roundExact(cal, 0),
          startedAtIso: a['start_date_local']?.toString(),
          externalId: extId,
        ));
      }

      snapshots.add(WearableDailySnapshot(
        logDate: entry.key,
        activeCaloriesKcal: hasKcal ? CalcEngine.roundExact(totalKcal, 0) : null,
        distanceKm: distMeters > 0 ? CalcEngine.roundExact(distMeters / 1000.0, 2) : null,
        avgHeartRateBpm: hrs.isEmpty ? null : (hrs.reduce((a, b) => a + b) / hrs.length).round(),
        workouts: workouts,
        source: 'strava',
        syncedAtIso: nowIso,
      ));
    }

    snapshots.sort((a, b) => b.logDate.compareTo(a.logDate));
    return snapshots;
  }

  void disconnect() {
    bridge.removeItem(_kAccessToken);
    bridge.removeItem(_kRefreshToken);
    bridge.removeItem(_kExpiresAt);
    bridge.removeItem(_kAthleteName);
    bridge.removeItem(_kState);
    bridge.removeItem(_kReconnect);
    bridge.removeItem(_kLastErr);
  }
}
