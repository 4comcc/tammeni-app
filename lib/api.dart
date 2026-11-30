import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiException implements Exception {
  ApiException(this.status, this.message);
  final int status; // 0 = network failure
  final String message;
  @override
  String toString() => 'ApiException($status): $message';
}

/// Thin client for the Tammeni API (see ../tammeni-api).
/// Point it at your server with: flutter run --dart-define=API_URL=https://your-app.vercel.app
class Api {
  Api._();
  static final Api instance = Api._();

  static const String baseUrl =
      String.fromEnvironment('API_URL', defaultValue: 'http://10.0.2.2:3000'); // Android emulator → host

  static const _tokenKey = 'token';
  static const _userIdKey = 'userId';
  static const _nameKey = 'name';

  String? token;
  String? userId;
  String? name;

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    token = p.getString(_tokenKey);
    userId = p.getString(_userIdKey);
    name = p.getString(_nameKey);
  }

  bool get signedIn => token != null && userId != null;

  Future<Map<String, dynamic>> _send(String method, String path, {Object? body}) async {
    final uri = Uri.parse('$baseUrl$path');
    final headers = <String, String>{
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
    http.Response res;
    try {
      final encoded = body == null ? null : jsonEncode(body);
      switch (method) {
        case 'GET':
          res = await http.get(uri, headers: headers).timeout(const Duration(seconds: 20));
        case 'POST':
          res = await http.post(uri, headers: headers, body: encoded).timeout(const Duration(seconds: 20));
        case 'PATCH':
          res = await http.patch(uri, headers: headers, body: encoded).timeout(const Duration(seconds: 20));
        case 'DELETE':
          res = await http.delete(uri, headers: headers).timeout(const Duration(seconds: 20));
        default:
          throw ArgumentError('Unsupported method $method');
      }
    } catch (_) {
      throw ApiException(0, 'network');
    }
    Map<String, dynamic> data = {};
    if (res.body.isNotEmpty) {
      try {
        final decoded = jsonDecode(res.body);
        if (decoded is Map<String, dynamic>) data = decoded;
      } catch (_) {}
    }
    if (res.statusCode >= 400) {
      throw ApiException(res.statusCode, (data['error'] as String?) ?? 'error');
    }
    return data;
  }

  Future<void> register({required String name, required String locale, required String timezone}) async {
    final data = await _send('POST', '/api/auth/register', body: {
      'name': name,
      'locale': locale,
      'timezone': timezone,
    });
    token = data['token'] as String;
    userId = data['userId'] as String;
    this.name = name;
    final p = await SharedPreferences.getInstance();
    await p.setString(_tokenKey, token!);
    await p.setString(_userIdKey, userId!);
    await p.setString(_nameKey, name);
  }

  Future<void> signOut() async {
    token = null;
    userId = null;
    name = null;
    final p = await SharedPreferences.getInstance();
    await p.clear();
  }

  Future<List<Map<String, dynamic>>> circles() async {
    final data = await _send('GET', '/api/circles');
    return (data['circles'] as List).cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> circle(String id) => _send('GET', '/api/circles/$id');

  Future<Map<String, dynamic>> createCircle({required String name, required String role, required String checkinTime}) =>
      _send('POST', '/api/circles', body: {'name': name, 'role': role, 'checkinTime': checkinTime});

  Future<Map<String, dynamic>> joinCircle({required String code, required String role, required String checkinTime}) =>
      _send('POST', '/api/circles/join', body: {'code': code, 'role': role, 'checkinTime': checkinTime});

  Future<void> checkIn() => _send('POST', '/api/checkins');

  Future<void> claimAlert(String alertId) => _send('POST', '/api/alerts/$alertId/claim');

  Future<void> updateMyMembership(String circleId, {String? role, String? checkinTime, Object? pausedUntil = _unset}) {
    final body = <String, dynamic>{
      if (role != null) 'role': role,
      if (checkinTime != null) 'checkinTime': checkinTime,
      if (!identical(pausedUntil, _unset)) 'pausedUntil': pausedUntil,
    };
    return _send('PATCH', '/api/circles/$circleId/me', body: body);
  }

  Future<void> leaveCircle(String circleId) => _send('DELETE', '/api/circles/$circleId/me');

  Future<void> updateTimezone(String tz) => _send('PATCH', '/api/me', body: {'timezone': tz});

  Future<void> setPushToken(String token) => _send('PATCH', '/api/me', body: {'pushToken': token});
}

const Object _unset = Object();
