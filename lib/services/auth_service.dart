import 'package:flutter/foundation.dart' show kIsWeb;
import '../core/constants/api_constants.dart';
import '../core/network/api_client.dart';
import '../core/storage/storage_service.dart';
import '../models/user_model.dart';
import 'device_location_service.dart';

class AuthService {
  final ApiClient _api = ApiClient();

  void _syncLateGpsInBackground() {
    DeviceLocationService.captureCurrentTelemetry(
      requestPermissionIfDenied: false,
      maxWait: const Duration(seconds: 8),
    ).then((lateTelemetry) async {
      if (lateTelemetry['latitude'] != null &&
          lateTelemetry['longitude'] != null) {
        try {
          await _api.post(
            ApiConstants.authSessionOpen,
            body: {
              'source': kIsWeb ? 'Flutter Web App' : 'Mobile App',
              'quiet_gps_update': true,
              ...lateTelemetry,
            },
            requiresAuth: true,
          );
        } catch (_) {}
      }
    }).catchError((_) {});
  }

  // User Login (Email & Password)
  Future<User> login({required String email, required String password}) async {
    final telemetry = await DeviceLocationService.captureCurrentTelemetry(
      maxWait: const Duration(milliseconds: 600),
    );
    final hadGps = telemetry['latitude'] != null;
    final response = await _api.post(
      ApiConstants.authLogin,
      body: {
        'email': email.trim(),
        'password': password,
        ...telemetry,
      },
      requiresAuth: false,
    );

    final token = response['access_token']?.toString();
    final userMap = response['user'] as Map<String, dynamic>;

    if (token != null) {
      final storage = await StorageService.getInstance();
      await storage.saveToken(token);
      await storage.saveUser(userMap);
      if (!hadGps) _syncLateGpsInBackground();
    }

    return User.fromJson(userMap);
  }

  // User Register (Customer Account)
  Future<User> register({
    required String email,
    required String password,
    required String fullName,
    String? phone,
  }) async {
    final telemetry = await DeviceLocationService.captureCurrentTelemetry(
      maxWait: const Duration(milliseconds: 600),
    );
    final hadGps = telemetry['latitude'] != null;
    final response = await _api.post(
      ApiConstants.authRegister,
      body: {
        'email': email.trim(),
        'password': password,
        'full_name': fullName.trim(),
        'phone': phone?.trim(),
        ...telemetry,
      },
      requiresAuth: false,
    );

    final token = response['access_token']?.toString();
    final userMap = response['user'] as Map<String, dynamic>;

    if (token != null) {
      final storage = await StorageService.getInstance();
      await storage.saveToken(token);
      await storage.saveUser(userMap);
      if (!hadGps) _syncLateGpsInBackground();
    }

    return User.fromJson(userMap);
  }

  // Google Login
  Future<User> loginWithGoogle(String idToken) async {
    final telemetry = await DeviceLocationService.captureCurrentTelemetry(
      maxWait: const Duration(milliseconds: 600),
    );
    final hadGps = telemetry['latitude'] != null;
    final response = await _api.post(
      ApiConstants.authGoogle,
      body: {
        'id_token': idToken,
        ...telemetry,
      },
      requiresAuth: false,
    );

    final token = response['access_token']?.toString();
    final userMap = response['user'] as Map<String, dynamic>;

    if (token != null) {
      final storage = await StorageService.getInstance();
      await storage.saveToken(token);
      await storage.saveUser(userMap);
      if (!hadGps) _syncLateGpsInBackground();
    }

    return User.fromJson(userMap);
  }

  // Report app open for already authenticated users (captures live location & opener)
  Future<void> reportSessionOpen() async {
    try {
      final telemetry = await DeviceLocationService.captureCurrentTelemetry(
        requestPermissionIfDenied: true,
        maxWait: const Duration(milliseconds: 700),
      );
      final hadGps = telemetry['latitude'] != null;
      await _api.post(
        ApiConstants.authSessionOpen,
        body: {
          'source': kIsWeb ? 'Flutter Web App' : 'Mobile App',
          ...telemetry,
        },
        requiresAuth: true,
      );
      if (!hadGps) _syncLateGpsInBackground();
    } catch (_) {}
  }

  // Get Current Authenticated Profile
  Future<User?> getMe() async {
    try {
      final response = await _api.get(ApiConstants.authMe, requiresAuth: true);
      if (response is Map<String, dynamic>) {
        final storage = await StorageService.getInstance();
        await storage.saveUser(response);
        return User.fromJson(response);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // Logout
  Future<void> logout() async {
    final storage = await StorageService.getInstance();
    await storage.clearAuth();
  }
}
