import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

class SharedPreferencesManager {
  final SharedPreferences sharedPreferences;

  static const String keyAccessToken = 'accessToken';
  static const String keyUserData = 'user_data';
  static const String keyRole = 'user_role';
  static const String keyFcmToken = 'fcm_token';

  /// Random id of this install. The server keeps one push token per id.
  String deviceId() {
    final saved = getString('device_id') ?? '';
    if (saved.isNotEmpty) return saved;
    final random = Random.secure();
    final id = List.generate(
            16, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'))
        .join();
    putString('device_id', id);
    return id;
  }

  SharedPreferencesManager({required this.sharedPreferences});

  Future<bool> putBool(String key, bool value) =>
      sharedPreferences.setBool(key, value);

  bool getBool(String key) => sharedPreferences.getBool(key) ?? false;

  Future<bool> putDouble(String key, double value) =>
      sharedPreferences.setDouble(key, value);

  double? getDouble(String key) => sharedPreferences.getDouble(key);

  Future<bool> putInt(String key, int value) =>
      sharedPreferences.setInt(key, value);

  int? getInt(String key) => sharedPreferences.getInt(key);

  Future<bool> putString(String key, String value) =>
      sharedPreferences.setString(key, value);

  String? getString(String key) => sharedPreferences.getString(key);

  Future<bool> putStringList(String key, List<String> value) =>
      sharedPreferences.setStringList(key, value);

  Future<bool> putCartString(String key, List<String> value) =>
      sharedPreferences.setStringList(key, value);

  List<String>? getStringList(String key) =>
      sharedPreferences.getStringList(key);

  bool isKeyExists(String key) => sharedPreferences.containsKey(key);

  Future<bool> clearKey(String key) => sharedPreferences.remove(key);

  Future<bool> clearAll() => sharedPreferences.clear();
}
