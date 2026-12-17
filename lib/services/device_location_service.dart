import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:geolocator/geolocator.dart';

class DeviceLocationService {
  static double? _cachedLat;
  static double? _cachedLng;
  static double? _cachedAccuracy;
  static DateTime? _cachedAt;
  static Future<Map<String, dynamic>>? _inFlight;

  static double? get cachedLat => _cachedLat;
  static double? get cachedLng => _cachedLng;
  static double? get cachedAccuracy => _cachedAccuracy;

  static void prewarm() {
    unawaited(captureCurrentTelemetry(requestPermissionIfDenied: true));
  }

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
    Duration maxWait = const Duration(seconds: 8),
  }) async {
    if (_cachedLat != null &&
        _cachedLng != null &&
        _cachedAt != null &&
        DateTime.now().difference(_cachedAt!).inSeconds < 45) {
      return {
        'device_timezone': getTimezoneHeader(),
        'device_utc_offset_mins': DateTime.now().timeZoneOffset.inMinutes,
        'latitude': _cachedLat,
        'longitude': _cachedLng,
        if (_cachedAccuracy != null) 'location_accuracy_m': _cachedAccuracy,
        'location_permission': 'granted',
      };
    }

    if (_inFlight != null) {
      if (maxWait < const Duration(seconds: 4)) {
        return _inFlight!.timeout(
          maxWait,
          onTimeout: () => {
            'device_timezone': getTimezoneHeader(),
            'device_utc_offset_mins': DateTime.now().timeZoneOffset.inMinutes,
            'location_permission': 'pending',
          },
        );
      }
      return _inFlight!;
    }

    final future = _doCapture(requestPermissionIfDenied: requestPermissionIfDenied);
    _inFlight = future;
    future.whenComplete(() {
      if (identical(_inFlight, future)) {
        _inFlight = null;
      }
    });

    if (maxWait < const Duration(seconds: 8)) {
      return future.timeout(
        maxWait,
        onTimeout: () => {
          'device_timezone': getTimezoneHeader(),
          'device_utc_offset_mins': DateTime.now().timeZoneOffset.inMinutes,
          'location_permission': 'pending',
        },
      );
    }
    return await future;
  }

  static Future<Map<String, dynamic>> _doCapture({
    required bool requestPermissionIfDenied,
  }) async {
    final payload = <String, dynamic>{
      'device_timezone': getTimezoneHeader(),
      'device_utc_offset_mins': DateTime.now().timeZoneOffset.inMinutes,
    };

    try {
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
            .timeout(const Duration(seconds: 8));
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        payload['location_permission'] = 'denied';
        return payload;
      }

      Position? pos;
      // Only accept last-known position if very fresh (<= 30s) as backup while acquiring live fix
      Position? recentLast;
      if (!kIsWeb) {
        try {
          final last = await Geolocator.getLastKnownPosition();
          if (last != null) {
            final age = DateTime.now().difference(last.timestamp).inSeconds;
            if (age <= 30) {
              recentLast = last;
            }
          }
        } catch (_) {}
      }

      try {
        pos = await Geolocator.getCurrentPosition(
          locationSettings: LocationSettings(
            accuracy: kIsWeb ? LocationAccuracy.high : LocationAccuracy.best,
            timeLimit: const Duration(seconds: 8),
          ),
        ).timeout(const Duration(seconds: 8));
      } catch (_) {
        pos = recentLast;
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
