import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/repos.dart';
import '../../../app/session/session_cubit.dart';
import '../../../data/models/models.dart';

enum ActivityFilter { posts, confessions, liked, comments }

class ActivityState extends Equatable {
  final ActivityFilter filter;
  final bool loading;
  final String? error;
  final List<Post> posts;
  final bool hasMore;
  final bool loadingMore;
  final List<SavedConfession> saved;
  final Set<String> deleting;

  const ActivityState({
    this.filter = ActivityFilter.posts,
    this.loading = true,
    this.error,
    this.posts = const [],
    this.hasMore = false,
    this.loadingMore = false,
    this.saved = const [],
    this.deleting = const {},
  });

  ActivityState copyWith({
    ActivityFilter? filter,
    bool? loading,
    String? error,
    bool clearError = false,
    List<Post>? posts,
    bool? hasMore,
    bool? loadingMore,
    List<SavedConfession>? saved,
    Set<String>? deleting,
  }) =>
      ActivityState(
        filter: filter ?? this.filter,
        loading: loading ?? this.loading,
        error: clearError ? null : (error ?? this.error),
        posts: posts ?? this.posts,
        hasMore: hasMore ?? this.hasMore,
        loadingMore: loadingMore ?? this.loadingMore,
        saved: saved ?? this.saved,
        deleting: deleting ?? this.deleting,
      );

  @override
  List<Object?> get props => [filter, loading, error, posts, hasMore, loadingMore, saved, deleting];
}

/// My activity tab: own posts, private saved confessions, liked and
/// commented posts (PF-04).
class ActivityCubit extends Cubit<ActivityState> {
  final Repos repos;
  final String uid;
  StreamSubscription<List<SavedConfession>>? _savedSub;
  Object? _cursor;
  int _req = 0;

  ActivityCubit(this.repos, this.uid) : super(const ActivityState()) {
    load();
  }

  void select(ActivityFilter f) {
    if (f == state.filter) return;
    emit(ActivityState(filter: f, saved: state.saved));
    load();
  }

  Future<void> load() async {
    final f = state.filter;
    final id = ++_req;
    if (f == ActivityFilter.confessions) {
      _watchSaved();
      return;
    }
    emit(state.copyWith(loading: true, clearError: true, posts: const [], hasMore: false));
    try {
      List<Post> items;
      var more = false;
      switch (f) {
        case ActivityFilter.posts:
          final page = await repos.feed.fetchUserPosts(uid);
          _cursor = page.cursor;
          items = page.items;
          more = page.hasMore;
        case ActivityFilter.liked:
          items = await repos.feed.likedPosts(uid);
        case ActivityFilter.comments:
          items = await repos.feed.commentedPosts(uid);
        case ActivityFilter.confessions:
          items = const [];
      }
      if (isClosed || id != _req) return;
      emit(state.copyWith(loading: false, posts: List.unmodifiable(items), hasMore: more));
    } catch (e) {
      if (isClosed || id != _req) return;
      emit(state.copyWith(loading: false, error: errorText(e)));
    }
  }

  Future<void> loadMore() async {
    if (state.filter != ActivityFilter.posts || !state.hasMore || state.loadingMore) return;
    final id = _req;
    emit(state.copyWith(loadingMore: true));
    try {
      final page = await repos.feed.fetchUserPosts(uid, cursor: _cursor);
      if (isClosed || id != _req) return;
      _cursor = page.cursor;
      emit(state.copyWith(
        loadingMore: false,
        posts: List.unmodifiable([...state.posts, ...page.items]),
        hasMore: page.hasMore,
      ));
    } catch (e) {
      if (isClosed || id != _req) return;
      emit(state.copyWith(loadingMore: false));
      rethrow;
    }
  }

  void _watchSaved() {
    if (_savedSub != null) {
      emit(state.copyWith(loading: false, clearError: true));
      return;
    }
    emit(state.copyWith(loading: true, clearError: true));
    _savedSub = repos.confessions.saved(uid).listen(
      (list) {
        if (!isClosed) emit(state.copyWith(saved: List.unmodifiable(list), loading: false, clearError: true));
      },
      onError: (Object e) {
        _savedSub?.cancel();
        _savedSub = null;
        if (!isClosed) emit(state.copyWith(loading: false, error: errorText(e)));
      },
    );
  }

  /// Deletes a private saved confession. Returns an error message, or null.
  Future<String?> deleteSaved(String id) async {
    emit(state.copyWith(deleting: {...state.deleting, id}));
    try {
      await repos.confessions.deleteSaved(uid, id);
      if (!isClosed) {
        emit(state.copyWith(
          saved: List.unmodifiable(state.saved.where((s) => s.id != id)),
          deleting: {...state.deleting}..remove(id),
        ));
      }
      return null;
    } catch (e) {
      if (!isClosed) emit(state.copyWith(deleting: {...state.deleting}..remove(id)));
      return errorText(e);
    }
  }

  @override
  Future<void> close() {
    _savedSub?.cancel();
    return super.close();
  }
}
