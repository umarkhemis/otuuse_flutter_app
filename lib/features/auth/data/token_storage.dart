import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class TokenStorage {
  const TokenStorage();

  static const _storage = FlutterSecureStorage(
    webOptions: WebOptions(
      dbName: 'otuuse_transport',
      publicKey: 'otuuse_transport_key',
    ),
  );

  static final _cache = <String, String?>{};

  static const _accessKey      = 'access_token';
  static const _refreshKey     = 'refresh_token';
  static const _userIdKey      = 'user_id';
  static const _userRoleKey    = 'user_role';
  static const _userNameKey    = 'user_name';
  static const _mustChangeKey  = 'must_change_password';

  Future<String?> getAccessToken() async {
    try { return await _storage.read(key: _accessKey) ?? _cache[_accessKey]; }
    catch (_) { return _cache[_accessKey]; }
  }

  Future<String?> getRefreshToken() async {
    try { return await _storage.read(key: _refreshKey) ?? _cache[_refreshKey]; }
    catch (_) { return _cache[_refreshKey]; }
  }

  Future<String?> getUserId() async {
    try { return await _storage.read(key: _userIdKey) ?? _cache[_userIdKey]; }
    catch (_) { return _cache[_userIdKey]; }
  }

  Future<String?> getRole() async {
    try { return await _storage.read(key: _userRoleKey) ?? _cache[_userRoleKey]; }
    catch (_) { return _cache[_userRoleKey]; }
  }

  Future<String?> getName() async {
    try { return await _storage.read(key: _userNameKey) ?? _cache[_userNameKey]; }
    catch (_) { return _cache[_userNameKey]; }
  }

  Future<bool> getMustChangePassword() async {
    try {
      final val = await _storage.read(key: _mustChangeKey) ?? _cache[_mustChangeKey];
      return val == 'true';
    } catch (_) {
      return _cache[_mustChangeKey] == 'true';
    }
  }

  Future<void> saveMustChangePassword(bool value) async {
    _cache[_mustChangeKey] = value.toString();
    try { await _storage.write(key: _mustChangeKey, value: value.toString()); }
    catch (_) {}
  }

  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
    required String userId,
    required String role,
    String name = '',
    bool mustChangePassword = false,
  }) async {
    _cache[_accessKey]     = accessToken;
    _cache[_refreshKey]    = refreshToken;
    _cache[_userIdKey]     = userId;
    _cache[_userRoleKey]   = role;
    _cache[_userNameKey]   = name;
    _cache[_mustChangeKey] = mustChangePassword.toString();
    try {
      await Future.wait([
        _storage.write(key: _accessKey,     value: accessToken),
        _storage.write(key: _refreshKey,    value: refreshToken),
        _storage.write(key: _userIdKey,     value: userId),
        _storage.write(key: _userRoleKey,   value: role),
        _storage.write(key: _userNameKey,   value: name),
        _storage.write(key: _mustChangeKey, value: mustChangePassword.toString()),
      ]);
    } catch (_) {}
  }

  Future<void> clear() async {
    _cache.clear();
    try { await _storage.deleteAll(); } catch (_) {}
  }
}
