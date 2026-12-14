import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:intl/intl.dart';

import '../../domain/engines/calc_engine.dart';
import '../../domain/models/domain_models.dart';
import 'web_oauth_bridge.dart';

class FitbitWebService {
  static const String envClientId = String.fromEnvironment('FITBIT_CLIENT_ID');

  static const _kClientId = 'fitbit_client_id';
  static const _kVerifier = 'fitbit_pkce_verifier';
  static const _kState = 'fitbit_oauth_state';
  static const _kAccessToken = 'fitbit_access_token';
  static const _kRefreshToken = 'fitbit_refresh_token';
  static const _kExpiresAt = 'fitbit_expires_at';
  static const _kUserId = 'fitbit_user_id';
  static const _kReconnect = 'fitbit_reconnect_required';
  static const _kLastErr = 'fitbit_last_error';

  final WebOAuthBridge bridge;
  final Dio _dio;

  FitbitWebService({
    WebOAuthBridge? bridge,
    Dio? dio,
  })  : bridge = bridge ?? createWebOAuthBridge(),
        _dio = dio ?? Dio(BaseOptions(connectTimeout: const Duration(seconds: 12), receiveTimeout: const Duration(seconds: 12)));

  String get configuredClientId {
    final stored = bridge.getItem(_kClientId)?.trim() ?? '';
    return stored.isNotEmpty ? stored : envClientId.trim();
  }

  void saveClientId(String clientId) {
    final trimmed = clientId.trim();
    if (trimmed.isEmpty) {
      bridge.removeItem(_kClientId);
    } else {
      bridge.setItem(_kClientId, trimmed);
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
      provider: 'fitbit',
      state: connState,
      clientId: configuredClientId,
      expiresAtEpochSec: exp,
      accountLabel: bridge.getItem(_kUserId),
      lastError: bridge.getItem(_kLastErr),
    );
  }

  static String generateCodeVerifier([Random? rng]) {
    final r = rng ?? Random.secure();
    final bytes = List<int>.generate(64, (_) => r.nextInt(256));
    return base64UrlEncode(bytes).replaceAll('=', '');
  }

  static String buildCodeChallengeS256(String verifier) {
    final digest = sha256.convert(ascii.encode(verifier));
    return base64UrlEncode(digest.bytes).replaceAll('=', '');
  }

  static String _generateState([Random? rng]) {
    final r = rng ?? Random.secure();
    final bytes = List<int>.generate(16, (_) => r.nextInt(256));
    return 'fitbit_${base64UrlEncode(bytes).replaceAll('=', '')}';
  }

  void startAuth({String? clientIdOverride}) {
    final cid = (clientIdOverride ?? configuredClientId).trim();
    if (cid.isEmpty) {
      throw StateError('Fitbit Client ID is required before connecting.');
    }
    saveClientId(cid);
    final verifier = generateCodeVerifier();
    final challenge = buildCodeChallengeS256(verifier);
    final state = _generateState();

    bridge.setItem(_kVerifier, verifier);
    bridge.setItem(_kState, state);
    bridge.removeItem(_kLastErr);

    final uri = Uri.https('www.fitbit.com', '/oauth2/authorize', {
      'response_type': 'code',
      'client_id': cid,
      'redirect_uri': bridge.redirectUri,
      'scope': 'activity heartrate sleep weight profile',
      'code_challenge': challenge,
      'code_challenge_method': 'S256',
      'state': state,
    });
    bridge.navigateToAuthUrl(uri.toString());
  }

  Future<bool> handleCallbackIfPresent(Map<String, String> query) async {
    final code = query['code'];
    final state = query['state'] ?? '';
    final error = query['error'];

    if (!state.startsWith('fitbit_')) return false;

    final expectedState = bridge.getItem(_kState);
    final verifier = bridge.getItem(_kVerifier);
    bridge.removeItem(_kState);
    bridge.removeItem(_kVerifier);
    bridge.clearUrlQueryParams();

    if (error != null && error.isNotEmpty) {
      bridge.setItem(_kLastErr, 'Fitbit authorization declined: $error');
      bridge.setItem(_kReconnect, 'true');
      return false;
    }

    if (code == null || code.isEmpty || expectedState == null || expectedState != state || verifier == null) {
      bridge.setItem(_kLastErr, 'Invalid or expired Fitbit OAuth state parameter.');
      bridge.setItem(_kReconnect, 'true');
      return false;
    }

    final cid = configuredClientId;
    if (cid.isEmpty) {
      bridge.setItem(_kLastErr, 'Missing Fitbit Client ID for PKCE exchange.');
      return false;
    }

    try {
      final resp = await _dio.post<Map<String, dynamic>>(
        'https://api.fitbit.com/oauth2/token',
        data: {
          'client_id': cid,
          'grant_type': 'authorization_code',
          'redirect_uri': bridge.redirectUri,
          'code': code,
          'code_verifier': verifier,
        },
        options: Options(contentType: Headers.formUrlEncodedContentType),
      );
      final data = resp.data ?? const {};
      _persistTokenResponse(data);
      return true;
    } catch (e) {
      bridge.setItem(_kLastErr, 'Fitbit token exchange failed: $e');
      bridge.setItem(_kReconnect, 'true');
      return false;
    }
  }

