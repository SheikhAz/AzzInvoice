// Web build: browser storage under the same key as the React app.
import 'package:shared_preferences/shared_preferences.dart';

const _key = 'rangbill.v1';

Future<String?> readData() => SharedPreferencesAsync().getString(_key);
Future<void> writeData(String json) => SharedPreferencesAsync().setString(_key, json);
Future<void> clearData() => SharedPreferencesAsync().remove(_key);
