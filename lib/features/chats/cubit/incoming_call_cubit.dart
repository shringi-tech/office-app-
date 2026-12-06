import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/models/models.dart';
import '../../../data/repositories/repositories.dart';

enum IncomingAction { none, accepting, declining }

class IncomingCallState extends Equatable {
  final bool loading;
  final CallSession? call;

  /// True once the call is gone or no longer ringing, so the screen closes.
  final bool closed;
  final IncomingAction action;

  const IncomingCallState({this.loading = true, this.call, this.closed = false, this.action = IncomingAction.none});

  IncomingCallState copyWith({bool? loading, CallSession? call, bool? closed, IncomingAction? action}) => IncomingCallState(
        loading: loading ?? this.loading,
        call: call ?? this.call,
        closed: closed ?? this.closed,
        action: action ?? this.action,
      );

  @override
  List<Object?> get props => [loading, call, call?.status, closed, action];
}

/// The ringing screen for a call to the signed-in user (CL-02).
class IncomingCallCubit extends Cubit<IncomingCallState> {
  final CallRepository calls;
  final String callId;
  StreamSubscription<CallSession?>? _sub;

  IncomingCallCubit({required this.calls, required this.callId}) : super(const IncomingCallState()) {
    _sub = calls.watchCall(callId).listen((call) {
      if (state.action != IncomingAction.none) {
        if (call != null) emit(state.copyWith(call: call));
        return;
      }
      if (call == null || call.status != CallStatus.ringing) {
        emit(state.copyWith(loading: false, closed: true));
      } else {
        emit(state.copyWith(loading: false, call: call));
      }
    }, onError: (_) {
      emit(state.copyWith(loading: false, closed: true));
    });
  }

  /// Accepts the call. Throws on failure.
  Future<void> accept() => _respond(CallStatus.accepted, IncomingAction.accepting);

  /// Declines the call. Throws on failure.
  Future<void> decline() => _respond(CallStatus.declined, IncomingAction.declining);

  Future<void> _respond(CallStatus status, IncomingAction action) async {
    if (state.action != IncomingAction.none) return;
    emit(state.copyWith(action: action));
    try {
      await calls.setStatus(callId, status);
    } catch (_) {
      if (!isClosed) emit(state.copyWith(action: IncomingAction.none));
      rethrow;
    }
  }

  @override
  Future<void> close() {
    _sub?.cancel();
    return super.close();
  }
}
