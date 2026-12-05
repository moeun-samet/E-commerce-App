import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import '../core/storage/storage_service.dart';

class AnimationSettingsController extends ChangeNotifier {
  static final AnimationSettingsController instance =
      AnimationSettingsController._();

  AnimationSettingsController._();

  static const double minSpeed = 0.5;
  static const double maxSpeed = 2.5;

  double _speedMultiplier = 1.0;

  double get speedMultiplier => _speedMultiplier;

  /// Inverse scale applied to Flutter's global [timeDilation].
  /// Higher speed multiplier => shorter animation duration.
  double get durationScale => (1.0 / _speedMultiplier).clamp(0.4, 2.0);

  String get speedLabelKhmer {
    final formatted = '${_speedMultiplier.toStringAsFixed(1)}x';
    if (_speedMultiplier < 0.85) return 'យឺត ($formatted)';
    if (_speedMultiplier <= 1.2) return 'ធម្មតា ($formatted)';
    if (_speedMultiplier <= 1.75) return 'លឿន ($formatted)';
    return 'លឿនបំផុត ($formatted)';
  }

  Future<void> initialize() async {
    final storage = await StorageService.getInstance();
    final saved = storage.getAnimationSpeed();
    if (saved != null && saved >= minSpeed && saved <= maxSpeed) {
      _speedMultiplier = saved;
      timeDilation = durationScale;
      notifyListeners();
    }
  }

  Future<void> setSpeedMultiplier(double multiplier) async {
    final clamped = multiplier.clamp(minSpeed, maxSpeed);
    _speedMultiplier = (clamped * 10).round() / 10.0;
    timeDilation = durationScale;
    notifyListeners();

    final storage = await StorageService.getInstance();
    await storage.saveAnimationSpeed(_speedMultiplier);
  }

  Duration scaleDuration(Duration base) {
    return Duration(
      milliseconds: (base.inMilliseconds * durationScale).round().clamp(60, 2000),
    );
  }
}
