import '../../domain/models/domain_models.dart';
import 'fitbit_web_service.dart';
import 'strava_web_service.dart';
import 'wearable_service.dart';
import 'web_oauth_bridge.dart';

/// Platform-safe wearable service for Web and Desktop environments.
/// Never imports native Health Connect / Apple HealthKit plugins so `MissingPluginException`
/// cannot occur, while seamlessly delegating to Fitbit (PKCE) & Strava (OAuth 2.0) when linked.
class WebFallbackWearableService extends WearableService {
  final WebOAuthBridge bridge;
  final FitbitWebService fitbit;
  final StravaWebService strava;

  WebFallbackWearableService({
    WebOAuthBridge? bridge,
    FitbitWebService? fitbit,
    StravaWebService? strava,
  }) : this._internal(bridge ?? createWebOAuthBridge(), fitbit, strava);

  WebFallbackWearableService._internal(
    this.bridge,
    FitbitWebService? fitbit,
    StravaWebService? strava,
  )   : fitbit = fitbit ?? FitbitWebService(bridge: bridge),
        strava = strava ?? StravaWebService(bridge: bridge);

  @override
  bool get isSupportedOnPlatform => false;

  @override
  String get platformLabel => 'Web / Chrome OAuth & Import';

  Future<bool> handlePendingOAuthCallbacks() async {
    final query = bridge.readCurrentQueryParams();
    if (query.isEmpty) return false;
    final state = query['state'] ?? '';
    if (state.startsWith('fitbit_')) {
      return fitbit.handleCallbackIfPresent(query);
    }
    if (state.startsWith('strava_')) {
      return strava.handleCallbackIfPresent(query);
    }
    return false;
  }

  @override
  Future<WearableConnectionStatus> checkAvailability() async {
    await handlePendingOAuthCallbacks();
    if (fitbit.getStatus().isConnected || strava.getStatus().isConnected) {
      return WearableConnectionStatus.connected;
    }
    return WearableConnectionStatus.webFallback;
  }

  @override
  Future<WearableConnectionStatus> requestPermissions() async {
    if (fitbit.getStatus().isConnected || strava.getStatus().isConnected) {
      return WearableConnectionStatus.connected;
    }
    return WearableConnectionStatus.webFallback;
  }

  @override
  Future<bool> openHealthConnectInstall() async => false;

  @override
  Future<WearableSyncResult> fetchRangeSnapshots({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final fConnected = fitbit.getStatus().isConnected;
    final sConnected = strava.getStatus().isConnected;
    if (!fConnected && !sConnected) {
      return const WearableSyncResult(
        status: WearableConnectionStatus.webFallback,
        snapshots: [],
        message: 'Connect Fitbit or Strava in Chrome, or use Manual / CSV Import below.',
      );
    }

    final merged = <String, WearableDailySnapshot>{};
    final msgs = <String>[];

    if (fConnected) {
      final fRes = await fitbit.fetchRangeSnapshots(startDate: startDate, endDate: endDate);
      for (final s in fRes.snapshots) {
        merged[s.logDate] = merged.containsKey(s.logDate) ? merged[s.logDate]!.mergeWith(s) : s;
      }
      if (fRes.message != null) msgs.add(fRes.message!);
    }
    if (sConnected) {
      final sRes = await strava.fetchRangeSnapshots(startDate: startDate, endDate: endDate);
      for (final s in sRes.snapshots) {
        merged[s.logDate] = merged.containsKey(s.logDate) ? merged[s.logDate]!.mergeWith(s) : s;
      }
      if (sRes.message != null) msgs.add(sRes.message!);
    }

    final anyConnected = fitbit.getStatus().isConnected || strava.getStatus().isConnected;
    return WearableSyncResult(
      status: anyConnected ? WearableConnectionStatus.connected : WearableConnectionStatus.webFallback,
      snapshots: merged.values.toList()..sort((a, b) => b.logDate.compareTo(a.logDate)),
      message: msgs.join(' • '),
    );
  }
}
