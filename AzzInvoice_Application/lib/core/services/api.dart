import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/business.dart';

const _base = String.fromEnvironment('API_URL');

class ApiError implements Exception {
  ApiError(this.message, [this.fields = const {}, this.status = 0]);
  final int status;
  final String message;
  final Map<String, String> fields;
}

Future<dynamic> _send(String method, String path, {Object? body, String? token}) async {
  final req = http.Request(method, Uri.parse('$_base/api$path'))..headers['Accept'] = 'application/json';
  if (token != null) req.headers['Authorization'] = 'Token $token';
  if (body != null) {
    req.headers['Content-Type'] = 'application/json';
    req.body = jsonEncode(body);
  }
  final client = http.Client();
  final http.Response res;
  try {
    res = await http.Response.fromStream(await client.send(req)).timeout(const Duration(seconds: 20));
  } catch (_) {
    throw ApiError('Could not reach the server. Try again in a moment.');
  } finally {
    client.close();
  }
  if (res.statusCode == 204) return null;
  dynamic data;
  try {
    data = jsonDecode(utf8.decode(res.bodyBytes));
  } catch (_) {}
  if (res.statusCode < 300) return data;
  if (res.statusCode == 429) throw ApiError('Too many attempts. Wait a minute and try again.');
  final f = <String, String>{
    if (data is Map)
      for (final e in data.entries) '${e.key}': e.value is List ? '${(e.value as List).firstOrNull ?? ''}' : '${e.value}',
  };
  throw ApiError(f['detail'] ?? f['non_field_errors'] ?? 'Something went wrong. Try again.', f, res.statusCode);
}

/// Signs in or up, then fetches the account's shops.
Future<({String login, String token, List<Business> shops})> authenticate(bool signup, String login, String password) async {
  final r = await _send('POST', '/auth/${signup ? 'signup' : 'login'}/', body: {'login': login, 'password': password});
  final token = r['token'] as String;
  var shops = <Business>[];
  try {
    final list = await _send('GET', '/businesses/', token: token) as List;
    shops = [for (final b in list) Business.fromJson((b as Map).cast())];
  } catch (_) {}
  return (login: r['user']['login'] as String, token: token, shops: shops);
}

Future<Map> gstLookup(String gstin, String? token) async => await _send('GET', '/gst/lookup/?gstin=$gstin', token: token) as Map;

Future<void> saveBusiness(Business b, String token) async =>
    await _send('PUT', '/businesses/${Uri.encodeComponent(b.id)}/', body: b.toJson(), token: token);

Future<void> pushSync(String device, List<Map<String, dynamic>> changes, String token) async =>
    await _send('POST', '/sync/', body: {'device': device, 'changes': changes}, token: token);

Future<Map> pullSync(int offset, String? since, String token) async =>
    await _send('GET', '/sync/?offset=$offset${since == null ? '' : '&since=${Uri.encodeQueryComponent(since)}'}', token: token) as Map;

Future<List<Business>> listBusinesses(String token) async => [
  for (final b in await _send('GET', '/businesses/', token: token) as List) Business.fromJson((b as Map).cast()),
];

/// Throws [ApiError] with status 401 when the server no longer knows this user.
Future<void> checkSession(String token) async => await _send('GET', '/auth/me/', token: token);

Future<void> logout(String? token) async => await _send('POST', '/auth/logout/', token: token);
