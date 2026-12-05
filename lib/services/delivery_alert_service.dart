import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../state/app_settings_controller.dart';

class DeliveryAlertService {
  static const MethodChannel _channel = MethodChannel('omni_delivery/sound');
  static final Set<int> _notifiedOrderIds = <int>{};

  static bool markNotifiedIfNew(int orderId) => _notifiedOrderIds.add(orderId);

  static Future<void> playDeliveredAlert({
    String? soundTypeOverride,
    double? volumeOverride,
  }) async {
    final settings = AppSettingsController.instance;
    final soundType = soundTypeOverride ?? settings.deliverySoundType;
    final volume = (volumeOverride ?? settings.deliverySoundVolume).clamp(0.0, 1.0);

    try {
      await HapticFeedback.heavyImpact();
    } catch (_) {}

    if (volume <= 0.01) return;

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        await _channel.invokeMethod<bool>('playDeliveredSound', {
          'soundType': soundType,
          'volume': volume,
        });
        return;
      } catch (_) {}
    }

    try {
      await SystemSound.play(SystemSoundType.alert);
    } catch (_) {}
  }
}
