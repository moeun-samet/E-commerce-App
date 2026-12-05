import 'package:flutter/material.dart';
import '../core/storage/storage_service.dart';

class AppSettingsController extends ChangeNotifier {
  static final AppSettingsController instance = AppSettingsController._();

  AppSettingsController._();

  String _localeCode = 'km'; // 'km' | 'en'
  ThemeMode _themeMode = ThemeMode.light;
  String _deliverySoundType = 'chime'; // 'chime' | 'bell' | 'ringtone' | 'alert'
  double _deliverySoundVolume = 0.85;

  String get localeCode => _localeCode;
  bool get isEnglish => _localeCode == 'en';
  bool get isKhmer => _localeCode == 'km';
  ThemeMode get themeMode => _themeMode;
  bool get isDarkMode => _themeMode == ThemeMode.dark;
  String get deliverySoundType => _deliverySoundType;
  double get deliverySoundVolume => _deliverySoundVolume;

  String tr(String km, String en) => _localeCode == 'en' ? en : km;

  String deliverySoundLabel(String type) {
    switch (type) {
      case 'bell':
        return tr('សំឡេងកណ្តឹង (Bell)', 'Bell Ding');
      case 'ringtone':
        return tr('សំឡេងទូរស័ព្ទ (Ringtone)', 'Phone Ringtone');
      case 'alert':
        return tr('សំឡេងដាស់ខ្លាំង (Alert)', 'Loud Alert');
      case 'chime':
      default:
        return tr('សំឡេងរោទ៍ស្រាល (Chime)', 'Gentle Chime');
    }
  }

  Future<void> initialize() async {
    final storage = await StorageService.getInstance();
    final savedLocale = storage.getLocaleCode();
    final savedTheme = storage.getThemeMode();
    final savedSound = storage.getDeliverySoundType();
    final savedVolume = storage.getDeliverySoundVolume();
    var changed = false;

    if (savedLocale == 'en' || savedLocale == 'km') {
      _localeCode = savedLocale!;
      changed = true;
    }
    if (savedTheme == 'dark') {
      _themeMode = ThemeMode.dark;
      changed = true;
    } else if (savedTheme == 'light') {
      _themeMode = ThemeMode.light;
      changed = true;
    }
    if (savedSound == 'chime' ||
        savedSound == 'bell' ||
        savedSound == 'ringtone' ||
        savedSound == 'alert') {
      _deliverySoundType = savedSound!;
      changed = true;
    }
    if (savedVolume != null) {
      _deliverySoundVolume = savedVolume.clamp(0.0, 1.0);
      changed = true;
    }
    if (changed) notifyListeners();
  }

  Future<void> setLocaleCode(String code) async {
    if (code != 'km' && code != 'en') return;
    if (_localeCode == code) return;
    _localeCode = code;
    notifyListeners();
    final storage = await StorageService.getInstance();
    await storage.saveLocaleCode(code);
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
    final storage = await StorageService.getInstance();
    await storage.saveThemeMode(mode == ThemeMode.dark ? 'dark' : 'light');
  }

  Future<void> setDeliverySoundType(String type) async {
    if (type != 'chime' &&
        type != 'bell' &&
        type != 'ringtone' &&
        type != 'alert') {
      return;
    }
    if (_deliverySoundType == type) return;
    _deliverySoundType = type;
    notifyListeners();
    final storage = await StorageService.getInstance();
    await storage.saveDeliverySoundType(type);
  }

  Future<void> setDeliverySoundVolume(double volume) async {
    final clamped = volume.clamp(0.0, 1.0);
    if ((_deliverySoundVolume - clamped).abs() < 0.005) return;
    _deliverySoundVolume = clamped;
    notifyListeners();
    final storage = await StorageService.getInstance();
    await storage.saveDeliverySoundVolume(clamped);
  }
}
