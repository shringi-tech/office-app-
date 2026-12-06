import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/models/models.dart';
import '../../../data/repositories/repositories.dart';

enum PostDetailStatus { loading, ready, notFound, deleted, error }

class PostDetailState extends Equatable {
  final PostDetailStatus status;
  final Post? post;
  final Object? error;
  const PostDetailState({this.status = PostDetailStatus.loading, this.post, this.error});

  @override
  List<Object?> get props => [status, post, error];
}

/// Loads one post for the detail screen. Hidden or removed posts come back
/// as null from the repository and show as not found.
class PostDetailCubit extends Cubit<PostDetailState> {
  final FeedRepository repo;
  final String postId;
  PostDetailCubit(this.repo, this.postId) : super(const PostDetailState()) {
    load();
  }

  Future<void> load() async {
    emit(const PostDetailState());
    try {
      final p = await repo.getPost(postId);
      if (isClosed) return;
      emit(p == null ? const PostDetailState(status: PostDetailStatus.notFound) : PostDetailState(status: PostDetailStatus.ready, post: p));
    } catch (e) {
      if (isClosed) return;
      emit(PostDetailState(status: PostDetailStatus.error, error: e));
    }
  }

  void update(Post p) => emit(PostDetailState(status: PostDetailStatus.ready, post: p));

  void syncCommentCount(int count) {
    final p = state.post;
    if (p == null || p.commentCount == count) return;
    emit(
      PostDetailState(
        status: PostDetailStatus.ready,
        post: p.copyWith(commentCount: count),
      ),
    );
  }

  void markDeleted() => emit(const PostDetailState(status: PostDetailStatus.deleted));
}
