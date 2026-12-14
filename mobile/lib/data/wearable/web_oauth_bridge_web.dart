import 'package:web/web.dart' as web;

import 'web_oauth_bridge.dart';

class _BrowserWebOAuthBridge implements WebOAuthBridge {
  @override
  bool get isWebPlatform => true;

  @override
  String get redirectUri {
    final origin = Uri.base.origin;
    if (origin.endsWith('/')) return origin.substring(0, origin.length - 1);
    return origin;
  }

  @override
  Map<String, String> readCurrentQueryParams() => Uri.base.queryParameters;

  @override
  void clearUrlQueryParams() {
    final path = web.window.location.pathname;
    final hash = web.window.location.hash;
    final cleanPath = '${path.isEmpty ? '/' : path}$hash';
    web.window.history.replaceState(null, '', cleanPath);
  }

  @override
  void navigateToAuthUrl(String url) {
    web.window.location.assign(url);
  }

  @override
  String? getItem(String key) => web.window.localStorage.getItem(key);

  @override
  void setItem(String key, String value) {
    web.window.localStorage.setItem(key, value);
  }

  @override
  void removeItem(String key) {
    web.window.localStorage.removeItem(key);
  }
}

WebOAuthBridge createWebOAuthBridgeImpl() => _BrowserWebOAuthBridge();
