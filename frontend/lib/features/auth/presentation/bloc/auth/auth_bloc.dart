import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../../../core/session/session_expiry_notifier.dart';
import '../../../domain/entities/auth_user.dart';
import '../../../domain/repositories/auth_repository.dart';
import '../../../domain/usecases/logout.dart';
import '../../../domain/usecases/restore_session.dart';

sealed class AuthEvent extends Equatable {
  const AuthEvent();

  @override
  List<Object?> get props => [];
}

/// App start: restore the session (FF-02).
final class AuthStarted extends AuthEvent {
  const AuthStarted();
}

final class AuthLoggedIn extends AuthEvent {
  const AuthLoggedIn(this.user);

  final AuthUser user;

  @override
  List<Object?> get props => [user];
}

final class AuthLogoutRequested extends AuthEvent {
  const AuthLogoutRequested();
}

/// A protected call returned 401 (FF-14).
final class AuthSessionExpired extends AuthEvent {
  const AuthSessionExpired();
}

sealed class AuthState extends Equatable {
  const AuthState();

  @override
  List<Object?> get props => [];
}

final class AuthUnknown extends AuthState {
  const AuthUnknown();
}

final class Authenticated extends AuthState {
  const Authenticated(this.user);

  final AuthUser user;

  @override
  List<Object?> get props => [user];
}

final class Unauthenticated extends AuthState {
  const Unauthenticated({this.message});

  /// Why the user was signed out, e.g. "Your session has expired".
  final String? message;

  @override
  List<Object?> get props => [message];
}

/// App-scoped authentication state; the router redirects from it.
class AuthBloc extends Bloc<AuthEvent, AuthState> {
  AuthBloc(this._restoreSession, this._logout, this._repository, SessionExpiryNotifier sessionExpiryNotifier)
      : super(const AuthUnknown()) {
    on<AuthStarted>(_onStarted);
    on<AuthLoggedIn>((event, emit) => emit(Authenticated(event.user)));
    on<AuthLogoutRequested>(_onLogout);
    on<AuthSessionExpired>(_onExpired);
    _expirySubscription = sessionExpiryNotifier.expirations.listen((_) => add(const AuthSessionExpired()));
  }

  final RestoreSession _restoreSession;
  final Logout _logout;
  final AuthRepository _repository;
  late final StreamSubscription<void> _expirySubscription;

  Future<void> _onStarted(AuthStarted event, Emitter<AuthState> emit) async {
    final result = await _restoreSession();
    emit(result.fold(
      (failure) => Unauthenticated(message: failure.message),
      (user) => user == null ? const Unauthenticated() : Authenticated(user),
    ));
  }

  Future<void> _onLogout(AuthLogoutRequested event, Emitter<AuthState> emit) async {
    await _logout();
    emit(const Unauthenticated());
  }

  Future<void> _onExpired(AuthSessionExpired event, Emitter<AuthState> emit) async {
    if (state is! Authenticated) return;
    await _repository.clearLocalSession();
    emit(const Unauthenticated(message: 'Your session has expired. Please sign in again.'));
  }

  @override
  Future<void> close() async {
    await _expirySubscription.cancel();
    return super.close();
  }
}
