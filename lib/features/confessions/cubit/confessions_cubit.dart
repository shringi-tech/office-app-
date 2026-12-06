import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/session/session_cubit.dart';
import '../../../data/models/models.dart';
import '../../../data/repositories/repositories.dart';

enum ConfessionsStatus { loading, ready, error }

class ConfessionsState extends Equatable {
  final ConfessionsStatus status;
  final List<Confession> items;
  final Object? cursor;
  final bool hasMore;
  final bool loadingMore;
  final String? error;

  /// The caller's own poster key, cached once (CF-02, CF-06).
  final String? myPosterKey;

  /// Confessions this user reported in this session (report once).
  final Set<String> reported;

  const ConfessionsState({
    this.status = ConfessionsStatus.loading,
    this.items = const [],
    this.cursor,
    this.hasMore = false,
    this.loadingMore = false,
    this.error,
    this.myPosterKey,
    this.reported = const {},
  });

  bool isMine(Confession c) => myPosterKey != null && myPosterKey!.isNotEmpty && c.posterKey == myPosterKey;

  ConfessionsState copyWith({
    ConfessionsStatus? status,
    List<Confession>? items,
    Object? Function()? cursor,
    bool? hasMore,
    bool? loadingMore,
    String? Function()? error,
    String? myPosterKey,
    Set<String>? reported,
  }) =>
      ConfessionsState(
        status: status ?? this.status,
        items: items ?? this.items,
        cursor: cursor == null ? this.cursor : cursor(),
        hasMore: hasMore ?? this.hasMore,
        loadingMore: loadingMore ?? this.loadingMore,
        error: error == null ? this.error : error(),
        myPosterKey: myPosterKey ?? this.myPosterKey,
        reported: reported ?? this.reported,
      );

  @override
  List<Object?> get props => [status, items, cursor, hasMore, loadingMore, error, myPosterKey, reported];
}

/// Confession Zone feed (PRD 6.6).
class ConfessionsCubit extends Cubit<ConfessionsState> {
  final ConfessionRepository repo;
  ConfessionsCubit(this.repo) : super(const ConfessionsState()) {
    _loadPosterKey();
    refresh();
  }

  final Set<String> _reacting = {};

  Future<void> _loadPosterKey() async {
    try {
      final key = await repo.myPosterKey();
      if (!isClosed) emit(state.copyWith(myPosterKey: key));
    } catch (_) {
      // Without the key the Delete option is simply not offered.
    }
  }

  /// Loads the first page. Used for the first load, pull to refresh and retry.
  Future<void> refresh() async {
    if (state.items.isEmpty) emit(state.copyWith(status: ConfessionsStatus.loading, error: () => null));
    try {
      final page = await repo.fetch();
      if (isClosed) return;
      emit(state.copyWith(
        status: ConfessionsStatus.ready,
        items: List.unmodifiable(page.items),
        cursor: () => page.cursor,
        hasMore: page.hasMore,
        error: () => null,
      ));
    } catch (e) {
      if (isClosed) return;
      if (state.items.isEmpty) {
        emit(state.copyWith(status: ConfessionsStatus.error, error: () => errorText(e)));
      } else {
        rethrow;
      }
    }
  }

  Future<void> loadMore() async {
    if (!state.hasMore || state.loadingMore || state.status != ConfessionsStatus.ready) return;
    emit(state.copyWith(loadingMore: true));
    try {
      final page = await repo.fetch(cursor: state.cursor);
      if (isClosed) return;
      final seen = state.items.map((c) => c.id).toSet();
      emit(state.copyWith(
        loadingMore: false,
        items: List.unmodifiable([...state.items, ...page.items.where((c) => !seen.contains(c.id))]),
        cursor: () => page.cursor,
        hasMore: page.hasMore,
      ));
    } catch (_) {
      if (!isClosed) emit(state.copyWith(loadingMore: false));
      rethrow;
    }
  }

  void _replace(String id, Confession Function(Confession) f) {
    emit(state.copyWith(items: List.unmodifiable(state.items.map((c) => c.id == id ? f(c) : c))));
  }

  /// Optimistic reaction: tapping the held reaction removes it (CF-04).
  Future<void> react(String id, String type) async {
    if (_reacting.contains(id)) return;
    final before = state.items.where((c) => c.id == id).firstOrNull;
    if (before == null) return;
    final after = before.react(type);
    _reacting.add(id);
    _replace(id, (_) => after);
    try {
      await repo.react(id, after.myReaction);
    } catch (_) {
      if (!isClosed) _replace(id, (_) => before);
      rethrow;
    } finally {
      _reacting.remove(id);
    }
  }

