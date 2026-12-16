class ApiConstants {
  static const String productionBaseUrl =
      'https://e-commerce-backend-153p.onrender.com/api/v1';

  static const String googleClientId = String.fromEnvironment(
    'GOOGLE_CLIENT_ID',
    defaultValue:
        '12037604996-2jkeam9rl0etffjb8agspd7d3buci86i.apps.googleusercontent.com',
  );

  static String get defaultBaseUrl {
    const configuredUrl = String.fromEnvironment('API_BASE_URL');
    if (configuredUrl.isNotEmpty) return configuredUrl;
    return productionBaseUrl;
  }

  // Active Base URL (Can be changed in developer settings at runtime)
  static String _activeBaseUrl = defaultBaseUrl;

  static String get baseUrl => _activeBaseUrl;

  static String normalizeBaseUrl(String url) {
    final trimmedUrl = url.trim().replaceFirst(RegExp(r'/+$'), '');
    final uri = Uri.tryParse(trimmedUrl);
    if (uri == null ||
        !uri.hasScheme ||
        uri.host.isEmpty ||
        !['http', 'https'].contains(uri.scheme.toLowerCase())) {
      throw const FormatException('Enter a valid HTTP or HTTPS server URL.');
    }

    final path = uri.path.replaceFirst(RegExp(r'/+$'), '');
    final basePath = path.endsWith('/api/v1') ? path : '$path/api/v1';
    return uri.replace(path: basePath).toString().replaceFirst(RegExp(r'/+$'), '');
  }

  static void setCustomBaseUrl(String url) {
    _activeBaseUrl = normalizeBaseUrl(url);
  }

  static void setFullBaseUrl(String fullUrl) {
    _activeBaseUrl = normalizeBaseUrl(fullUrl);
  }

  // Auth endpoints
  static const String authLogin = '/auth/login';
  static const String authRegister = '/auth/register';
  static const String authAdminLogin = '/auth/admin-login';
  static const String authGoogle = '/auth/google';
  static const String authMe = '/auth/me';
  static const String authProfile = '/auth/profile';
  static const String authSessionOpen = '/auth/session-open';

  // Catalog endpoints
  static const String categories = '/categories';
  static const String branches = '/branches';
  static const String products = '/products';

  // Order endpoints
  static const String orders = '/orders';
  static const String myOrders = '/orders/my-orders';
  static const String myDiscountCards = '/discount-cards/me';
  static String tracking(int orderId) => '/orders/$orderId/tracking';

  // Network timeouts
  static const Duration connectTimeout = Duration(seconds: 45);
  static const Duration receiveTimeout = Duration(seconds: 45);
}
