import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/session/session_cubit.dart';
import '../../../core/config/app_config.dart';
import '../../../data/models/models.dart';
import '../../../data/repositories/repositories.dart';

const _keep = Object();

/// State for the Groups tab: My groups (memberships and invitations) and
/// Explore (search and type filter). All collections are unmodifiable (GR-08).
class GroupsState extends Equatable {
  final List<Membership>? memberships;
  final String? membershipsError;
  final List<GroupInvite> invites;

  final String query;

  /// Selected group type, or null for All.
  final String? type;
  final List<Group>? results;
  final bool exploreLoading;
  final String? exploreError;

  /// Groups the user has asked to join and that are awaiting approval.
  final Set<String> pending;

  /// Keys of actions in progress, such as `join:<id>` or `invite:<id>`.
  final Set<String> busy;

  const GroupsState({
    this.memberships,
    this.membershipsError,
    this.invites = const [],
    this.query = '',
    this.type,
    this.results,
    this.exploreLoading = false,
    this.exploreError,
    this.pending = const {},
    this.busy = const {},
  });

  Set<String> get memberIds => {for (final m in memberships ?? const <Membership>[]) m.groupId};

  GroupsState copyWith({
    Object? memberships = _keep,
    Object? membershipsError = _keep,
    List<GroupInvite>? invites,
    String? query,
    Object? type = _keep,
    Object? results = _keep,
    bool? exploreLoading,
    Object? exploreError = _keep,
    Set<String>? pending,
    Set<String>? busy,
  }) =>
      GroupsState(
        memberships: identical(memberships, _keep) ? this.memberships : memberships as List<Membership>?,
        membershipsError: identical(membershipsError, _keep) ? this.membershipsError : membershipsError as String?,
        invites: invites ?? this.invites,
        query: query ?? this.query,
        type: identical(type, _keep) ? this.type : type as String?,
        results: identical(results, _keep) ? this.results : results as List<Group>?,
        exploreLoading: exploreLoading ?? this.exploreLoading,
        exploreError: identical(exploreError, _keep) ? this.exploreError : exploreError as String?,
        pending: pending ?? this.pending,
        busy: busy ?? this.busy,
      );

  @override
  List<Object?> get props =>
      [memberships, membershipsError, invites, query, type, results, exploreLoading, exploreError, pending, busy];
}

class GroupsCubit extends Cubit<GroupsState> {
  final GroupRepository repo;
  final String uid;
  StreamSubscription<List<Membership>>? _memberSub;
  StreamSubscription<List<GroupInvite>>? _inviteSub;
  Timer? _debounce;
  int _searchId = 0;

  GroupsCubit(this.repo, this.uid) : super(const GroupsState()) {
    _listenMemberships();
    _listenInvites();
    loadExplore();
  }

  void _listenMemberships() {
    _memberSub?.cancel();
    _memberSub = repo.myMemberships(uid).listen(
          (l) => emit(state.copyWith(memberships: List<Membership>.unmodifiable(l), membershipsError: null)),
          onError: (Object e) => emit(state.copyWith(membershipsError: errorText(e))),
        );
  }

  void _listenInvites() {
    _inviteSub?.cancel();
    _inviteSub = repo.myInvites(uid).listen(
          (l) => emit(state.copyWith(invites: List<GroupInvite>.unmodifiable(l))),
          onError: (Object _) {},
        );
  }

  void retryMemberships() {
    emit(state.copyWith(memberships: null, membershipsError: null));
    _listenMemberships();
    _listenInvites();
  }

  void setQuery(String q) {
    if (q == state.query) return;
    emit(state.copyWith(query: q));
    _debounce?.cancel();
    _debounce = Timer(AppConfig.searchDebounce, loadExplore);
  }

  void setType(String? type) {
    if (type == state.type) return;
    emit(state.copyWith(type: type));
    loadExplore();
  }

  Future<void> loadExplore() async {
    _debounce?.cancel();
    final id = ++_searchId;
    emit(state.copyWith(exploreLoading: true, exploreError: null));
    try {
      final groups = await repo.discover(query: state.query.trim(), type: state.type);
      final members = state.memberIds;
      final checks = await Future.wait(groups.map((g) async {
        if (members.contains(g.id)) return null;
        try {
          return await repo.hasPendingRequest(g.id, uid) ? g.id : null;
        } catch (_) {
          return null;
        }
      }));
      if (isClosed || id != _searchId) return;
      emit(state.copyWith(
        results: List<Group>.unmodifiable(groups),
        exploreLoading: false,
        pending: Set<String>.unmodifiable({...state.pending, ...checks.whereType<String>()}),
      ));
    } catch (e) {
      if (isClosed || id != _searchId) return;
      emit(state.copyWith(exploreLoading: false, exploreError: errorText(e)));
    }
  }

  void _setBusy(String key, bool on) {
    final next = {...state.busy};
    on ? next.add(key) : next.remove(key);
    emit(state.copyWith(busy: Set<String>.unmodifiable(next)));
  }

  /// Returns "joined" or "requested" (GR-03).
  Future<String> requestJoin(String groupId) async {
    final key = 'join:$groupId';
    if (state.busy.contains(key)) return '';
    _setBusy(key, true);
    try {
      final status = await repo.requestJoin(groupId);
      if (!isClosed && status == 'requested') {
        emit(state.copyWith(pending: Set<String>.unmodifiable({...state.pending, groupId})));
      }
      return status;
    } finally {
      if (!isClosed) _setBusy(key, false);
    }
  }

  /// Accepts or declines an invitation (GR-04).
  Future<void> respondInvite(String groupId, bool accept) async {
    final key = 'invite:$groupId';
    if (state.busy.contains(key)) return;
    _setBusy(key, true);
    try {
      await repo.respondInvite(groupId, accept);
    } finally {
      if (!isClosed) _setBusy(key, false);
    }
  }

  Future<String> createGroup({required String name, required String type, required bool isOpen}) =>
      repo.createGroup(name: name.trim(), type: type, isOpen: isOpen);

  @override
  Future<void> close() {
    _memberSub?.cancel();
    _inviteSub?.cancel();
    _debounce?.cancel();
    return super.close();
  }
}
