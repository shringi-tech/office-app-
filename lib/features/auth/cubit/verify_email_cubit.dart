import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/session/session_cubit.dart';
import '../../../core/l10n/l10n.dart';
import '../../../data/repositories/repositories.dart';

class VerifyEmailState extends Equatable {
  final bool verifying;
  final bool resending;

  /// Seconds until a new code may be requested.
  final int secondsLeft;

  /// Message for a snackbar; [tick] changes each time a new one is set.
  final String? message;
  final int tick;

  const VerifyEmailState({this.verifying = false, this.resending = false, this.secondsLeft = 0, this.message, this.tick = 0});

  bool get canResend => secondsLeft == 0 && !resending;

  VerifyEmailState copyWith({bool? verifying, bool? resending, int? secondsLeft, String? message, int? tick}) =>
      VerifyEmailState(
        verifying: verifying ?? this.verifying,
        resending: resending ?? this.resending,
        secondsLeft: secondsLeft ?? this.secondsLeft,
        message: message ?? this.message,
        tick: tick ?? this.tick,
      );

  @override
  List<Object?> get props => [verifying, resending, secondsLeft, message, tick];
}

/// Email code verification (AU-03, AU-05). The code is checked on the server;
/// on success the session moves to ready by itself.
class VerifyEmailCubit extends Cubit<VerifyEmailState> {
  static const int resendSeconds = 60;

  final AuthRepository auth;
  Timer? _timer;

  /// Registration already sends the first code, so the countdown starts now.
  VerifyEmailCubit(this.auth) : super(const VerifyEmailState(secondsLeft: resendSeconds)) {
    _startCountdown();
  }

  void _startCountdown() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (isClosed) {
        t.cancel();
        return;
      }
      final left = state.secondsLeft - 1;
      emit(state.copyWith(secondsLeft: left < 0 ? 0 : left));
      if (left <= 0) t.cancel();
    });
  }

  Future<void> verify(String code) async {
    if (state.verifying) return;
    emit(state.copyWith(verifying: true));
    try {
      await auth.verifyEmailCode(code);
      if (!isClosed) emit(state.copyWith(verifying: false));
    } catch (e) {
      if (!isClosed) emit(state.copyWith(verifying: false, message: errorText(e), tick: state.tick + 1));
    }
  }

  Future<void> resend() async {
    if (!state.canResend) return;
    emit(state.copyWith(resending: true));
    try {
      await auth.requestEmailVerification();
      if (isClosed) return;
      emit(state.copyWith(
          resending: false, secondsLeft: resendSeconds, message: tr('We have sent a new code.'), tick: state.tick + 1));
      _startCountdown();
    } catch (e) {
      if (!isClosed) emit(state.copyWith(resending: false, message: errorText(e), tick: state.tick + 1));
    }
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    return super.close();
  }
}
