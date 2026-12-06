import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '../../../app/session/session_cubit.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/models.dart';
import '../../../data/repositories/repositories.dart';

enum UsernameCheck { idle, checking, available, taken }

class RegisterState extends Equatable {
  final UserRole role;

  /// Index into the preset avatar list (0 is initials). Ignored when
  /// [avatarFile] is set.
  final int avatarIndex;
  final XFile? avatarFile;
  final bool acceptedTerms;
  final UsernameCheck usernameCheck;
  final bool submitting;
  final bool done;
  final String? message;
  final int tick;

  const RegisterState({
    this.role = UserRole.employee,
    this.avatarIndex = 0,
    this.avatarFile,
    this.acceptedTerms = false,
    this.usernameCheck = UsernameCheck.idle,
    this.submitting = false,
    this.done = false,
    this.message,
    this.tick = 0,
  });

  RegisterState copyWith({
    UserRole? role,
    int? avatarIndex,
    XFile? avatarFile,
    bool clearAvatarFile = false,
    bool? acceptedTerms,
    UsernameCheck? usernameCheck,
    bool? submitting,
    bool? done,
    String? message,
    int? tick,
  }) =>
      RegisterState(
        role: role ?? this.role,
        avatarIndex: avatarIndex ?? this.avatarIndex,
        avatarFile: clearAvatarFile ? null : (avatarFile ?? this.avatarFile),
        acceptedTerms: acceptedTerms ?? this.acceptedTerms,
        usernameCheck: usernameCheck ?? this.usernameCheck,
        submitting: submitting ?? this.submitting,
        done: done ?? this.done,
        message: message ?? this.message,
        tick: tick ?? this.tick,
      );

  @override
  List<Object?> get props => [role, avatarIndex, avatarFile, acceptedTerms, usernameCheck, submitting, done, message, tick];
}

/// Registration form state (AU-01, AU-02, NF-04).
class RegisterCubit extends Cubit<RegisterState> {
  static const Duration usernameDebounce = Duration(milliseconds: 400);

  final AuthRepository auth;
  final MediaRepository media;
  Timer? _debounce;
  String _pendingUsername = '';

  RegisterCubit(this.auth, this.media) : super(const RegisterState());

  void setRole(UserRole r) => emit(state.copyWith(role: r));
  void setAcceptedTerms(bool v) => emit(state.copyWith(acceptedTerms: v));
  void choosePreset(int i) => emit(state.copyWith(avatarIndex: i, clearAvatarFile: true));

  Future<void> pickFromGallery() async {
    try {
      final file = await media.pickImage();
      if (file != null && !isClosed) emit(state.copyWith(avatarFile: file));
    } catch (e) {
      if (!isClosed) emit(state.copyWith(message: errorText(e), tick: state.tick + 1));
    }
  }

  /// Live username availability, debounced by 400 ms (PF-02).
  void usernameChanged(String raw) {
    _debounce?.cancel();
    final name = canonicalUsername(raw);
    _pendingUsername = name;
    if (validateUsername(raw) != null) {
      emit(state.copyWith(usernameCheck: UsernameCheck.idle));
      return;
    }
    emit(state.copyWith(usernameCheck: UsernameCheck.checking));
    _debounce = Timer(usernameDebounce, () async {
      try {
        final ok = await auth.isUsernameAvailable(name);
        if (isClosed || name != _pendingUsername) return;
        emit(state.copyWith(usernameCheck: ok ? UsernameCheck.available : UsernameCheck.taken));
      } catch (_) {
        if (isClosed || name != _pendingUsername) return;
        emit(state.copyWith(usernameCheck: UsernameCheck.idle));
      }
    });
  }

  Future<void> submit(RegistrationData data) async {
    if (state.submitting) return;
    emit(state.copyWith(submitting: true));
    try {
      await auth.register(data);
      if (!isClosed) emit(state.copyWith(submitting: false, done: true));
    } on AppException catch (e) {
      if (isClosed) return;
      emit(state.copyWith(
        submitting: false,
        usernameCheck: e.code == 'username-taken' ? UsernameCheck.taken : null,
        message: errorText(e),
        tick: state.tick + 1,
      ));
    } catch (e) {
      if (!isClosed) emit(state.copyWith(submitting: false, message: errorText(e), tick: state.tick + 1));
    }
  }

  @override
  Future<void> close() {
    _debounce?.cancel();
    return super.close();
  }
}
