import 'web_oauth_bridge.dart';

WebOAuthBridge createWebOAuthBridgeImpl() => MemoryOAuthBridge(isWebPlatform: false);
