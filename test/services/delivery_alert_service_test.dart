import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omni_delivery_mobile/services/delivery_alert_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const soundChannel = MethodChannel('omni_delivery/sound');

  late List<MethodCall> soundCalls;
  late List<MethodCall> platformCalls;

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    soundCalls = <MethodCall>[];
    platformCalls = <MethodCall>[];

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      platformCalls.add(call);
      return null;
    });
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(soundChannel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
    await DeliveryAlertService.clearSessionHistory();
    debugDefaultTargetPlatformOverride = null;
  });

  void mockSoundChannel({
    required Future<dynamic> Function(MethodCall call) handler,
  }) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(soundChannel, (call) async {
      soundCalls.add(call);
      return handler(call);
    });
  }

  test(
      'silent or disabled-notifications policy suppresses haptic, sound, and notification',
      () async {
    mockSoundChannel(
      handler: (call) async {
        if (call.method == 'getAlertPolicy') {
          return {'canPlaySound': false, 'canHaptic': false};
        }
        return true;
      },
    );

    await DeliveryAlertService.playDeliveredAlert(
      soundTypeOverride: 'bell',
      volumeOverride: 0.9,
      orderId: 42,
      orderNumber: '#42',
    );

    expect(soundCalls.map((c) => c.method), ['getAlertPolicy']);
    expect(platformCalls, isEmpty);
  });

  test('vibrate policy invokes haptic only and skips playDeliveredSound',
      () async {
    mockSoundChannel(
      handler: (call) async {
        if (call.method == 'getAlertPolicy') {
          return {'canPlaySound': false, 'canHaptic': true};
        }
        return true;
      },
    );

    await DeliveryAlertService.playDeliveredAlert(
      soundTypeOverride: 'chime',
      volumeOverride: 0.85,
    );

    expect(soundCalls.map((c) => c.method), ['getAlertPolicy']);
    expect(platformCalls.map((c) => c.method), ['HapticFeedback.vibrate']);
    expect(platformCalls.single.arguments, 'HapticFeedbackType.heavyImpact');
  });

  test('normal policy invokes haptic and playDeliveredSound without SystemSound',
      () async {
    mockSoundChannel(
      handler: (call) async {
        if (call.method == 'getAlertPolicy') {
          return {'canPlaySound': true, 'canHaptic': true};
        }
        if (call.method == 'playDeliveredSound') {
          return true;
        }
        return null;
      },
    );

    await DeliveryAlertService.playDeliveredAlert(
      soundTypeOverride: 'bell',
      volumeOverride: 0.85,
    );

    expect(
      soundCalls.map((c) => c.method),
      ['getAlertPolicy', 'playDeliveredSound'],
    );
    expect(
      soundCalls[1].arguments,
      {'soundType': 'bell', 'volume': 0.85},
    );
    expect(platformCalls.map((c) => c.method), ['HapticFeedback.vibrate']);
  });

  test(
      'does not fall back to SystemSound when playDeliveredSound returns false',
      () async {
    mockSoundChannel(
      handler: (call) async {
        if (call.method == 'getAlertPolicy') {
          return {'canPlaySound': true, 'canHaptic': true};
        }
        if (call.method == 'playDeliveredSound') {
          return false;
        }
        return null;
      },
    );

    await DeliveryAlertService.playDeliveredAlert(volumeOverride: 0.7);

    expect(
      soundCalls.map((c) => c.method),
      ['getAlertPolicy', 'playDeliveredSound'],
    );
    expect(platformCalls.map((c) => c.method), ['HapticFeedback.vibrate']);
  });

  test('zero volume with canHaptic true triggers haptic and skips sound',
      () async {
    mockSoundChannel(
      handler: (call) async {
        if (call.method == 'getAlertPolicy') {
          return {'canPlaySound': true, 'canHaptic': true};
        }
        return true;
      },
    );

    await DeliveryAlertService.playDeliveredAlert(volumeOverride: 0.0);

    expect(soundCalls.map((c) => c.method), ['getAlertPolicy']);
    expect(platformCalls.map((c) => c.method), ['HapticFeedback.vibrate']);
  });

  test('NaN volume resolves to 0.0 and skips playDeliveredSound', () async {
    mockSoundChannel(
      handler: (call) async {
        if (call.method == 'getAlertPolicy') {
          return {'canPlaySound': true, 'canHaptic': true};
        }
        return true;
      },
    );

    await DeliveryAlertService.playDeliveredAlert(volumeOverride: double.nan);

    expect(soundCalls.map((c) => c.method), ['getAlertPolicy']);
    expect(platformCalls.map((c) => c.method), ['HapticFeedback.vibrate']);
  });

  test('MissingPluginException on getAlertPolicy falls back safely', () async {
    mockSoundChannel(
      handler: (call) async {
        if (call.method == 'getAlertPolicy') {
          throw MissingPluginException('getAlertPolicy not implemented');
        }
        if (call.method == 'playDeliveredSound') {
          return true;
        }
        return null;
      },
    );

    await DeliveryAlertService.playDeliveredAlert(volumeOverride: 0.8);

    expect(
      soundCalls.map((c) => c.method),
      ['getAlertPolicy', 'playDeliveredSound'],
    );
    expect(platformCalls.map((c) => c.method), ['HapticFeedback.vibrate']);
  });

  test(
      'MissingPluginException on playDeliveredSound falls back to SystemSound.play',
      () async {
    mockSoundChannel(
      handler: (call) async {
        throw MissingPluginException('channel unavailable');
      },
    );

    await DeliveryAlertService.playDeliveredAlert(volumeOverride: 0.8);

    expect(
      platformCalls.map((c) => c.method),
      ['HapticFeedback.vibrate', 'SystemSound.play'],
    );
  });

  test('markNotifiedIfNew deduplicates until clearSessionHistory is called',
      () async {
    mockSoundChannel(handler: (call) async => true);

    expect(DeliveryAlertService.markNotifiedIfNew(101), isTrue);
    expect(DeliveryAlertService.markNotifiedIfNew(101), isFalse);
    expect(DeliveryAlertService.markNotifiedIfNew(102), isTrue);

    await DeliveryAlertService.clearSessionHistory();

    expect(
      soundCalls.where((c) => c.method == 'syncOrderMonitor').single.arguments,
      {'hasActiveOrders': false, 'resetState': true},
    );
    expect(DeliveryAlertService.markNotifiedIfNew(101), isTrue);
    expect(DeliveryAlertService.markNotifiedIfNew(102), isTrue);
  });
}
