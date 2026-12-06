import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/models/models.dart';
import '../../../data/repositories/repositories.dart';

enum FeedStatus { loading, ready, error }

class FeedState extends Equatable {
  final FeedStatus status;
  final List<Post> posts;
  final Object? cursor;
  final bool hasMore;
  final bool loadingMore;
  final Object? error;

  const FeedState({
    this.status = FeedStatus.loading,
    this.posts = const [],
    this.cursor,
    this.hasMore = false,
    this.loadingMore = false,
    this.error,
  });

  FeedState copyWith({
    FeedStatus? status,
    List<Post>? posts,
    Object? cursor,
    bool clearCursor = false,
    bool? hasMore,
    bool? loadingMore,
    Object? error,
    bool clearError = false,
  }) => FeedState(
    status: status ?? this.status,
    posts: posts ?? this.posts,
    cursor: clearCursor ? null : (cursor ?? this.cursor),
    hasMore: hasMore ?? this.hasMore,
    loadingMore: loadingMore ?? this.loadingMore,
    error: clearError ? null : (error ?? this.error),
  );

  @override
  List<Object?> get props => [status, posts, cursor, hasMore, loadingMore, error];
}

/// Paginated home feed (FD-01, FD-02). Ten posts per page, newest first.
class FeedCubit extends Cubit<FeedState> {
  final FeedRepository repo;
  FeedCubit(this.repo) : super(const FeedState()) {
    load();
  }

  int _generation = 0;

  /// First page. Shows the loading state only when nothing is on screen.
  Future<void> load() async {
    final gen = ++_generation;
    if (state.posts.isEmpty) emit(state.copyWith(status: FeedStatus.loading, clearError: true));
    try {
      final page = await repo.fetchFeed();
      if (isClosed || gen != _generation) return;
      emit(FeedState(status: FeedStatus.ready, posts: List.unmodifiable(page.items), cursor: page.cursor, hasMore: page.hasMore));
    } catch (e) {
      if (isClosed || gen != _generation) return;
      if (state.posts.isEmpty) {
        emit(state.copyWith(status: FeedStatus.error, error: e));
      } else {
        rethrow;
      }
    }
  }

  /// Pull to refresh. Throws on failure when posts are already shown so the
  /// screen can report it without replacing the list.
  Future<void> refresh() => load();

  Future<void> loadMore() async {
    if (!state.hasMore || state.loadingMore || state.status != FeedStatus.ready) return;
    final gen = _generation;
    emit(state.copyWith(loadingMore: true));
    try {
      final page = await repo.fetchFeed(cursor: state.cursor);
      if (isClosed || gen != _generation) return;
      final seen = state.posts.map((p) => p.id).toSet();
      emit(
        state.copyWith(
          posts: List.unmodifiable([...state.posts, ...page.items.where((p) => !seen.contains(p.id))]),
          cursor: page.cursor,
          hasMore: page.hasMore,
          loadingMore: false,
        ),
      );
    } catch (e) {
      if (isClosed) return;
      emit(state.copyWith(loadingMore: false));
      rethrow;
    }
  }

  void replace(Post post) {
    emit(state.copyWith(posts: List.unmodifiable(state.posts.map((p) => p.id == post.id ? post : p))));
  }

  void remove(String postId) {
    emit(state.copyWith(posts: List.unmodifiable(state.posts.where((p) => p.id != postId))));
  }

  void insertTop(Post post) {
    emit(state.copyWith(status: FeedStatus.ready, posts: List.unmodifiable([post, ...state.posts.where((p) => p.id != post.id)])));
  }
}
