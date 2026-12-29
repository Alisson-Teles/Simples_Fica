import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract class TokenStorage {
  Future<void> saveSession({required String token, DateTime? expiraEm});

  Future<String?> readToken();

  Future<DateTime?> readExpiration();

  Future<void> clear();
}

class SecureTokenStorage implements TokenStorage {
  static const _keyToken = 'simplesfica_auth_token';
  static const _keyExpiraEm = 'simplesfica_auth_expira_em';

  final FlutterSecureStorage _storage;

  SecureTokenStorage({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  @override
  Future<void> saveSession({required String token, DateTime? expiraEm}) async {
    // Publish the token last so a partial write cannot reuse a previous expiry.
    await _storage.delete(key: _keyToken);
    if (expiraEm != null) {
      await _storage.write(
        key: _keyExpiraEm,
        value: expiraEm.toUtc().toIso8601String(),
      );
    } else {
      await _storage.delete(key: _keyExpiraEm);
    }
    await _storage.write(key: _keyToken, value: token);
  }

  @override
  Future<String?> readToken() {
    return _storage.read(key: _keyToken);
  }

  @override
  Future<DateTime?> readExpiration() async {
    final valor = await _storage.read(key: _keyExpiraEm);
    if (valor == null || valor.trim().isEmpty) {
      return null;
    }
    return DateTime.tryParse(valor)?.toUtc();
  }

  @override
  Future<void> clear() async {
    await _storage.delete(key: _keyToken);
    await _storage.delete(key: _keyExpiraEm);
  }
}

class InMemoryTokenStorage implements TokenStorage {
  String? _token;
  DateTime? _expiraEm;

  @override
  Future<void> saveSession({required String token, DateTime? expiraEm}) async {
    _token = token;
    _expiraEm = expiraEm?.toUtc();
  }

  @override
  Future<String?> readToken() async => _token;

  @override
  Future<DateTime?> readExpiration() async => _expiraEm;

  @override
  Future<void> clear() async {
    _token = null;
    _expiraEm = null;
  }
}
