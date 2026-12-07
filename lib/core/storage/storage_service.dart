import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class StorageService {
  static StorageService? _instance;
  static SharedPreferences? _prefs;
  static Future<StorageService>? _initializing;

  StorageService._();

  static Future<StorageService> getInstance() async {
    if (_instance != null && _prefs != null) {
      return _instance!;
    }
    _initializing ??= () async {
      _prefs ??= await SharedPreferences.getInstance();
      _instance ??= StorageService._();
      return _instance!;
    }();
    try {
      return await _initializing!;
    } finally {
      _initializing = null;
    }
  }

  // Keys
  static const String keyToken = 'omni_auth_token';
  static const String keyUser = 'omni_auth_user';
  static const String keyServerUrl = 'omni_server_url';
  static const String keySelectedBranch = 'omni_selected_branch';
  static const String keyDeliveryAddress = 'omni_delivery_address';
  static const String keyContactPhone = 'omni_contact_phone';
  static const String keyDeliveryNote = 'omni_delivery_note';
  static const String keyDeliveryLatitude = 'omni_delivery_latitude';
  static const String keyDeliveryLongitude = 'omni_delivery_longitude';
  static const String keyAnimationSpeed = 'omni_animation_speed';
  static const String keyLocaleCode = 'omni_locale_code';
  static const String keyThemeMode = 'omni_theme_mode';
  static const String keyCachedBootstrap = 'omni_cached_bootstrap';
  static const String keyCachedMyOrders = 'omni_cached_my_orders';
  static const String keyDeliverySoundType = 'omni_delivery_sound_type';
  static const String keyDeliverySoundVolume = 'omni_delivery_sound_volume';

  // Token Management
  Future<bool> saveToken(String token) async {
    return await _prefs?.setString(keyToken, token) ?? false;
  }

  String? getToken() {
    return _prefs?.getString(keyToken);
  }

  Future<bool> clearToken() async {
    return await _prefs?.remove(keyToken) ?? false;
  }

  // User Data Management
  Future<bool> saveUser(Map<String, dynamic> userMap) async {
    return await _prefs?.setString(keyUser, jsonEncode(userMap)) ?? false;
  }

  Map<String, dynamic>? getUser() {
    final raw = _prefs?.getString(keyUser);
    if (raw == null) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  Future<bool> clearUser() async {
    return await _prefs?.remove(keyUser) ?? false;
  }

  // Server URL
  Future<bool> saveServerUrl(String url) async {
    return await _prefs?.setString(keyServerUrl, url) ?? false;
  }

  String? getServerUrl() {
    return _prefs?.getString(keyServerUrl);
  }

  // Delivery Address & Phone
  Future<bool> saveDeliveryAddress(String address) async {
    return await _prefs?.setString(keyDeliveryAddress, address) ?? false;
  }

  String? getDeliveryAddress() {
    return _prefs?.getString(keyDeliveryAddress);
  }

  Future<bool> saveContactPhone(String phone) async {
    return await _prefs?.setString(keyContactPhone, phone) ?? false;
  }

  String? getContactPhone() {
    return _prefs?.getString(keyContactPhone);
  }

  Future<bool> saveDeliveryNote(String note) async {
    return await _prefs?.setString(keyDeliveryNote, note) ?? false;
  }

  String? getDeliveryNote() {
    return _prefs?.getString(keyDeliveryNote);
  }

  double? getDeliveryLatitude() {
    return _prefs?.getDouble(keyDeliveryLatitude);
  }

  double? getDeliveryLongitude() {
    return _prefs?.getDouble(keyDeliveryLongitude);
  }

  Future<bool> saveDeliveryLocation({
    required double? latitude,
    required double? longitude,
  }) async {
    if ((latitude == null) != (longitude == null)) {
      throw ArgumentError('Both delivery coordinates must be saved together.');
    }
    if (latitude != null &&
        (!latitude.isFinite ||
            !longitude!.isFinite ||
            latitude < -90 ||
            latitude > 90 ||
            longitude < -180 ||
            longitude > 180)) {
      throw ArgumentError('Delivery coordinates are outside valid ranges.');
    }

    final prefs = _prefs;
    if (prefs == null) return false;
    if (latitude == null) {
      final results = await Future.wait([
        prefs.remove(keyDeliveryLatitude),
        prefs.remove(keyDeliveryLongitude),
      ]);
      return results.every((saved) => saved);
    }

    final results = await Future.wait([
      prefs.setDouble(keyDeliveryLatitude, latitude),
      prefs.setDouble(keyDeliveryLongitude, longitude!),
    ]);
    return results.every((saved) => saved);
  }

  // Branch
  Future<bool> saveSelectedBranch(String branchName) async {
    return await _prefs?.setString(keySelectedBranch, branchName) ?? false;
  }

  String? getSelectedBranch() {
    return _prefs?.getString(keySelectedBranch);
  }

  // Animation Speed Multiplier (0.5x - 2.5x)
  Future<bool> saveAnimationSpeed(double speed) async {
    return await _prefs?.setDouble(keyAnimationSpeed, speed) ?? false;
  }

  double? getAnimationSpeed() {
    return _prefs?.getDouble(keyAnimationSpeed);
  }

  // Language ('km' | 'en')
  Future<bool> saveLocaleCode(String code) async {
    return await _prefs?.setString(keyLocaleCode, code) ?? false;
  }

  String? getLocaleCode() {
    return _prefs?.getString(keyLocaleCode);
  }

  // Theme Mode ('light' | 'dark')
  Future<bool> saveThemeMode(String mode) async {
    return await _prefs?.setString(keyThemeMode, mode) ?? false;
  }

  String? getThemeMode() {
    return _prefs?.getString(keyThemeMode);
  }

  // Delivery Notification Sound & Volume
  Future<bool> saveDeliverySoundType(String soundType) async {
    return await _prefs?.setString(keyDeliverySoundType, soundType) ?? false;
  }

  String? getDeliverySoundType() {
    return _prefs?.getString(keyDeliverySoundType);
  }

  Future<bool> saveDeliverySoundVolume(double volume) async {
    return await _prefs?.setDouble(keyDeliverySoundVolume, volume) ?? false;
  }

  double? getDeliverySoundVolume() {
    return _prefs?.getDouble(keyDeliverySoundVolume);
  }

  // Cached catalog bootstrap (categories, branches, products)
  Future<bool> saveBootstrapCache(Map<String, dynamic> data) async {
    return await _prefs?.setString(keyCachedBootstrap, jsonEncode(data)) ?? false;
  }

  Map<String, dynamic>? getBootstrapCache() {
    final raw = _prefs?.getString(keyCachedBootstrap);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  Future<bool> saveMyOrdersCache(List<dynamic> data) async {
    return await _prefs?.setString(keyCachedMyOrders, jsonEncode(data)) ?? false;
  }

  List<dynamic>? getMyOrdersCache() {
    final raw = _prefs?.getString(keyCachedMyOrders);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is List ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  // Full Logout
  Future<void> clearAuth() async {
    await _prefs?.remove(keyToken);
    await _prefs?.remove(keyUser);
    await _prefs?.remove(keyCachedMyOrders);
  }
}
