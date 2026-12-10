import 'dart:async';
import 'dart:convert';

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
    this.refreshTokenReader,
    this.onTokens,
    http.Client? client,
    this.baseUrl = apiBaseUrl,
    this.timeout = const Duration(seconds: 20),
  }) : _http = client ?? http.Client();

  final Future<String?> Function() tokenReader;

  /// When set, a 401 triggers one silent token refresh and a retry.
  final Future<String?> Function()? refreshTokenReader;

  /// Called with every new (access, refresh) pair so the app can persist it.
  final Future<void> Function(String access, String? refresh)? onTokens;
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
      final access = body['access_token'] as String;
      await onTokens?.call(access, body['refresh_token'] as String?);
      return access;
    }
    final detail = body is Map ? body['detail'] : null;
    throw AuthException(detail is String ? detail : 'Authentication failed');
  }

  /// Trades the refresh token for a new pair. Returns the new access token,
  /// or null if there is no refresh token or the server refused it.
  Future<String?> _refresh() async {
    final refresh = await refreshTokenReader?.call();
    if (refresh == null) return null;
    final res = await _send(() => _http.post(
          Uri.parse('$baseUrl/auth/refresh'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'refresh_token': refresh}),
        ));
    if (res.statusCode != 200) return null;
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final access = body['access_token'] as String;
    await onTokens?.call(access, body['refresh_token'] as String?);
    return access;
  }

  // ---- account ----

  Future<void> requestPasswordReset(String email) async {
    await _send(() => _http.post(
          Uri.parse('$baseUrl/auth/password-reset/request'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'email': email}),
        ));
  }

  Future<void> confirmPasswordReset(String token, String newPassword) async {
    final res = await _send(() => _http.post(
          Uri.parse('$baseUrl/auth/password-reset/confirm'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'token': token.trim(), 'new_password': newPassword}),
        ));
    if (res.statusCode != 204) throw AuthException(_detail(res, 'Reset failed'));
  }

  /// Permanently deletes the server account and its data.
  Future<void> deleteAccount(String password) async {
    final res = await _authed((t) => _http.post(
          Uri.parse('$baseUrl/auth/delete-account'),
          headers: _headers(t),
          body: jsonEncode({'password': password}),
        ), allow: {403});
    if (res.statusCode == 403) throw AuthException('Wrong password');
  }

  String _detail(http.Response res, String fallback) {
    try {
      final b = jsonDecode(res.body);
      final d = b is Map ? b['detail'] : null;
      return d is String ? d : fallback;
    } catch (_) {
      return fallback;
    }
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
            'goals': request.goals.map((g) => g.toWire()).toList(),
            'cards': request.cards.map((c) => c.toWire()).toList(),
            'marks': request.marks.map((m) => m.toWire()).toList(),
            'lessons': request.lessons.map((l) => l.toWire()).toList(),
          }),
        ));
    final j = jsonDecode(res.body) as Map<String, dynamic>;
    final c = j['conflicts'] as Map<String, dynamic>;
    return PushResponse(
      appliedHabits: _ids(j['applied_habits']),
      appliedLogs: _ids(j['applied_logs']),
      appliedGoals: _ids(j['applied_goals']),
      appliedCards: _ids(j['applied_cards']),
      appliedMarks: _ids(j['applied_marks']),
      appliedLessons: _ids(j['applied_lessons']),
      conflictHabits: _list(c['habits'], Habit.fromWire),
      conflictLogs: _list(c['logs'], HabitLog.fromWire),
      conflictGoals: _list(c['goals'], Goal.fromWire),
      conflictCards: _list(c['cards'], Flashcard.fromWire),
      conflictMarks: _list(c['marks'], Mark.fromWire),
      conflictLessons: _list(c['lessons'], Lesson.fromWire),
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
      goals: _list(j['goals'], Goal.fromWire),
      cards: _list(j['cards'], Flashcard.fromWire),
      marks: _list(j['marks'], Mark.fromWire),
      lessons: _list(j['lessons'], Lesson.fromWire),
      serverTime: st == null ? null : DateTime.parse(st).toUtc(),
    );
  }

  // ---- helpers ----

  Map<String, String> _headers(String token) => {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      };

  Future<http.Response> _authed(
      Future<http.Response> Function(String token) call,
      {Set<int> allow = const {}}) async {
    final token = await tokenReader();
    if (token == null) throw AuthSyncException();
    var res = await _send(() => call(token));
    if (res.statusCode == 401) {
      final fresh = await _refresh();
      if (fresh == null) throw AuthSyncException();
      res = await _send(() => call(fresh));
      if (res.statusCode == 401) throw AuthSyncException();
    }
    if (allow.contains(res.statusCode)) return res;
    if (res.statusCode == 429) throw NetworkSyncException('Rate limited, will retry');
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
