import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '../../../data/models/models.dart';
import '../../../data/repositories/repositories.dart';

class CreateAnnouncementState extends Equatable {
  final XFile? media;
  final MediaType mediaType;

  /// Preview bytes for an attached photo.
  final Uint8List? imageBytes;
  final bool picking;
  final bool submitting;

  /// Upload progress from 0 to 1 while publishing with media, otherwise null.
  final double? progress;

  const CreateAnnouncementState({
    this.media,
    this.mediaType = MediaType.none,
    this.imageBytes,
    this.picking = false,
    this.submitting = false,
    this.progress,
  });

  CreateAnnouncementState copyWith({bool? picking, bool? submitting, double? progress, bool clearProgress = false}) =>
      CreateAnnouncementState(
        media: media,
        mediaType: mediaType,
        imageBytes: imageBytes,
        picking: picking ?? this.picking,
        submitting: submitting ?? this.submitting,
        progress: clearProgress ? null : (progress ?? this.progress),
      );

  CreateAnnouncementState withMedia(XFile? file, MediaType type, Uint8List? bytes) => CreateAnnouncementState(
        media: file,
        mediaType: file == null ? MediaType.none : type,
        imageBytes: bytes,
        submitting: submitting,
      );

  @override
  List<Object?> get props => [media?.path, mediaType, imageBytes?.length, picking, submitting, progress];
}

/// Attachment, upload progress and publishing for an announcement (GR-05).
class CreateAnnouncementCubit extends Cubit<CreateAnnouncementState> {
  final GroupRepository groups;
  final MediaRepository mediaRepo;
  final String groupId;

  CreateAnnouncementCubit({required this.groups, required this.mediaRepo, required this.groupId})
      : super(const CreateAnnouncementState());

  Future<void> pick(MediaType type) async {
    if (state.picking || state.submitting) return;
    emit(state.copyWith(picking: true));
    try {
      final file = type == MediaType.video ? await mediaRepo.pickVideo() : await mediaRepo.pickImage();
      if (isClosed) return;
      if (file == null) {
        emit(state.copyWith(picking: false));
        return;
      }
      final bytes = type == MediaType.image ? await file.readAsBytes() : null;
      if (!isClosed) emit(state.withMedia(file, type, bytes));
    } catch (_) {
      if (!isClosed) emit(state.copyWith(picking: false));
      rethrow;
    }
  }

  void removeMedia() => emit(state.withMedia(null, MediaType.none, null));

  Future<void> submit({required String title, required String content}) async {
    if (state.submitting) return;
    final hasMedia = state.media != null;
    emit(state.copyWith(submitting: true, progress: hasMedia ? 0 : null, clearProgress: !hasMedia));
    try {
      await groups.addAnnouncement(
        groupId,
        title: title.trim(),
        content: content.trim(),
        media: state.media,
        mediaType: state.mediaType,
        onProgress: (p) {
          if (!isClosed) emit(state.copyWith(progress: p.clamp(0, 1).toDouble()));
        },
      );
    } finally {
      if (!isClosed) emit(state.copyWith(submitting: false, clearProgress: true));
    }
  }
}
