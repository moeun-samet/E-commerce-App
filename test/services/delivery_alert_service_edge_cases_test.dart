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

  test('null getAlertPolicy response falls back to haptic, notification, and sound',
      () async {
    mockSoundChannel(
      handler: (call) async {
        if (call.method == 'getAlertPolicy') return null;
        return true;
      },
    );

    await DeliveryAlertService.playDeliveredAlert(
      soundTypeOverride: 'bell',
      volumeOverride: 0.75,
      orderId: 55,
    );

    expect(
      soundCalls.map((c) => c.method),
      ['getAlertPolicy', 'showDeliveredNotification', 'playDeliveredSound'],
    );
    expect(
      soundCalls[1].arguments,
      {'orderId': 55, 'orderNumber': '#55'},
    );
    expect(
      soundCalls[2].arguments,
      {'soundType': 'bell', 'volume': 0.75},
    );
    expect(platformCalls.map((c) => c.method), ['HapticFeedback.vibrate']);
  });

  test('non-bool or missing keys in getAlertPolicy strictly suppress alerts',
      () async {
    mockSoundChannel(
      handler: (call) async {
        if (call.method == 'getAlertPolicy') {
          return <String, dynamic>{
            'canPlaySound': 'true',
            'canHaptic': 1,
          };
        }
        return true;
      },
    );

    await DeliveryAlertService.playDeliveredAlert(
      volumeOverride: 0.9,
      orderId: 77,
      orderNumber: '#ORD-77',
    );

    expect(soundCalls.map((c) => c.method), ['getAlertPolicy']);
    expect(platformCalls, isEmpty);

    soundCalls.clear();
    mockSoundChannel(
      handler: (call) async {
        if (call.method == 'getAlertPolicy') {
          return <String, dynamic>{};
        }
        return true;
      },
    );

    await DeliveryAlertService.playDeliveredAlert(
      volumeOverride: 0.9,
      orderId: 78,
    );

    expect(soundCalls.map((c) => c.method), ['getAlertPolicy']);
    expect(platformCalls, isEmpty);
  });

  test('unexpected policy type or PlatformException on getAlertPolicy falls back safely',
      () async {
    mockSoundChannel(
      handler: (call) async {
        if (call.method == 'getAlertPolicy') return 'not-a-map';
        return true;
      },
    );

    await DeliveryAlertService.playDeliveredAlert(
      soundTypeOverride: 'chime',
      volumeOverride: 0.6,
    );

    expect(
      soundCalls.map((c) => c.method),
      ['getAlertPolicy', 'playDeliveredSound'],
    );
    expect(platformCalls.map((c) => c.method), ['HapticFeedback.vibrate']);

    soundCalls.clear();
    platformCalls.clear();

    mockSoundChannel(
      handler: (call) async {
        if (call.method == 'getAlertPolicy') {
          throw PlatformException(code: 'POLICY_ERROR', message: 'failed');
        }
        return true;
      },
    );

    await DeliveryAlertService.playDeliveredAlert(
      soundTypeOverride: 'alert',
      volumeOverride: 0.8,
    );

    expect(
      soundCalls.map((c) => c.method),
      ['getAlertPolicy', 'playDeliveredSound'],
    );
    expect(platformCalls.map((c) => c.method), ['HapticFeedback.vibrate']);
  });

  test(
      'vibrate policy with orderId fires haptic and notification with fallback orderNumber, skipping sound',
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
      volumeOverride: 1.0,
      orderId: 91,
    );

    expect(
      soundCalls.map((c) => c.method),
      ['getAlertPolicy', 'showDeliveredNotification'],
    );
    expect(soundCalls[1].arguments, {'orderId': 91, 'orderNumber': '#91'});
    expect(platformCalls.map((c) => c.method), ['HapticFeedback.vibrate']);
  });

  test(
      'sound-only policy (canHaptic false, canPlaySound true) skips haptic but posts notification and plays sound',
      () async {
    mockSoundChannel(
      handler: (call) async {
        if (call.method == 'getAlertPolicy') {
          return {'canPlaySound': true, 'canHaptic': false};
        }
        return true;
      },
    );

    await DeliveryAlertService.playDeliveredAlert(
      soundTypeOverride: 'ringtone',
      volumeOverride: 0.5,
      orderId: 92,
      orderNumber: '#ORD-92',
    );

    expect(
      soundCalls.map((c) => c.method),
      ['getAlertPolicy', 'showDeliveredNotification', 'playDeliveredSound'],
    );
    expect(
      soundCalls[1].arguments,
      {'orderId': 92, 'orderNumber': '#ORD-92'},
    );
    expect(platformCalls, isEmpty);
  });

  test('volume boundary 0.01 vs 0.02 and clamping [-0.5, 1.5] behave consistently',
      () async {
    mockSoundChannel(
      handler: (call) async {
        if (call.method == 'getAlertPolicy') {
          return {'canPlaySound': true, 'canHaptic': true};
        }
        return true;
      },
    );

    await DeliveryAlertService.playDeliveredAlert(
      volumeOverride: 0.01,
      orderId: 10,
    );
    expect(
      soundCalls.map((c) => c.method),
      ['getAlertPolicy', 'showDeliveredNotification'],
    );

    soundCalls.clear();
    await DeliveryAlertService.playDeliveredAlert(
      volumeOverride: -0.5,
      orderId: 11,
    );
    expect(
      soundCalls.map((c) => c.method),
      ['getAlertPolicy', 'showDeliveredNotification'],
    );

    soundCalls.clear();
    await DeliveryAlertService.playDeliveredAlert(
      volumeOverride: 0.02,
      orderId: 12,
    );
    expect(
      soundCalls.map((c) => c.method),
      ['getAlertPolicy', 'showDeliveredNotification', 'playDeliveredSound'],
    );
    expect(
      soundCalls[2].arguments,
      {'soundType': 'chime', 'volume': 0.02},
    );

    soundCalls.clear();
    await DeliveryAlertService.playDeliveredAlert(volumeOverride: 1.5);
    expect(
      soundCalls[1].arguments,
      {'soundType': 'chime', 'volume': 1.0},
    );
  });

  test('concurrent playDeliveredAlert calls complete cleanly without interference',
      () async {
    mockSoundChannel(
      handler: (call) async {
        await Future<void>.delayed(const Duration(milliseconds: 5));
        if (call.method == 'getAlertPolicy') {
          return {'canPlaySound': true, 'canHaptic': true};
        }
        return true;
      },
    );

    await Future.wait([
      for (var i = 1; i <= 5; i++)
        DeliveryAlertService.playDeliveredAlert(
          soundTypeOverride: i.isEven ? 'bell' : 'chime',
          volumeOverride: 0.8,
          orderId: 200 + i,
        ),
    ]);

    expect(
      soundCalls.where((c) => c.method == 'getAlertPolicy').length,
      5,
    );
    expect(
      soundCalls.where((c) => c.method == 'showDeliveredNotification').length,
      5,
    );
    expect(
      soundCalls.where((c) => c.method == 'playDeliveredSound').length,
      5,
    );
    expect(platformCalls.length, 5);
  });

  test('non-Android platform skips native sound channel and gates SystemSound on volume',
      () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    mockSoundChannel(handler: (call) async => true);

    await DeliveryAlertService.syncBackgroundMonitor(hasActiveOrders: true);
    await DeliveryAlertService.playDeliveredAlert(
      volumeOverride: 0.01,
      orderId: 301,
    );

    expect(soundCalls, isEmpty);
    expect(platformCalls.map((c) => c.method), ['HapticFeedback.vibrate']);

    platformCalls.clear();
    await DeliveryAlertService.playDeliveredAlert(
      volumeOverride: 0.5,
      orderId: 302,
    );

    expect(soundCalls, isEmpty);
    expect(
      platformCalls.map((c) => c.method),
      ['HapticFeedback.vibrate', 'SystemSound.play'],
    );
  });

  test('syncBackgroundMonitor swallows PlatformException cleanly', () async {
    mockSoundChannel(
      handler: (call) async {
        throw PlatformException(code: 'MONITOR_ERROR', message: 'boom');
      },
    );

    await expectLater(
      DeliveryAlertService.syncBackgroundMonitor(
        hasActiveOrders: true,
        resetState: false,
      ),
      completes,
    );
  });
}
