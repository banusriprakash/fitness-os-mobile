import 'wearable_service.dart';
import 'wearable_service_factory_stub.dart'
    if (dart.library.io) 'wearable_service_factory_io.dart' as impl;

WearableService createPlatformWearableService() => impl.createWearableService();
