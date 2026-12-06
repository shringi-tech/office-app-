import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '../../../app/repos.dart';
import '../../../app/session/session_cubit.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/models.dart';

class EditProfileState extends Equatable {
  /// Picked but not yet saved photo, with its bytes for the preview.
  final XFile? avatar;
  final Uint8List? avatarBytes;
  final bool saving;
  final double? progress;

  /// Address a confirmation link was last sent to (PF-03).
  final String? emailSentTo;

  const EditProfileState({this.avatar, this.avatarBytes, this.saving = false, this.progress, this.emailSentTo});

  EditProfileState copyWith({
    XFile? avatar,
    Uint8List? avatarBytes,
    bool clearAvatar = false,
    bool? saving,
    double? progress,
    bool clearProgress = false,
    String? emailSentTo,
  }) =>
      EditProfileState(
        avatar: clearAvatar ? null : (avatar ?? this.avatar),
        avatarBytes: clearAvatar ? null : (avatarBytes ?? this.avatarBytes),
        saving: saving ?? this.saving,
        progress: clearProgress ? null : (progress ?? this.progress),
        emailSentTo: emailSentTo ?? this.emailSentTo,
      );

  @override
  List<Object?> get props => [avatar?.path, avatarBytes?.length, saving, progress, emailSentTo];
}

/// Edit info tab of My profile (PF-01, PF-02, PF-03).
class EditProfileCubit extends Cubit<EditProfileState> {
  final Repos repos;
  EditProfileCubit(this.repos) : super(const EditProfileState());

  /// Opens the gallery. Returns an error message, or null.
  Future<String?> pickAvatar() async {
    try {
      final file = await repos.media.pickImage();
      if (file == null || isClosed) return null;
      final bytes = await file.readAsBytes();
      if (isClosed) return null;
      emit(state.copyWith(avatar: file, avatarBytes: bytes));
      return null;
    } catch (e) {
      return errorText(e);
    }
  }

  void clearAvatar() => emit(state.copyWith(clearAvatar: true));

  /// Saves the profile and returns the stored version. Throws on failure.
  Future<PublicProfile> save(
    PublicProfile base, {
    required String name,
    required String username,
    required String bio,
    required String organization,
  }) async {
    emit(state.copyWith(saving: true, clearProgress: true));
    try {
      final updated = base.copyWith(
        name: name.trim(),
        username: '@${canonicalUsername(username)}',
        bio: bio.trim(),
        organization: organization.trim(),
      );
      final result = await repos.profiles.updateProfile(
        updated,
        avatar: state.avatar,
        onProgress: (p) {
          if (!isClosed) emit(state.copyWith(progress: p));
        },
      );
      if (!isClosed) emit(state.copyWith(saving: false, clearProgress: true, clearAvatar: true));
      return result;
    } catch (_) {
      if (!isClosed) emit(state.copyWith(saving: false, clearProgress: true));
      rethrow;
    }
  }

  /// Sends a confirmation link to [email]. Throws on failure.
  Future<void> requestEmailChange(String email) async {
    await repos.profiles.requestEmailChange(email.trim());
    if (!isClosed) emit(state.copyWith(emailSentTo: email.trim()));
  }
}
