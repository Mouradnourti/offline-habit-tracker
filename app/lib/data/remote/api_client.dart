import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../domain/models.dart';
import '../../domain/sync/sync_ports.dart';

/// Android emulator reaches the host machine at 10.0.2.2.
/// Override: flutter run --dart-define=API_BASE_URL=http://192.168.x.x:8000
const apiBaseUrl =
    String.fromEnvironment('API_BASE_URL', defaultValue: 'http://10.0.2.2:8000');

class AuthException implements Exception {
  AuthException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// HTTP implementation of [SyncRemote] + auth calls.
class ApiClient implements SyncRemote {
  ApiClient({
    required this.tokenReader,
    http.Client? client,
    this.baseUrl = apiBaseUrl,
    this.timeout = const Duration(seconds: 20),
  }) : _http = client ?? http.Client();

  final Future<String?> Function() tokenReader;
  final http.Client _http;
  final String baseUrl;
  final Duration timeout;

  // ---- auth ----

  Future<String> register(String email, String password) =>
      _auth('/auth/register', email, password);

  Future<String> login(String email, String password) =>
      _auth('/auth/login', email, password);

  Future<String> _auth(String path, String email, String password) async {
    final res = await _send(() => _http.post(
          Uri.parse('$baseUrl$path'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'email': email, 'password': password}),
        ));
    final body = jsonDecode(res.body);
    if (res.statusCode == 200 || res.statusCode == 201) {
      return body['access_token'] as String;
    }
    final detail = body is Map ? body['detail'] : null;
    throw AuthException(detail is String ? detail : 'Authentication failed');
  }

  // ---- sync ----

  @override
  Future<PushResponse> push(PushRequest request) async {
    final res = await _authed((token) => _http.post(
          Uri.parse('$baseUrl/sync'),
          headers: _headers(token),
          body: jsonEncode({
            'habits': request.habits.map((h) => h.toWire()).toList(),
            'logs': request.logs.map((l) => l.toWire()).toList(),
          }),
        ));
    final j = jsonDecode(res.body) as Map<String, dynamic>;
    final c = j['conflicts'] as Map<String, dynamic>;
    return PushResponse(
      appliedHabits: _ids(j['applied_habits']),
      appliedLogs: _ids(j['applied_logs']),
      conflictHabits: _list(c['habits'], Habit.fromWire),
      conflictLogs: _list(c['logs'], HabitLog.fromWire),
      rejected: _ids(j['rejected']),
    );
  }

  @override
  Future<PullResponse> pull(DateTime? since) async {
    final uri = Uri.parse('$baseUrl/sync').replace(queryParameters: {
      if (since != null) 'since': since.toUtc().toIso8601String(),
    });
    final res = await _authed((token) => _http.get(uri, headers: _headers(token)));
    final j = jsonDecode(res.body) as Map<String, dynamic>;
    final st = j['server_time'] as String?;
    return PullResponse(
      habits: _list(j['habits'], Habit.fromWire),
      logs: _list(j['logs'], HabitLog.fromWire),
      serverTime: st == null ? null : DateTime.parse(st).toUtc(),
    );
  }

  // ---- helpers ----

  Map<String, String> _headers(String token) => {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      };

  Future<http.Response> _authed(
      Future<http.Response> Function(String token) call) async {
    final token = await tokenReader();
    if (token == null) throw AuthSyncException();
    final res = await _send(() => call(token));
    if (res.statusCode == 401) throw AuthSyncException();
    if (res.statusCode >= 500) {
      throw NetworkSyncException('Server error ${res.statusCode}');
    }
    if (res.statusCode >= 400) {
      // A 4xx we can't fix by retrying; surface as a generic error.
      throw StateError('Sync request rejected (${res.statusCode}): ${res.body}');
    }
    return res;
  }

  Future<http.Response> _send(Future<http.Response> Function() call) async {
    try {
      return await call().timeout(timeout);
    } on SocketException catch (e) {
      throw NetworkSyncException(e.message);
    } on http.ClientException catch (e) {
      throw NetworkSyncException(e.message);
    } on TimeoutException {
      throw NetworkSyncException('Request timed out');
    }
  }

  Set<String> _ids(Object? v) => {for (final e in (v as List? ?? [])) e as String};

  List<T> _list<T>(Object? v, T Function(Map<String, dynamic>) f) =>
      [for (final e in (v as List? ?? [])) f(e as Map<String, dynamic>)];
}
