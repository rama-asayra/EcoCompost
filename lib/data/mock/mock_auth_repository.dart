import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

import '../../domain/auth.dart';
import 'demo_preferences.dart';
import 'demo_store.dart';

class MockAuthRepository implements AuthRepository {
  MockAuthRepository(this.preferences, {DateTime Function()? now})
    : _now = now ?? DateTime.now,
      _store = DemoStore(preferences);

  static const demoEmail = 'demo@example.test';
  static const demoPassword = 'EcoDemo123';
  static const sessionKey = 'ecocompost.demo.session';
  static const accountsKey = 'ecocompost.demo.accounts';
  static const _demo = UserProfile(
    id: 'demo',
    name: 'EcoCompost Demo',
    email: demoEmail,
  );
  final DemoPreferences preferences;
  final DemoStore _store;
  final DateTime Function() _now;
  final _random = Random.secure();
  final _kdf = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: 120000,
    bits: 256,
  );

  Future<Map<String, dynamic>> _accounts() async =>
      await _store.read(accountsKey, limit: 16000) ?? {};

  UserProfile? _profile(String email, Object? entry) {
    if (entry is! Map<String, dynamic>) return null;
    final id = entry['id'];
    final name = entry['name'];
    if (id is! String ||
        !RegExp(r'^[a-f0-9]{32}$').hasMatch(id) ||
        name is! String ||
        name.trim().isEmpty ||
        name.length > 80) {
      return null;
    }
    try {
      if (base64Decode(entry['salt'] as String).length != 16 ||
          base64Decode(entry['verifier'] as String).length != 32) {
        return null;
      }
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
    return UserProfile(id: id, name: name, email: email);
  }

  @override
  Future<AuthSession?> restore() async {
    final metadata = await _store.read(sessionKey, limit: 512);
    final id = metadata?['id'];
    final expiry = metadata?['expiresAt'];
    final expiresAt = expiry is String
        ? DateTime.tryParse(expiry)?.toUtc()
        : null;
    UserProfile? user;
    final now = _now();
    if (id is String &&
        expiresAt != null &&
        expiresAt.isAfter(now) &&
        !expiresAt.isAfter(now.add(const Duration(hours: 8)))) {
      if (id == _demo.id) {
        user = _demo;
      } else {
        final accounts = await _accounts();
        for (final entry in accounts.entries) {
          final profile = _profile(entry.key, entry.value);
          if (profile?.id == id) {
            user = profile;
            break;
          }
        }
      }
    }
    if (user == null || expiresAt == null) {
      await logout();
      return null;
    }
    return AuthSession(user: user, expiresAt: expiresAt);
  }

  Future<AuthSession> _session(UserProfile user) async {
    final expiresAt = _now().toUtc().add(const Duration(hours: 8));
    await _store.write(sessionKey, {
      'id': user.id,
      'expiresAt': expiresAt.toIso8601String(),
    }, limit: 512);
    return AuthSession(user: user, expiresAt: expiresAt);
  }

  List<int> _randomBytes(int count) =>
      List.generate(count, (_) => _random.nextInt(256));

  Future<List<int>> _derive(String password, List<int> salt) async {
    final key = await _kdf.deriveKey(
      secretKey: SecretKey(utf8.encode(password)),
      nonce: salt,
    );
    return key.extractBytes();
  }

  @override
  Future<AuthSession> login(String email, String password) async {
    final normalized = email.trim().toLowerCase();
    if (normalized == demoEmail && password == demoPassword) {
      return _session(_demo);
    }
    final entry = (await _accounts())[normalized];
    final user = _profile(normalized, entry);
    if (user == null) throw AuthFailure.invalidCredentials;
    final record = entry as Map<String, dynamic>;
    final expected = base64Decode(record['verifier'] as String);
    final actual = await _derive(
      password,
      base64Decode(record['salt'] as String),
    );
    var difference = 0;
    for (var i = 0; i < expected.length; i++) {
      difference |= expected[i] ^ actual[i];
    }
    if (difference != 0) throw AuthFailure.invalidCredentials;
    return _session(user);
  }

  @override
  Future<AuthSession> register(
    String name,
    String email,
    String password,
  ) async {
    final normalized = email.trim().toLowerCase();
    final accounts = await _accounts();
    if (normalized == demoEmail ||
        _profile(normalized, accounts[normalized]) != null) {
      throw AuthFailure.duplicateAccount;
    }
    if (accounts.length >= 8 && !accounts.containsKey(normalized)) {
      throw AuthFailure.accountLimit;
    }
    final displayName = name.trim();
    if (displayName.isEmpty ||
        displayName.length > 80 ||
        normalized.length > 254 ||
        password.length < 8 ||
        password.length > 256) {
      throw AuthFailure.invalidCredentials;
    }
    final id = _randomBytes(
      16,
    ).map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
    final salt = _randomBytes(16);
    final verifier = await _derive(password, salt);
    accounts[normalized] = {
      'id': id,
      'name': displayName,
      'salt': base64Encode(salt),
      'verifier': base64Encode(verifier),
    };
    await _store.write(accountsKey, accounts, limit: 16000);
    return _session(UserProfile(id: id, name: displayName, email: normalized));
  }

  @override
  Future<void> requestPasswordReset(String email) async {}

  @override
  Future<void> logout() => preferences.write(sessionKey, null);
}
