import 'package:flutter/material.dart';
import '../core/storage/storage_service.dart';

class AppSettingsController extends ChangeNotifier {
  static final AppSettingsController instance = AppSettingsController._();

  AppSettingsController._();

  String _localeCode = 'km'; // 'km' | 'en'
  ThemeMode _themeMode = ThemeMode.light;

  String get localeCode => _localeCode;
  bool get isEnglish => _localeCode == 'en';
  bool get isKhmer => _localeCode == 'km';
  ThemeMode get themeMode => _themeMode;
  bool get isDarkMode => _themeMode == ThemeMode.dark;

  String tr(String km, String en) => _localeCode == 'en' ? en : km;

  Future<void> initialize() async {
    final storage = await StorageService.getInstance();
    final savedLocale = storage.getLocaleCode();
    final savedTheme = storage.getThemeMode();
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
}
