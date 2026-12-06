import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/session/session_cubit.dart';
import '../../../data/models/models.dart';
import '../../../data/repositories/repositories.dart';

const _keep = Object();

/// State for one group: header, the caller's role, announcements, polls,
/// members and join requests. Collections are unmodifiable (GR-08).
class GroupDetailState extends Equatable {
  final bool groupLoaded;
  final Group? group;
  final String? groupError;

  /// True once the caller's membership has been read.
  final bool roleLoaded;

  /// The caller's role, or null when not a member.
  final GroupRole? myRole;

  /// True when a non-member has a join request awaiting approval.
  final bool pendingRequest;

  final List<Announcement>? announcements;
  final String? announcementsError;
  final List<Poll>? polls;
  final String? pollsError;
  final List<GroupMember>? members;
  final String? membersError;
  final List<JoinRequest> requests;

  /// Votes cast in this session that the poll stream has not yet confirmed.
  final Map<String, int> myVotes;

  /// Keys of actions in progress.
  final Set<String> busy;

  const GroupDetailState({
    this.groupLoaded = false,
    this.group,
    this.groupError,
    this.roleLoaded = false,
    this.myRole,
    this.pendingRequest = false,
    this.announcements,
    this.announcementsError,
    this.polls,
    this.pollsError,
    this.members,
    this.membersError,
    this.requests = const [],
    this.myVotes = const {},
    this.busy = const {},
  });

  bool get isMember => myRole != null;
  bool get isOwner => myRole == GroupRole.owner;
  bool get isAdmin => myRole == GroupRole.owner || myRole == GroupRole.admin;

  /// Owners and admins always post; members only when the group allows (GR-05).
  bool get canPost => isAdmin || (isMember && (group?.membersCanPost ?? false));

  /// Poll with this session's unconfirmed vote applied.
  Poll pollView(Poll p) {
    final v = myVotes[p.id];
    return (p.myVote == null && v != null) ? p.withVote(v) : p;
  }

  GroupDetailState copyWith({
    bool? groupLoaded,
    Object? group = _keep,
    Object? groupError = _keep,
    bool? roleLoaded,
    Object? myRole = _keep,
    bool? pendingRequest,
    Object? announcements = _keep,
    Object? announcementsError = _keep,
    Object? polls = _keep,
    Object? pollsError = _keep,
    Object? members = _keep,
    Object? membersError = _keep,
    List<JoinRequest>? requests,
    Map<String, int>? myVotes,
    Set<String>? busy,
  }) =>
      GroupDetailState(
        groupLoaded: groupLoaded ?? this.groupLoaded,
        group: identical(group, _keep) ? this.group : group as Group?,
        groupError: identical(groupError, _keep) ? this.groupError : groupError as String?,
        roleLoaded: roleLoaded ?? this.roleLoaded,
        myRole: identical(myRole, _keep) ? this.myRole : myRole as GroupRole?,
        pendingRequest: pendingRequest ?? this.pendingRequest,
        announcements: identical(announcements, _keep) ? this.announcements : announcements as List<Announcement>?,
        announcementsError:
            identical(announcementsError, _keep) ? this.announcementsError : announcementsError as String?,
        polls: identical(polls, _keep) ? this.polls : polls as List<Poll>?,
        pollsError: identical(pollsError, _keep) ? this.pollsError : pollsError as String?,
        members: identical(members, _keep) ? this.members : members as List<GroupMember>?,
        membersError: identical(membersError, _keep) ? this.membersError : membersError as String?,
        requests: requests ?? this.requests,
        myVotes: myVotes ?? this.myVotes,
        busy: busy ?? this.busy,
      );

  @override
  List<Object?> get props => [
        groupLoaded,
        group,
        groupError,
        roleLoaded,
        myRole,
        pendingRequest,
        announcements,
        announcementsError,
        polls,
        pollsError,
        members,
        membersError,
        requests,
        myVotes,
        busy,
      ];
}

class GroupDetailCubit extends Cubit<GroupDetailState> {
  final GroupRepository repo;
  final String groupId;
  final String uid;

  StreamSubscription<Group?>? _groupSub;
  StreamSubscription<List<Membership>>? _roleSub;
  StreamSubscription<List<Announcement>>? _annSub;
  StreamSubscription<List<Poll>>? _pollSub;
  StreamSubscription<List<GroupMember>>? _memberSub;
  StreamSubscription<List<JoinRequest>>? _requestSub;

  GroupDetailCubit(this.repo, this.groupId, this.uid) : super(const GroupDetailState()) {
    _listenGroup();
    _listenRole();
  }

  // ---------------------------------------------------------------- streams

  void _listenGroup() {
    _groupSub?.cancel();
    _groupSub = repo.watchGroup(groupId).listen(
          (g) => emit(state.copyWith(groupLoaded: true, group: g, groupError: null)),
          onError: (Object e) => emit(state.copyWith(groupLoaded: true, groupError: errorText(e))),
        );
  }

  void _listenRole() {
    _roleSub?.cancel();
    _roleSub = repo.myMemberships(uid).listen((list) {
      GroupRole? role;
      for (final m in list) {
        if (m.groupId == groupId) role = m.role;
      }
      _applyRole(role);
    }, onError: (Object _) => _applyRole(null));
  }

