import 'package:bloc/bloc.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';

import '../../../../../core/error/failure.dart';
import '../../../domain/entities/auth_user.dart';
import '../../../domain/usecases/login.dart';

final class LoginSubmitted extends Equatable {
  const LoginSubmitted({required this.email, required this.password});

  final String email;
  final String password;

  @override
  List<Object?> get props => [email];
}

enum LoginStatus { initial, submitting, success, failure }

final class LoginState extends Equatable {
  const LoginState({this.status = LoginStatus.initial, this.user, this.failure});

  final LoginStatus status;
  final AuthUser? user;
  final Failure? failure;

  @override
  List<Object?> get props => [status, user, failure];
}

/// Login page state (FF-01). A second submit while one is running is ignored.
class LoginBloc extends Bloc<LoginSubmitted, LoginState> {
  LoginBloc(Login login) : super(const LoginState()) {
    on<LoginSubmitted>((event, emit) async {
      emit(const LoginState(status: LoginStatus.submitting));
      final result = await login(email: event.email, password: event.password);
      emit(result.fold(
        (failure) => LoginState(status: LoginStatus.failure, failure: failure),
        (user) => LoginState(status: LoginStatus.success, user: user),
      ));
    }, transformer: droppable());
  }
}
