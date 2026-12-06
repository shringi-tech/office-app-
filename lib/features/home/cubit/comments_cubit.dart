import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/models/models.dart';
import '../../../data/repositories/repositories.dart';

class CommentsState extends Equatable {
  final bool loading;
  final List<Comment> comments;
  final Object? error;
  final bool sending;
  final Set<String> deleting;

  const CommentsState({this.loading = true, this.comments = const [], this.error, this.sending = false, this.deleting = const {}});

  CommentsState copyWith({
    bool? loading,
    List<Comment>? comments,
    Object? error,
    bool clearError = false,
    bool? sending,
    Set<String>? deleting,
  }) => CommentsState(
    loading: loading ?? this.loading,
    comments: comments ?? this.comments,
    error: clearError ? null : (error ?? this.error),
    sending: sending ?? this.sending,
    deleting: deleting ?? this.deleting,
  );

  @override
  List<Object?> get props => [loading, comments, error, sending, deleting];
}

/// Live comments for one post (FD-05). The stream is opened once here.
class CommentsCubit extends Cubit<CommentsState> {
  final FeedRepository repo;
  final String postId;
  StreamSubscription<List<Comment>>? _sub;

  CommentsCubit(this.repo, this.postId) : super(const CommentsState()) {
    _listen();
  }

  void _listen() {
    _sub?.cancel();
    _sub = repo
        .watchComments(postId)
        .listen(
          (list) => emit(state.copyWith(loading: false, comments: List.unmodifiable(list), clearError: true)),
          onError: (Object e) => emit(state.copyWith(loading: false, error: e)),
        );
  }

  void retry() {
    emit(state.copyWith(loading: true, clearError: true));
    _listen();
  }

  /// Adds a comment. The list stays on screen while sending.
  Future<void> add(String text) async {
    final t = text.trim();
    if (t.isEmpty || state.sending) return;
    emit(state.copyWith(sending: true));
    try {
      await repo.addComment(postId, t);
    } finally {
      if (!isClosed) emit(state.copyWith(sending: false));
    }
  }

  Future<void> delete(String commentId) async {
    if (state.deleting.contains(commentId)) return;
    emit(state.copyWith(deleting: {...state.deleting, commentId}));
    try {
      await repo.deleteComment(postId, commentId);
    } finally {
      if (!isClosed) emit(state.copyWith(deleting: {...state.deleting}..remove(commentId)));
    }
  }

  @override
  Future<void> close() {
    _sub?.cancel();
    return super.close();
  }
}
