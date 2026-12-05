import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class DeliveryAlertService {
  static const MethodChannel _channel = MethodChannel('omni_delivery/sound');

  static Future<void> playDeliveredAlert() async {
    try {
      await HapticFeedback.heavyImpact();
    } catch (_) {}

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        await _channel.invokeMethod<bool>('playDeliveredSound');
        return;
      } catch (_) {}
    }

    try {
      await SystemSound.play(SystemSoundType.alert);
    } catch (_) {}
  }
}
