import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/repos.dart';
import '../../../app/session/session_cubit.dart';
import '../../../data/models/models.dart';

enum ProfileLoad { loading, ready, missing, error }

class UserProfileState extends Equatable {
  final ProfileLoad status;
  final PublicProfile? profile;
  final Relation? relation;
  final bool postsLoading;
  final String? postsError;
  final List<Post> posts;
  final bool busy;
  final String? error;

  const UserProfileState({
    this.status = ProfileLoad.loading,
    this.profile,
    this.relation,
    this.postsLoading = false,
    this.postsError,
    this.posts = const [],
    this.busy = false,
    this.error,
  });

  bool get isSelf => relation == Relation.self;
  bool get isFriend => relation == Relation.friends;

  /// Private profiles show bio and posts only to friends (PF-05).
  bool get canSeeDetails => profile != null && (!profile!.privateProfile || isSelf || isFriend);

  UserProfileState copyWith({
    ProfileLoad? status,
    PublicProfile? profile,
    Relation? relation,
    bool? postsLoading,
    String? postsError,
    bool clearPostsError = false,
    List<Post>? posts,
    bool? busy,
    String? error,
  }) =>
      UserProfileState(
        status: status ?? this.status,
        profile: profile ?? this.profile,
        relation: relation ?? this.relation,
        postsLoading: postsLoading ?? this.postsLoading,
        postsError: clearPostsError ? null : (postsError ?? this.postsError),
        posts: posts ?? this.posts,
        busy: busy ?? this.busy,
        error: error ?? this.error,
      );

  @override
  List<Object?> get props => [status, profile, relation, postsLoading, postsError, posts, busy, error];
}

/// Another person's profile with presence, relationship actions and post
/// grid (PF-05, PF-07, PR-01, MS-10).
class UserProfileCubit extends Cubit<UserProfileState> {
  final Repos repos;
  final String me;
  final String uid;
  StreamSubscription<PublicProfile?>? _sub;
  bool _postsLoaded = false;

  UserProfileCubit(this.repos, this.me, this.uid) : super(const UserProfileState()) {
    _subscribe();
  }

  void _subscribe() {
    _sub?.cancel();
    _sub = repos.profiles.watchProfile(uid).listen(
      (p) {
        if (isClosed) return;
        if (p == null) {
          emit(state.copyWith(status: ProfileLoad.missing));
          return;
        }
        emit(state.copyWith(status: ProfileLoad.ready, profile: p));
        if (state.relation == null) {
          refreshRelation();
        } else {
          _maybeLoadPosts();
        }
      },
      onError: (Object e) {
        if (!isClosed) emit(state.copyWith(status: ProfileLoad.error, error: errorText(e)));
      },
    );
  }

  void retry() {
    emit(const UserProfileState());
    _postsLoaded = false;
    _subscribe();
  }

  Future<void> refreshRelation() async {
    try {
      final r = me == uid ? Relation.self : await repos.social.relationTo(me, uid);
      if (isClosed) return;
      emit(state.copyWith(relation: r));
      _maybeLoadPosts();
    } catch (e) {
      if (!isClosed) emit(state.copyWith(relation: Relation.none));
    }
  }

  void _maybeLoadPosts() {
    if (_postsLoaded || !state.canSeeDetails || state.relation == Relation.blocked) return;
    _postsLoaded = true;
    loadPosts();
  }

  Future<void> loadPosts() async {
    emit(state.copyWith(postsLoading: true, clearPostsError: true));
    try {
      final page = await repos.feed.fetchUserPosts(uid);
      if (!isClosed) emit(state.copyWith(postsLoading: false, posts: List.unmodifiable(page.items)));
    } catch (e) {
      if (!isClosed) emit(state.copyWith(postsLoading: false, postsError: errorText(e)));
    }
  }

  Future<void> refresh() async {
    _postsLoaded = false;
    await refreshRelation();
  }

  Future<String?> sendRequest() => _act(() => repos.social.sendRequest(uid));
  Future<String?> respond(String requestId, bool accept) => _act(() => repos.social.respond(requestId, accept));
  Future<String?> unfriend() => _act(() => repos.social.removeFriend(uid));
  Future<String?> block() => _act(() => repos.social.blockUser(uid));

  /// Runs a relationship action and refreshes the relation. Returns an error
  /// message, or null on success.
  Future<String?> _act(Future<void> Function() action) async {
    if (state.busy) return null;
    emit(state.copyWith(busy: true));
    try {
      await action();
      if (isClosed) return null;
      final r = await repos.social.relationTo(me, uid);
      if (!isClosed) emit(state.copyWith(busy: false, relation: r));
      _maybeLoadPosts();
      return null;
    } catch (e) {
      if (!isClosed) emit(state.copyWith(busy: false));
      return errorText(e);
    }
  }

  @override
  Future<void> close() {
    _sub?.cancel();
    return super.close();
  }
}
