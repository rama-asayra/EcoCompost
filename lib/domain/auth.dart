class UserProfile {
  const UserProfile({required this.id, this.name, this.email});
  final String id;
  final String? name;
  final String? email;
}

class AuthSession {
  const AuthSession({required this.user, required this.expiresAt});
  final UserProfile user;
  final DateTime expiresAt;
}

enum AuthFailure {
  invalidCredentials,
  duplicateAccount,
  storageUnavailable,
  accountLimit,
}

sealed class AuthState {
  const AuthState();
}

class RestoringSession extends AuthState {
  const RestoringSession();
}

class SignedOut extends AuthState {
  const SignedOut({this.expired = false});
  final bool expired;
}

class Authenticating extends AuthState {
  const Authenticating();
}

class SignedIn extends AuthState {
  const SignedIn(this.session);
  final AuthSession session;
}

class AuthenticationFailed extends AuthState {
  const AuthenticationFailed(this.reason);
  final AuthFailure reason;
}

abstract interface class AuthRepository {
  Future<AuthSession?> restore();
  Future<AuthSession> login(String email, String password);
  Future<AuthSession> register(String name, String email, String password);
  Future<void> requestPasswordReset(String email);
  Future<void> logout();
}

abstract interface class ManagedAuthRepository implements AuthRepository {
  Stream<AuthSession?> watchSession();
}