  /// Keeps the visible reply count in step after an anonymous comment.
  void commentAdded(String id) {
    _replace(
      id,
      (c) => Confession(
        id: c.id,
        text: c.text,
        avatarSeed: c.avatarSeed,
        posterKey: c.posterKey,
        reactions: c.reactions,
        commentCount: c.commentCount + 1,
        createdAt: c.createdAt,
        myReaction: c.myReaction,
      ),
    );
  }

  Future<void> delete(String id) async {
    await repo.delete(id);
    if (isClosed) return;
    emit(state.copyWith(items: List.unmodifiable(state.items.where((c) => c.id != id))));
  }

  Future<void> report(String id, String reason) async {
    try {
      await repo.report(id, reason);
    } on AppException catch (e) {
      // Already reported: remember it so the option is not offered again.
      if (e.code == 'already-exists' && !isClosed) emit(state.copyWith(reported: {...state.reported, id}));
      rethrow;
    }
    if (!isClosed) emit(state.copyWith(reported: {...state.reported, id}));
  }

  /// Hides every loaded confession from the same poster (CF-08).
  Future<void> blockPoster(String id) async {
    final target = state.items.where((c) => c.id == id).firstOrNull;
    await repo.blockPoster(id);
    if (isClosed) return;
    final key = target?.posterKey ?? '';
    emit(state.copyWith(
      items: List.unmodifiable(state.items.where((c) => c.id != id && (key.isEmpty || c.posterKey != key))),
    ));
  }
}

// ---------------------------------------------------------------------------
// Anonymous replies
// ---------------------------------------------------------------------------

class ConfessionCommentsState extends Equatable {
  final bool loading;
  final List<Comment> comments;
  final String? error;
  final bool sending;
  const ConfessionCommentsState({this.loading = true, this.comments = const [], this.error, this.sending = false});

  ConfessionCommentsState copyWith({bool? loading, List<Comment>? comments, String? Function()? error, bool? sending}) =>
      ConfessionCommentsState(
        loading: loading ?? this.loading,
        comments: comments ?? this.comments,
        error: error == null ? this.error : error(),
        sending: sending ?? this.sending,
      );

  @override
  List<Object?> get props => [loading, comments, error, sending];
}

class ConfessionCommentsCubit extends Cubit<ConfessionCommentsState> {
  final ConfessionRepository repo;
  final String confessionId;
  StreamSubscription<List<Comment>>? _sub;

  ConfessionCommentsCubit(this.repo, this.confessionId) : super(const ConfessionCommentsState()) {
    _listen();
  }

  void _listen() {
    _sub?.cancel();
    _sub = repo.comments(confessionId).listen(
          (l) => emit(state.copyWith(loading: false, comments: List.unmodifiable(l), error: () => null)),
          onError: (Object e) => emit(state.copyWith(loading: false, error: () => errorText(e))),
        );
  }

  void retry() {
    emit(state.copyWith(loading: true, error: () => null));
    _listen();
  }

  Future<void> send(String text) async {
    if (state.sending) return;
    emit(state.copyWith(sending: true));
    try {
      await repo.addComment(confessionId, text);
    } finally {
      if (!isClosed) emit(state.copyWith(sending: false));
    }
  }

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}

// ---------------------------------------------------------------------------
// Create
// ---------------------------------------------------------------------------

class CreateConfessionState extends Equatable {
  final bool savedToActivity;
  final bool posting;

  /// Rejection message from the server, such as a moderation refusal.
  final String? error;
  const CreateConfessionState({this.savedToActivity = false, this.posting = false, this.error});

  CreateConfessionState copyWith({bool? savedToActivity, bool? posting, String? Function()? error}) => CreateConfessionState(
        savedToActivity: savedToActivity ?? this.savedToActivity,
        posting: posting ?? this.posting,
        error: error == null ? this.error : error(),
      );

  @override
  List<Object?> get props => [savedToActivity, posting, error];
}

class CreateConfessionCubit extends Cubit<CreateConfessionState> {
  final ConfessionRepository repo;
  CreateConfessionCubit(this.repo) : super(const CreateConfessionState());

  void setSaved(bool v) => emit(state.copyWith(savedToActivity: v));
  void clearError() {
    if (state.error != null) emit(state.copyWith(error: () => null));
  }

  /// Returns true when posted. On failure the message is kept in the state.
  Future<bool> post(String text) async {
    if (state.posting) return false;
    emit(state.copyWith(posting: true, error: () => null));
    try {
      await repo.create(text, savedToActivity: state.savedToActivity);
      if (!isClosed) emit(state.copyWith(posting: false));
      return true;
    } catch (e) {
      if (!isClosed) emit(state.copyWith(posting: false, error: () => errorText(e)));
      return false;
    }
  }
}
