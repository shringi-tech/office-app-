import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/session/session_cubit.dart';
import '../../../data/repositories/repositories.dart';

enum LoginAction { none, password, google }

class LoginState extends Equatable {
  /// The action currently running, or [LoginAction.none].
  final LoginAction running;

  /// Last error message; [tick] changes each time a new one is set.
  final String? message;
  final int tick;

  const LoginState({this.running = LoginAction.none, this.message, this.tick = 0});

  bool get busy => running != LoginAction.none;

  @override
  List<Object?> get props => [running, message, tick];
}

/// Sign-in form submission (AU-06, AU-07). Routing after success is driven by
/// the session, not by this cubit.
class LoginCubit extends Cubit<LoginState> {
  final AuthRepository auth;
  LoginCubit(this.auth) : super(const LoginState());

  Future<void> signIn(String email, String password) async {
    if (state.busy) return;
    emit(LoginState(running: LoginAction.password, message: state.message, tick: state.tick));
    try {
      // Passwords are never trimmed (AU-06).
      await auth.signIn(email.trim(), password);
      _idle();
    } catch (e) {
      _fail(e);
    }
  }

  Future<void> signInWithGoogle() async {
    if (state.busy) return;
    emit(LoginState(running: LoginAction.google, message: state.message, tick: state.tick));
    try {
      await auth.signInWithGoogle();
      _idle();
    } on AppException catch (e) {
      // Cancelling the Google sheet is a normal outcome (AU-07).
      if (e.code == 'cancelled') return _idle();
      _fail(e);
    } catch (e) {
      _fail(e);
    }
  }

  void _idle() {
    if (!isClosed) emit(LoginState(message: state.message, tick: state.tick));
  }

  void _fail(Object e) {
    if (!isClosed) emit(LoginState(message: errorText(e), tick: state.tick + 1));
  }
}
