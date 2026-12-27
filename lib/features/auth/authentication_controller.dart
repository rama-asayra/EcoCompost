import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/auth.dart';

class AuthenticationController extends ChangeNotifier {
  AuthenticationController(this.repository, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final AuthRepository repository;
  final DateTime Function() _now;
  AuthState _state = const RestoringSession();
  AuthState get state => _state;
  Timer? _expiration;
  StreamSubscription<AuthSession?>? _sessionSubscription;
  bool _disposed = false;
  bool _signingOut = false;

  void _set(AuthState next) {
    if (_disposed) return;
    _state = next;
    notifyListeners();
  }

  Future<void> restore() async {
    final source = repository;
    if (source is ManagedAuthRepository) {
      await _sessionSubscription?.cancel();
      if (_disposed) return;
      _sessionSubscription = source.watchSession().listen(
        (session) {
          if (_disposed || _signingOut || _state is Authenticating) return;
          if (session == null) {
            _set(const SignedOut());
          } else {
            _accept(session);
          }
        },
        onError: (Object error) {
          if (!_signingOut && _state is! Authenticating) {
            _set(const AuthenticationFailed(AuthFailure.storageUnavailable));
          }
        },
      );
    }
    try {
      final session = await repository.restore();
      if (session == null) {
        _set(const SignedOut());
      } else {
        _accept(session);
      }
    } catch (_) {
      _set(const AuthenticationFailed(AuthFailure.storageUnavailable));
    }
  }

  Future<void> login(String email, String password) =>
      _authenticate(() => repository.login(email, password));

  Future<void> register(String name, String email, String password) =>
      _authenticate(() => repository.register(name, email, password));

  Future<void> _authenticate(Future<AuthSession> Function() request) async {
    if (_state is Authenticating ||
        _state is SignedIn ||
        _state is RestoringSession) {
      return;
    }
    _set(const Authenticating());
    try {
      _accept(await request());
    } on AuthFailure catch (failure) {
      _set(AuthenticationFailed(failure));
    } catch (_) {
      _set(const AuthenticationFailed(AuthFailure.storageUnavailable));
    }
  }

  void _accept(AuthSession session) {
    if (_disposed) return;
    _expiration?.cancel();
    if (repository is ManagedAuthRepository) {
      _set(SignedIn(session));
      return;
    }
    final remaining = session.expiresAt.difference(_now());
    if (remaining <= Duration.zero) {
      _set(const SignedOut(expired: true));
      return;
    }
    _expiration = Timer(remaining, checkExpiration);
    _set(SignedIn(session));
  }

  void checkExpiration() {
    if (repository is ManagedAuthRepository) return;
    if (_state case SignedIn(
      :final session,
    ) when !session.expiresAt.isAfter(_now())) {
      _expiration?.cancel();
      _set(const SignedOut(expired: true));
    }
  }

  Future<void> requestPasswordReset(String email) =>
      repository.requestPasswordReset(email);

  Future<bool> logout() async {
    if (_signingOut || _state is! SignedIn) return false;
    _signingOut = true;
    try {
      await repository.logout();
      _expiration?.cancel();
      _set(const SignedOut());
      return true;
    } catch (_) {
      return false;
    } finally {
      _signingOut = false;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_sessionSubscription?.cancel());
    _expiration?.cancel();
    super.dispose();
  }
}
