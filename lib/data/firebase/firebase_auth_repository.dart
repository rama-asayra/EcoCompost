import 'package:firebase_auth/firebase_auth.dart' as fb;

import '../../domain/auth.dart';

class FirebaseAuthRepository implements ManagedAuthRepository {
  FirebaseAuthRepository({fb.FirebaseAuth? auth})
    : _auth = auth ?? fb.FirebaseAuth.instance;

  final fb.FirebaseAuth _auth;

  @override
  Stream<AuthSession?> watchSession() =>
      _auth.userChanges().map((user) => user == null ? null : _session(user));

  AuthSession _session(fb.User user) {
    return AuthSession(
      user: UserProfile(
        id: user.uid,
        name: user.displayName,
        email: user.email,
      ),
      expiresAt: DateTime.utc(9999),
    );
  }

  AuthFailure _failure(fb.FirebaseAuthException error) {
    return switch (error.code) {
      'email-already-in-use' => AuthFailure.duplicateAccount,
      'invalid-email' ||
      'invalid-credential' ||
      'wrong-password' ||
      'user-not-found' ||
      'user-disabled' ||
      'weak-password' => AuthFailure.invalidCredentials,
      _ => AuthFailure.storageUnavailable,
    };
  }

  @override
  Future<AuthSession?> restore() async {
    final user = await _auth.authStateChanges().first;
    return user == null ? null : _session(user);
  }

  @override
  Future<AuthSession> login(String email, String password) async {
    try {
      final result = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      return _session(result.user!);
    } on fb.FirebaseAuthException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<AuthSession> register(
    String name,
    String email,
    String password,
  ) async {
    try {
      final result = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      final user = result.user!;
      await user.updateDisplayName(name.trim());
      await user.reload();

      return _session(_auth.currentUser!);
    } on fb.FirebaseAuthException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<void> requestPasswordReset(String email) async {
    await _auth.sendPasswordResetEmail(email: email.trim());
  }

  @override
  Future<void> logout() => _auth.signOut();
}
