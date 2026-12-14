import 'web_oauth_bridge_stub.dart'
    if (dart.library.js_interop) 'web_oauth_bridge_web.dart' as impl;

abstract class WebOAuthBridge {
  bool get isWebPlatform;
  String get redirectUri;
  Map<String, String> readCurrentQueryParams();
  void clearUrlQueryParams();
  void navigateToAuthUrl(String url);
  String? getItem(String key);
  void setItem(String key, String value);
  void removeItem(String key);
}

class MemoryOAuthBridge implements WebOAuthBridge {
  final Map<String, String> store = {};
  Map<String, String> queryParams = {};
  String? lastNavigatedUrl;
  bool urlCleared = false;
  @override
  final bool isWebPlatform;
  @override
  final String redirectUri;

  MemoryOAuthBridge({
    this.isWebPlatform = false,
    this.redirectUri = 'http://localhost:53546',
  });

  @override
  Map<String, String> readCurrentQueryParams() => Map<String, String>.from(queryParams);

  @override
  void clearUrlQueryParams() {
    urlCleared = true;
    queryParams = {};
  }

  @override
  void navigateToAuthUrl(String url) {
    lastNavigatedUrl = url;
  }

  @override
  String? getItem(String key) => store[key];

  @override
  void setItem(String key, String value) {
    store[key] = value;
  }

  @override
  void removeItem(String key) {
    store.remove(key);
  }
}

WebOAuthBridge createWebOAuthBridge() => impl.createWebOAuthBridgeImpl();
