import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/sync/sync_ports.dart';

/// JWT in the platform keystore.
class SessionStore {
  SessionStore([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();
  final FlutterSecureStorage _storage;
  static const _key = 'jwt';

  static const _refreshKey = 'jwt_refresh';

  // Browsers without HTTPS have no WebCrypto, so secure storage can throw.
  // Reads then behave as "signed out" instead of crashing the app.
  Future<String?> _read(String k) async {
    try {
      return await _storage.read(key: k);
    } catch (_) {
      return null;
    }
  }

  Future<String?> readToken() => _read(_key);
  Future<String?> readRefreshToken() => _read(_refreshKey);
  Future<void> saveToken(String t) => _storage.write(key: _key, value: t);
  Future<void> saveTokens(String access, String? refresh) async {
    await _storage.write(key: _key, value: access);
    if (refresh != null) await _storage.write(key: _refreshKey, value: refresh);
  }

  Future<void> clear() async {
    try {
      await _storage.delete(key: _key);
      await _storage.delete(key: _refreshKey);
    } catch (_) {}
  }
}

/// `last_synced_at` (the server cursor) and small app flags.
class PrefsCursorStore implements SyncCursorStore {
  PrefsCursorStore(this._prefs);
  final SharedPreferences _prefs;
  static const _key = 'last_synced_at';

  @override
  Future<DateTime?> read() async {
    final s = _prefs.getString(_key);
    return s == null ? null : DateTime.parse(s).toUtc();
  }

  @override
  Future<void> write(DateTime cursor) =>
      _prefs.setString(_key, cursor.toUtc().toIso8601String());

  /// Used on sign-out/sign-in as a different user so a new account does a full pull.
  Future<void> reset() => _prefs.remove(_key);
}
