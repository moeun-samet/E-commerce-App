import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../state/app_settings_controller.dart';

class DeliveryAlertService {
  static const MethodChannel _channel = MethodChannel('omni_delivery/sound');
  static final Set<int> _notifiedOrderIds = <int>{};

  static bool markNotifiedIfNew(int orderId) => _notifiedOrderIds.add(orderId);

  static Future<void> syncBackgroundMonitor({
    required bool hasActiveOrders,
    bool resetState = false,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<bool>('syncOrderMonitor', {
        'hasActiveOrders': hasActiveOrders,
        'resetState': resetState,
      });
    } catch (_) {}
  }

  static Future<void> clearSessionHistory() async {
    _notifiedOrderIds.clear();
    await syncBackgroundMonitor(hasActiveOrders: false, resetState: true);
  }

  static Future<void> playDeliveredAlert({
    String? soundTypeOverride,
    double? volumeOverride,
    int? orderId,
    String? orderNumber,
  }) async {
    final settings = AppSettingsController.instance;
    final soundType = soundTypeOverride ?? settings.deliverySoundType;
    final rawVolume = volumeOverride ?? settings.deliverySoundVolume;
    final volume = rawVolume.isFinite ? rawVolume.clamp(0.0, 1.0) : 0.0;

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      var canPlaySound = true;
      var canHaptic = true;
      try {
        final policy = await _channel.invokeMethod<Map<dynamic, dynamic>>(
          'getAlertPolicy',
        );
        if (policy != null) {
          canPlaySound = policy['canPlaySound'] == true;
          canHaptic = policy['canHaptic'] == true;
        }
      } on MissingPluginException {
        canPlaySound = true;
        canHaptic = true;
      } catch (_) {
        canPlaySound = true;
        canHaptic = true;
      }

      if (canHaptic) {
        try {
          await HapticFeedback.heavyImpact();
        } catch (_) {}
      }

      if (orderId != null && (canHaptic || canPlaySound)) {
        try {
          await _channel.invokeMethod<bool>('showDeliveredNotification', {
            'orderId': orderId,
            'orderNumber': orderNumber ?? '#$orderId',
          });
        } catch (_) {}
      }

      if (volume <= 0.01 || !canPlaySound) return;

      try {
        await _channel.invokeMethod<bool>('playDeliveredSound', {
          'soundType': soundType,
          'volume': volume,
        });
        return;
      } on MissingPluginException {
        // Fall through to SystemSound.play when native plugin is unavailable.
      } catch (_) {
        return;
      }
    } else {
      try {
        await HapticFeedback.heavyImpact();
      } catch (_) {}

      if (volume <= 0.01) return;
    }

    try {
      await SystemSound.play(SystemSoundType.alert);
    } catch (_) {}
  }
}
