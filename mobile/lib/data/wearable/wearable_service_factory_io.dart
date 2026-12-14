import 'dart:io' show Platform;

import 'mobile_health_service.dart';
import 'wearable_service.dart';
import 'web_fallback_wearable_service.dart';

WearableService createWearableService() {
  if (Platform.isAndroid || Platform.isIOS) {
    return MobileHealthService();
  }
  return WebFallbackWearableService();
}
