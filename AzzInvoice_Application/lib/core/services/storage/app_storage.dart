import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'storage_io.dart' if (dart.library.js_interop) 'storage_web.dart' as data;

/// Everything the app keeps on the device.
class AppStorage {
  const AppStorage();

  static const _themeKey = 'rangbill.theme';
  static const _tokenKey = 'rangbill.token';
  static const _lockKey = 'rangbill.lock';
  static const _secure = FlutterSecureStorage();

  /// PIN hash and fingerprint choice.
  Future<String?> readLock() => _secure.read(key: _lockKey);
  Future<void> writeLock(String? json) =>
      json == null ? _secure.delete(key: _lockKey) : _secure.write(key: _lockKey, value: json);

  Future<String?> readData() => data.readData();
  Future<void> writeData(String json) => data.writeData(json);
  Future<void> clearData() => data.clearData();

  /// A token that cannot be read only means signing in again.
  Future<String?> readToken() async {
    try {
      return await _secure.read(key: _tokenKey);
    } catch (_) {
      return null;
    }
  }

  Future<void> writeToken(String? token) =>
      token == null ? _secure.delete(key: _tokenKey) : _secure.write(key: _tokenKey, value: token);

  Future<String?> readTheme() async {
    try {
      return await SharedPreferencesAsync().getString(_themeKey);
    } catch (_) {
      return null;
    }
  }

  Future<void> writeTheme(String theme) => SharedPreferencesAsync().setString(_themeKey, theme);
}
