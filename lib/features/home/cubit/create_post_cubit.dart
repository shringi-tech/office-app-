import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/config/app_config.dart';
import '../../../core/l10n/l10n.dart';
import '../../../data/models/models.dart';
import '../../../data/repositories/repositories.dart';

class CreatePostState extends Equatable {
  final String text;
  final XFile? media;
  final MediaType mediaType;
  final Uint8List? previewBytes;
  final bool picking;
  final bool publishing;
  final double progress;
  final Post? created;

  const CreatePostState({
    this.text = '',
    this.media,
    this.mediaType = MediaType.none,
    this.previewBytes,
    this.picking = false,
    this.publishing = false,
    this.progress = 0,
    this.created,
  });

  bool get canPost => !publishing && !picking && (text.trim().isNotEmpty || media != null);

  CreatePostState copyWith({String? text, bool? picking, bool? publishing, double? progress, Post? created}) => CreatePostState(
    text: text ?? this.text,
    media: media,
    mediaType: mediaType,
    previewBytes: previewBytes,
    picking: picking ?? this.picking,
    publishing: publishing ?? this.publishing,
    progress: progress ?? this.progress,
    created: created ?? this.created,
  );

  CreatePostState withMedia(XFile? file, MediaType type, Uint8List? bytes) => CreatePostState(
    text: text,
    media: file,
    mediaType: file == null ? MediaType.none : type,
    previewBytes: file == null ? null : bytes,
    picking: false,
    publishing: publishing,
    progress: progress,
    created: created,
  );

  @override
  List<Object?> get props => [text, media?.path, mediaType, previewBytes?.length, picking, publishing, progress, created];
}

/// New post with one photo or one video (FD-03, FD-04).
class CreatePostCubit extends Cubit<CreatePostState> {
  final FeedRepository feed;
  final MediaRepository media;
  CancelToken? _cancel;

  CreatePostCubit({required this.feed, required this.media}) : super(const CreatePostState());

  void setText(String v) => emit(state.copyWith(text: v));

  /// Opens the picker for a photo or a video. Throws [AppException] with a
  /// user-facing message when the file is too large or the picker fails.
  Future<void> pick(MediaType type) async {
    if (state.publishing || state.picking) return;
    emit(state.copyWith(picking: true));
    try {
      final file = type == MediaType.video ? await media.pickVideo() : await media.pickImage();
      if (isClosed) return;
      if (file == null) {
        emit(state.copyWith(picking: false));
        return;
      }
      final size = await file.length();
      final limit = type == MediaType.video ? AppConfig.maxVideoBytes : AppConfig.maxImageBytes;
      if (size > limit) {
        emit(state.copyWith(picking: false));
        throw AppException(
          type == MediaType.video
              ? tr('This video is larger than 100 MB. Choose a shorter video.')
              : tr('This photo is larger than 10 MB. Choose a smaller photo.'),
        );
      }
      final bytes = type == MediaType.image ? await file.readAsBytes() : null;
      if (isClosed) return;
      emit(state.withMedia(file, type, bytes));
    } catch (e) {
      if (!isClosed && state.picking) emit(state.copyWith(picking: false));
      rethrow;
    }
  }

  void removeMedia() {
    if (state.publishing) return;
    emit(state.withMedia(null, MediaType.none, null));
  }

  /// Publishes the post. Returns the created post, or throws.
  Future<Post> publish() async {
    final token = CancelToken();
    _cancel = token;
    emit(state.copyWith(publishing: true, progress: 0));
    try {
      final post = await feed.createPost(
        text: state.text.trim(),
        media: state.media,
        mediaType: state.media == null ? MediaType.none : state.mediaType,
        onProgress: (p) {
          if (!isClosed && !token.isCancelled) emit(state.copyWith(progress: p.clamp(0, 1).toDouble()));
        },
        cancel: token,
      );
      if (!isClosed) emit(state.copyWith(publishing: false, progress: 1, created: post));
      return post;
    } catch (_) {
      if (!isClosed) emit(state.copyWith(publishing: false, progress: 0));
      rethrow;
    } finally {
      _cancel = null;
    }
  }

  void cancelUpload() => _cancel?.cancel();

  @override
  Future<void> close() {
    _cancel?.cancel();
    return super.close();
  }
}