  void _persistTokenResponse(Map<String, dynamic> data) {
    final access = (data['access_token'] as String?) ?? '';
    final refresh = (data['refresh_token'] as String?) ?? (bridge.getItem(_kRefreshToken) ?? '');
    final expiresIn = (data['expires_in'] as num?)?.toInt() ?? 28800;
    final userId = data['user_id'] as String?;
    final expEpoch = (DateTime.now().millisecondsSinceEpoch ~/ 1000) + expiresIn;

    if (access.isNotEmpty) bridge.setItem(_kAccessToken, access);
    if (refresh.isNotEmpty) bridge.setItem(_kRefreshToken, refresh);
    bridge.setItem(_kExpiresAt, expEpoch.toString());
    if (userId != null && userId.isNotEmpty) bridge.setItem(_kUserId, userId);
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
    final cid = configuredClientId;
    if (refresh == null || refresh.isEmpty || cid.isEmpty) {
      bridge.setItem(_kReconnect, 'true');
      bridge.setItem(_kLastErr, 'Reconnect Required: Fitbit session expired.');
      return null;
    }

    try {
      final resp = await _dio.post<Map<String, dynamic>>(
        'https://api.fitbit.com/oauth2/token',
        data: {
          'client_id': cid,
          'grant_type': 'refresh_token',
          'refresh_token': refresh,
        },
        options: Options(contentType: Headers.formUrlEncodedContentType),
      );
      final data = resp.data ?? const {};
      final nextAccess = (data['access_token'] as String?) ?? '';
      if (nextAccess.isEmpty) {
        bridge.setItem(_kReconnect, 'true');
        bridge.setItem(_kLastErr, 'Reconnect Required: Empty refresh response.');
        return null;
      }
      _persistTokenResponse(data);
      return nextAccess;
    } catch (e) {
      bridge.setItem(_kReconnect, 'true');
      bridge.setItem(_kLastErr, 'Reconnect Required: Fitbit token refresh failed ($e)');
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
        message: st.needsReconnect ? 'Fitbit: Reconnect Required' : 'Fitbit not connected.',
      );
    }

    final headers = {'Authorization': 'Bearer $token'};
    final fmt = DateFormat('yyyy-MM-dd');
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final startDay = DateTime(startDate.year, startDate.month, startDate.day);
    final endDay = DateTime(endDate.year, endDate.month, endDate.day);

    final out = <WearableDailySnapshot>[];
    var cursor = startDay;
    while (!cursor.isAfter(endDay)) {
      final dateStr = fmt.format(cursor);
      try {
        int? steps;
        double? activeKcal;
        double? distanceKm;
        int? restingHr;
        double? sleepHrs;

        final actResp = await _dio.get<Map<String, dynamic>>(
          'https://api.fitbit.com/1/user/-/activities/date/$dateStr.json',
          options: Options(headers: headers),
        );
        final summary = actResp.data?['summary'];
        if (summary is Map<String, dynamic>) {
          steps = (summary['steps'] as num?)?.toInt();
          final rawActCal = (summary['activityCalories'] as num?)?.toDouble();
          if (rawActCal != null) {
            activeKcal = CalcEngine.roundExact(rawActCal, 0);
          }
          final distances = summary['distances'];
          if (distances is List) {
            for (final d in distances) {
              if (d is Map && d['activity'] == 'total' && d['distance'] is num) {
                distanceKm = CalcEngine.roundExact((d['distance'] as num).toDouble(), 2);
                break;
              }
            }
          }
        }

        try {
          final hrResp = await _dio.get<Map<String, dynamic>>(
            'https://api.fitbit.com/1/user/-/activities/heart/date/$dateStr/1d.json',
            options: Options(headers: headers),
          );
          final series = hrResp.data?['activities-heart'];
          if (series is List && series.isNotEmpty && series.first is Map) {
            final val = (series.first as Map)['value'];
            if (val is Map && val['restingHeartRate'] is num) {
              restingHr = (val['restingHeartRate'] as num).toInt();
            }
          }
        } catch (_) {
          // Heart rate scope or day entry may be unavailable individually.
        }

        try {
          final sleepResp = await _dio.get<Map<String, dynamic>>(
            'https://api.fitbit.com/1.2/user/-/sleep/date/$dateStr.json',
            options: Options(headers: headers),
          );
          final sSum = sleepResp.data?['summary'];
          if (sSum is Map && sSum['totalMinutesAsleep'] is num) {
            final mins = (sSum['totalMinutesAsleep'] as num).toDouble();
            if (mins > 0) sleepHrs = CalcEngine.roundExact(mins / 60.0, 2);
          }
        } catch (_) {}

        out.add(WearableDailySnapshot(
          logDate: dateStr,
          steps: steps,
          activeCaloriesKcal: activeKcal,
          distanceKm: distanceKm,
          restingHeartRateBpm: restingHr,
          sleepHrs: sleepHrs,
          source: 'fitbit',
          syncedAtIso: nowIso,
        ));
      } on DioException catch (e) {
        if (e.response?.statusCode == 401) {
          bridge.setItem(_kReconnect, 'true');
          bridge.setItem(_kLastErr, 'Reconnect Required: Fitbit session unauthorized (401).');
          return const WearableSyncResult(
            status: WearableConnectionStatus.webFallback,
            message: 'Fitbit: Reconnect Required',
          );
        }
      } catch (_) {}
      cursor = cursor.add(const Duration(days: 1));
    }

    bridge.removeItem(_kLastErr);
    return WearableSyncResult(
      status: WearableConnectionStatus.connected,
      snapshots: out,
      message: 'Synced ${out.length} day(s) via Fitbit',
    );
  }

  void disconnect() {
    bridge.removeItem(_kAccessToken);
    bridge.removeItem(_kRefreshToken);
    bridge.removeItem(_kExpiresAt);
    bridge.removeItem(_kUserId);
    bridge.removeItem(_kVerifier);
    bridge.removeItem(_kState);
    bridge.removeItem(_kReconnect);
    bridge.removeItem(_kLastErr);
  }
}
