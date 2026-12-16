import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:geolocator/geolocator.dart';

class DeviceLocationService {
  static double? _cachedLat;
  static double? _cachedLng;
  static double? _cachedAccuracy;
  static DateTime? _cachedAt;

  static double? get cachedLat => _cachedLat;
  static double? get cachedLng => _cachedLng;
  static double? get cachedAccuracy => _cachedAccuracy;

  static String getTimezoneHeader() {
    final now = DateTime.now();
    final offset = now.timeZoneOffset;
    final sign = offset.isNegative ? '-' : '+';
    final absMins = offset.inMinutes.abs();
    final hours = (absMins ~/ 60).toString().padLeft(2, '0');
    final mins = (absMins % 60).toString().padLeft(2, '0');
    return 'UTC$sign$hours:$mins (${now.timeZoneName})';
  }

  static Future<Map<String, dynamic>> captureCurrentTelemetry({
    bool requestPermissionIfDenied = true,
  }) async {
    final payload = <String, dynamic>{
      'device_timezone': getTimezoneHeader(),
    };

    try {
      // Return recent cached coordinates immediately if captured within 2 minutes
      if (_cachedLat != null &&
          _cachedLng != null &&
          _cachedAt != null &&
          DateTime.now().difference(_cachedAt!).inSeconds < 120) {
        payload['latitude'] = _cachedLat;
        payload['longitude'] = _cachedLng;
        if (_cachedAccuracy != null) {
          payload['location_accuracy_m'] = _cachedAccuracy;
        }
        payload['location_permission'] = 'granted';
        return payload;
      }

      if (!kIsWeb) {
        final serviceEnabled = await Geolocator.isLocationServiceEnabled()
            .timeout(const Duration(seconds: 2), onTimeout: () => false);
        if (!serviceEnabled) {
          payload['location_permission'] = 'service_disabled';
          return payload;
        }
      }

      var permission = await Geolocator.checkPermission()
          .timeout(const Duration(seconds: 2));
      if (permission == LocationPermission.denied && requestPermissionIfDenied) {
        permission = await Geolocator.requestPermission()
            .timeout(const Duration(seconds: 6));
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        payload['location_permission'] = 'denied';
        return payload;
      }

      Position? pos;
      if (!kIsWeb) {
        try {
          final last = await Geolocator.getLastKnownPosition();
          if (last != null) {
            pos = last;
          }
        } catch (_) {}
      }

      try {
        pos = await Geolocator.getCurrentPosition(
          locationSettings: LocationSettings(
            accuracy: kIsWeb ? LocationAccuracy.medium : LocationAccuracy.high,
            timeLimit: const Duration(seconds: 4),
          ),
        ).timeout(const Duration(seconds: 4));
      } catch (_) {
        // Keep last-known position if live fix timed out
      }

      if (pos != null) {
        _cachedLat = pos.latitude;
        _cachedLng = pos.longitude;
        _cachedAccuracy = pos.accuracy;
        _cachedAt = DateTime.now();

        payload['latitude'] = pos.latitude;
        payload['longitude'] = pos.longitude;
        payload['location_accuracy_m'] = pos.accuracy;
        payload['location_permission'] = 'granted';
      } else {
        payload['location_permission'] = 'unavailable';
      }
    } catch (_) {
      payload['location_permission'] = 'unavailable';
    }

    return payload;
  }
}
