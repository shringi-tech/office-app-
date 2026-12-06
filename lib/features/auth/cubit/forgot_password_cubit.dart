import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/session/session_cubit.dart';
import '../../../data/repositories/repositories.dart';

class ForgotPasswordState extends Equatable {
  final bool busy;

  /// True once a request has been accepted. The confirmation shown is the
  /// same whether or not an account exists (AU-09).
  final bool sent;
  final String? message;
  final int tick;

  const ForgotPasswordState({this.busy = false, this.sent = false, this.message, this.tick = 0});

  @override
  List<Object?> get props => [busy, sent, message, tick];
}

class ForgotPasswordCubit extends Cubit<ForgotPasswordState> {
  final AuthRepository auth;
  ForgotPasswordCubit(this.auth) : super(const ForgotPasswordState());

  Future<void> send(String email) async {
    if (state.busy) return;
    emit(ForgotPasswordState(busy: true, sent: state.sent, message: state.message, tick: state.tick));
    try {
      await auth.sendPasswordReset(email.trim());
      _sent();
    } on AppException catch (e) {
      // Never reveal whether an account exists for the address.
      if (e.code == 'user-not-found') return _sent();
      _fail(e);
    } catch (e) {
      _fail(e);
    }
  }

  void _sent() {
    if (!isClosed) emit(ForgotPasswordState(sent: true, message: state.message, tick: state.tick));
  }

  void _fail(Object e) {
    if (!isClosed) emit(ForgotPasswordState(sent: state.sent, message: errorText(e), tick: state.tick + 1));
  }
}