  void _applyRole(GroupRole? role) {
    final wasMember = state.isMember;
    final wasAdmin = state.isAdmin;
    emit(state.copyWith(roleLoaded: true, myRole: role, pendingRequest: role != null ? false : null));
    final isMember = role != null;
    final isAdmin = role == GroupRole.owner || role == GroupRole.admin;
    if (isMember && !wasMember) {
      _listenAnnouncements();
      _listenPolls();
      _listenMembers();
    } else if (!isMember && wasMember) {
      _annSub?.cancel();
      _pollSub?.cancel();
      _memberSub?.cancel();
      emit(state.copyWith(announcements: null, polls: null, members: null));
    }
    if (!isMember && !wasMember) _checkPending();
    if (isAdmin && !wasAdmin) _listenRequests();
    if (!isAdmin && wasAdmin) {
      _requestSub?.cancel();
      emit(state.copyWith(requests: const []));
    }
  }

  Future<void> _checkPending() async {
    try {
      final p = await repo.hasPendingRequest(groupId, uid);
      if (!isClosed && !state.isMember) emit(state.copyWith(pendingRequest: p));
    } catch (_) {}
  }

  void _listenAnnouncements() {
    _annSub?.cancel();
    _annSub = repo.announcements(groupId).listen(
          (l) => emit(state.copyWith(announcements: List<Announcement>.unmodifiable(l), announcementsError: null)),
          onError: (Object e) => emit(state.copyWith(announcementsError: errorText(e))),
        );
  }

  void _listenPolls() {
    _pollSub?.cancel();
    _pollSub = repo.polls(groupId).listen(
          (l) => emit(state.copyWith(polls: List<Poll>.unmodifiable(l), pollsError: null)),
          onError: (Object e) => emit(state.copyWith(pollsError: errorText(e))),
        );
  }

  void _listenMembers() {
    _memberSub?.cancel();
    _memberSub = repo.members(groupId).listen(
          (l) => emit(state.copyWith(members: List<GroupMember>.unmodifiable(l), membersError: null)),
          onError: (Object e) => emit(state.copyWith(membersError: errorText(e))),
        );
  }

  void _listenRequests() {
    _requestSub?.cancel();
    _requestSub = repo.joinRequests(groupId).listen(
          (l) => emit(state.copyWith(requests: List<JoinRequest>.unmodifiable(l))),
          onError: (Object _) {},
        );
  }

  void retryGroup() {
    emit(state.copyWith(groupLoaded: false, groupError: null));
    _listenGroup();
  }

  void retryAnnouncements() {
    emit(state.copyWith(announcements: null, announcementsError: null));
    _listenAnnouncements();
  }

  void retryPolls() {
    emit(state.copyWith(polls: null, pollsError: null));
    _listenPolls();
  }

  void retryMembers() {
    emit(state.copyWith(members: null, membersError: null));
    _listenMembers();
  }

  // ---------------------------------------------------------------- actions

  Future<T> _run<T>(String key, Future<T> Function() f) async {
    if (state.busy.contains(key)) throw const AppException('Please wait.', code: 'busy');
    emit(state.copyWith(busy: Set<String>.unmodifiable({...state.busy, key})));
    try {
      return await f();
    } finally {
      if (!isClosed) emit(state.copyWith(busy: Set<String>.unmodifiable({...state.busy}..remove(key))));
    }
  }

  /// Casts the caller's single vote (GR-06, GR-07).
  Future<void> vote(String pollId, int option) async {
    if (state.myVotes.containsKey(pollId)) return;
    emit(state.copyWith(myVotes: Map<String, int>.unmodifiable({...state.myVotes, pollId: option})));
    try {
      await _run('vote:$pollId', () => repo.vote(groupId, pollId, option));
    } catch (e) {
      if (!isClosed) emit(state.copyWith(myVotes: Map<String, int>.unmodifiable({...state.myVotes}..remove(pollId))));
      rethrow;
    }
  }

  Future<String> requestJoin() => _run('join', () async {
        final status = await repo.requestJoin(groupId);
        if (!isClosed && status == 'requested') emit(state.copyWith(pendingRequest: true));
        return status;
      });

  Future<void> respondJoin(String memberUid, bool approve) =>
      _run('request:$memberUid', () => repo.respondJoin(groupId, memberUid, approve));

  Future<void> setRole(String memberUid, GroupRole role) =>
      _run('member:$memberUid', () => repo.setRole(groupId, memberUid, role));

  Future<void> transferOwnership(String memberUid) =>
      _run('member:$memberUid', () => repo.transferOwnership(groupId, memberUid));

  Future<void> removeMember(String memberUid) => _run('member:$memberUid', () => repo.removeMember(groupId, memberUid));

  Future<void> leave() => _run('leave', () => repo.leave(groupId));

  Future<void> deleteGroup() => _run('delete', () => repo.deleteGroup(groupId));

  Future<void> updateSettings({bool? isOpen, bool? membersCanPost}) =>
      _run('settings', () => repo.updateSettings(groupId, isOpen: isOpen, membersCanPost: membersCanPost));

  @override
  Future<void> close() {
    _groupSub?.cancel();
    _roleSub?.cancel();
    _annSub?.cancel();
    _pollSub?.cancel();
    _memberSub?.cancel();
    _requestSub?.cancel();
    return super.close();
  }
}
