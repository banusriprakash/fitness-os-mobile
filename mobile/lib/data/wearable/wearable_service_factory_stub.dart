import 'wearable_service.dart';
import 'web_fallback_wearable_service.dart';

WearableService createWearableService() => WebFallbackWearableService();
