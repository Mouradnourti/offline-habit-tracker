import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/data/remote/api_client.dart';
import 'package:habit_tracker/domain/sync/sync_ports.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response json(int code, Object body) => http.Response(jsonEncode(body), code,
    headers: {'content-type': 'application/json'});

const _pull = {'habits': [], 'logs': [], 'goals': [], 'server_time': null};

void main() {
  test('a 401 triggers one silent refresh, saves the new tokens and retries', () async {
    var access = 'old';
    String? savedRefresh;
    final calls = <String>[];
    final client = MockClient((req) async {
      calls.add('${req.method} ${req.url.path} ${req.headers['Authorization']}');
      if (req.url.path == '/auth/refresh') {
        expect(jsonDecode(req.body)['refresh_token'], 'r1');
        return json(200, {'access_token': 'new', 'refresh_token': 'r2'});
      }
      return req.headers['Authorization'] == 'Bearer new'
          ? json(200, _pull)
          : json(401, {'detail': 'expired'});
    });
    final api = ApiClient(
      tokenReader: () async => access,
      refreshTokenReader: () async => 'r1',
      onTokens: (a, r) async {
        access = a;
        savedRefresh = r;
      },
      client: client,
      baseUrl: 'http://x',
    );
    final res = await api.pull(null);
    expect(res.habits, isEmpty);
    expect(access, 'new');
    expect(savedRefresh, 'r2');
    expect(calls.length, 3); // pull (401), refresh, pull (200)
  });

  test('refresh refused -> AuthSyncException (user must sign in again)', () async {
    final client = MockClient((req) async => json(401, {'detail': 'no'}));
    final api = ApiClient(
      tokenReader: () async => 'old',
      refreshTokenReader: () async => 'r1',
      client: client,
      baseUrl: 'http://x',
    );
    await expectLater(api.pull(null), throwsA(isA<AuthSyncException>()));
  });

  test('429 is treated as a retryable network condition', () async {
    final client = MockClient((req) async => json(429, {'detail': 'slow down'}));
    final api = ApiClient(
        tokenReader: () async => 't', client: client, baseUrl: 'http://x');
    await expectLater(api.pull(null), throwsA(isA<NetworkSyncException>()));
  });

  test('delete account surfaces a wrong password', () async {
    final client = MockClient((req) async => json(403, {'detail': 'Wrong password'}));
    final api = ApiClient(
        tokenReader: () async => 't', client: client, baseUrl: 'http://x');
    await expectLater(api.deleteAccount('bad'), throwsA(isA<AuthException>()));
  });
}
