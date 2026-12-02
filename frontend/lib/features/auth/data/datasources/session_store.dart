import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Where the client keeps credentials (ADR-003): mobile keeps a bearer token in the Keychain/
/// Keystore; web keeps nothing (the session is an HttpOnly cookie the browser manages).
abstract interface class SessionStore {
  Future<String?> readToken();

  Future<void> clear();
}

/// Web: no token can ever be written (SECURITY_DESIGN §2.4). There is no saveToken method.
class BrowserSessionStore implements SessionStore {
  const BrowserSessionStore();

  @override
  Future<String?> readToken() async => null;

  @override
  Future<void> clear() async {}
}

/// Android/iOS: flutter_secure_storage only (AC-18); never shared_preferences.
class SecureSessionStore implements SessionStore {
  SecureSessionStore(this._storage, {required this.platformName, Random? random}) : _random = random ?? Random.secure();

  static const _tokenKey = 'auth_token';
  static const _deviceKey = 'device_name';

  final FlutterSecureStorage _storage;
  final String platformName;
  final Random _random;

  @override
  Future<String?> readToken() => _storage.read(key: _tokenKey);

  Future<void> saveToken(String token) => _storage.write(key: _tokenKey, value: token);

  @override
  Future<void> clear() => _storage.delete(key: _tokenKey);

  /// A stable per-install name, so re-login replaces this device's token without revoking other
  /// devices' tokens (the API keeps one token per device_name).
  Future<String> deviceName() async {
    final existing = await _storage.read(key: _deviceKey);
    if (existing != null && existing.isNotEmpty) return existing;
    final suffix = List.generate(8, (_) => _random.nextInt(36).toRadixString(36)).join();
    final name = 'zylu-$platformName-$suffix';
    await _storage.write(key: _deviceKey, value: name);
    return name;
  }
}
