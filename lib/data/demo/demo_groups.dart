// Demo groups, announcements and polls.

import 'package:image_picker/image_picker.dart';

import '../models/models.dart';
import '../repositories/repositories.dart';
import 'demo_misc.dart';
import 'demo_store.dart';

class DemoGroupRepository implements GroupRepository {
  final DemoStore s;
  final DemoMediaRepository media;
  DemoGroupRepository(this.s, this.media);

  GroupRec _group(String id) {
    final g = s.groups[id];
    if (g == null) throw const AppException('This group no longer exists.', code: 'not-found');
    return g;
  }

  void _requireMember(GroupRec g, String uid) {
    if (!g.members.containsKey(uid)) throw const AppException('Join the group first.', code: 'permission-denied');
  }

  void _requireAdmin(GroupRec g, String uid) {
    if (!g.isAdmin(uid)) throw const AppException('Only the group owner or an admin can do that.', code: 'permission-denied');
  }

  void _addMember(GroupRec g, String uid, GroupRole role) {
    final p = s.profileOf(uid);
    g.members[uid] = GroupMember(uid: uid, role: role, name: p.name, avatar: p.profilePicUrl);
    g.requests.remove(uid);
    s.invites[uid]?.remove(g.id);
  }

  void _notifyMembers(GroupRec g, String actor, String type, String title, String body) {
    for (final m in g.members.keys) {
      s.notify(m, type, title, body, data: {'groupId': g.id}, actor: actor);
    }
  }

  @override
  Stream<List<Membership>> myMemberships(String uid) => liveQuery(s.groupsTick, () {
        final l = [
          for (final g in s.groups.values)
            if (g.members.containsKey(uid)) Membership(groupId: g.id, name: g.name, type: g.type, role: g.roleOf(uid)!),
        ];
        l.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        return l;
      });

  @override
  Stream<List<GroupInvite>> myInvites(String uid) =>
      liveQuery(s.groupsTick, () => List<GroupInvite>.of(s.invites[uid]?.values ?? const <GroupInvite>[]));

  @override
  Future<List<Group>> discover({String query = '', String? type}) async {
    s.me;
    await s.lag();
    final q = query.trim().toLowerCase();
    final l = s.groups.values
        .where((g) => (q.isEmpty || g.name.toLowerCase().contains(q)) && (type == null || type.isEmpty || g.type == type))
        .map((g) => g.group)
        .toList();
    l.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return l;
  }

  @override
  Stream<Group?> watchGroup(String groupId) => liveQuery(s.groupsTick, () => s.groups[groupId]?.group);

  @override
  Future<String> createGroup({required String name, required String type, required bool isOpen}) async {
    final me = s.me;
    final n = name.trim();
    if (n.length < 3 || n.length > 60) throw const AppException('Group names use 3 to 60 characters.', code: 'invalid-argument');
    if (!groupTypes.contains(type)) throw const AppException('Choose a group type.', code: 'invalid-argument');
    await s.lag();
    final g = GroupRec(id: s.newId('g'), name: n, type: type, ownerId: me, isOpen: isOpen, createdAt: DateTime.now());
    _addMember(g, me, GroupRole.owner);
    s.groups[g.id] = g;
    DemoStore.bump(s.groupsTick);
    return g.id;
  }

  @override
  Future<String> requestJoin(String groupId) async {
    final me = s.me;
    final g = _group(groupId);
    await s.lag();
    if (g.members.containsKey(me)) throw const AppException('You are already a member.', code: 'already-exists');
    if (g.isOpen || (s.invites[me]?.containsKey(groupId) ?? false)) {
      _addMember(g, me, GroupRole.member);
      DemoStore.bump(s.groupsTick);
      return 'joined';
    }
    if (!g.requests.containsKey(me)) {
      final p = s.profileOf(me);
      g.requests[me] = JoinRequest(uid: me, name: p.name, avatar: p.profilePicUrl, createdAt: DateTime.now());
      for (final m in g.members.values) {
        if (m.role != GroupRole.member) {
          s.notify(m.uid, 'join_request', 'New request to join ${g.name}', '${p.name} wants to join.',
              data: {'groupId': g.id, 'userId': me}, actor: me);
        }
      }
      DemoStore.bump(s.groupsTick);
    }
    return 'requested';
  }

  @override
  Future<bool> hasPendingRequest(String groupId, String uid) async {
    await s.lag();
    return s.groups[groupId]?.requests.containsKey(uid) ?? false;
  }

  @override
  Stream<List<GroupMember>> members(String groupId) => liveQuery(s.groupsTick, () {
        final l = List<GroupMember>.of(s.groups[groupId]?.members.values ?? const <GroupMember>[]);
        l.sort((a, b) {
          final r = a.role.index.compareTo(b.role.index);
          return r != 0 ? r : a.name.toLowerCase().compareTo(b.name.toLowerCase());
        });
        return l;
      });

  @override
  Stream<List<JoinRequest>> joinRequests(String groupId) => liveQuery(s.groupsTick, () {
        final g = s.groups[groupId];
        final me = s.authUid.value;
        if (g == null || me == null) return const <JoinRequest>[];
        if (!g.isAdmin(me)) return [?g.requests[me]];
        return List<JoinRequest>.of(g.requests.values);
      });

  @override
  Future<void> respondJoin(String groupId, String uid, bool approve) async {
    final me = s.me;
    final g = _group(groupId);
    _requireAdmin(g, me);
    await s.lag();
    if (!g.requests.containsKey(uid)) throw const AppException('This request no longer exists.', code: 'not-found');
    if (approve && s.users.containsKey(uid)) {
      _addMember(g, uid, GroupRole.member);
    } else {
      g.requests.remove(uid);
    }
    DemoStore.bump(s.groupsTick);
  }

  @override
  Future<void> invite(String groupId, String uid) async {
    final me = s.me;
    final g = _group(groupId);
    _requireAdmin(g, me);
    if (!s.users.containsKey(uid)) throw const AppException('This user is no longer available.', code: 'not-found');
    if (g.members.containsKey(uid)) throw const AppException('They are already a member.', code: 'already-exists');
    if (s.invites[uid]?.containsKey(groupId) ?? false) throw const AppException('Already invited.', code: 'already-exists');
    await s.lag();
    final p = s.profileOf(me);
    s.invites.putIfAbsent(uid, () => {})[groupId] =
        GroupInvite(groupId: groupId, groupName: g.name, invitedBy: me, invitedByName: p.name);
    DemoStore.bump(s.groupsTick);
    s.notify(uid, 'group_invite', 'New group invitation', '${p.name} invited you to ${g.name}.',
        data: {'groupId': groupId, 'userId': me}, actor: me);
  }

  @override
  Future<void> respondInvite(String groupId, bool accept) async {
    final me = s.me;
    await s.lag();
    final inv = s.invites[me]?.remove(groupId);
    if (inv == null) throw const AppException('This invitation no longer exists.', code: 'not-found');
    final g = s.groups[groupId];
    if (accept) {
      if (g == null) throw const AppException('This group no longer exists.', code: 'not-found');
      if (!g.members.containsKey(me)) _addMember(g, me, GroupRole.member);
    }
    DemoStore.bump(s.groupsTick);
  }

  @override
  Future<void> leave(String groupId) async {
    final me = s.me;
    final g = _group(groupId);
    if (g.roleOf(me) == GroupRole.owner) {
      throw const AppException('Transfer ownership or delete the group first.', code: 'failed-precondition');
    }
    await s.lag();
    g.members.remove(me);
    DemoStore.bump(s.groupsTick);
  }

  @override
  Future<void> transferOwnership(String groupId, String uid) async {
    final me = s.me;
    final g = _group(groupId);
    if (g.ownerId != me) throw const AppException('Only the owner can transfer the group.', code: 'permission-denied');
    final target = g.members[uid];
    final mine = g.members[me];
    if (target == null || mine == null || uid == me) throw const AppException('Choose another member of the group.', code: 'not-found');
    await s.lag();
    g.members[uid] = GroupMember(uid: uid, role: GroupRole.owner, name: target.name, avatar: target.avatar);
    g.members[me] = GroupMember(uid: me, role: GroupRole.admin, name: mine.name, avatar: mine.avatar);
    g.ownerId = uid;
    DemoStore.bump(s.groupsTick);
  }

  @override
  Future<void> setRole(String groupId, String uid, GroupRole role) async {
    final me = s.me;
    final g = _group(groupId);
    _requireAdmin(g, me);
    if (role == GroupRole.owner) throw const AppException('Ownership cannot be transferred here.', code: 'invalid-argument');
    final target = g.members[uid];
    if (target == null) throw const AppException('They are not a member.', code: 'not-found');
    if (target.role == GroupRole.owner) throw const AppException('The owner role cannot be changed.', code: 'permission-denied');
    await s.lag();
    g.members[uid] = GroupMember(uid: uid, role: role, name: target.name, avatar: target.avatar);
    DemoStore.bump(s.groupsTick);
  }

  @override
  Future<void> removeMember(String groupId, String uid) async {
    final me = s.me;
    final g = _group(groupId);
    _requireAdmin(g, me);
    final target = g.members[uid];
    if (target == null) return;
    if (uid == me) throw const AppException('Use Leave group instead.', code: 'invalid-argument');
    if (target.role == GroupRole.owner) throw const AppException('The owner cannot be removed.', code: 'permission-denied');
    if (target.role == GroupRole.admin && g.roleOf(me) != GroupRole.owner) {
      throw const AppException('Only the owner can remove an admin.', code: 'permission-denied');
    }
    await s.lag();
    g.members.remove(uid);
    DemoStore.bump(s.groupsTick);
  }

  @override
  Future<void> deleteGroup(String groupId) async {
    final me = s.me;
    final g = _group(groupId);
    _requireAdmin(g, me);
    await s.lag();
    s.groups.remove(groupId);
    for (final m in s.invites.values) {
      m.remove(groupId);
    }
    DemoStore.bump(s.groupsTick);
  }

  @override
  Future<void> updateSettings(String groupId, {bool? isOpen, bool? membersCanPost}) async {
    final me = s.me;
    final g = _group(groupId);
    _requireAdmin(g, me);
    await s.lag();
    if (isOpen != null) g.isOpen = isOpen;
    if (membersCanPost != null) g.membersCanPost = membersCanPost;
    DemoStore.bump(s.groupsTick);
  }

  @override
  Stream<List<Announcement>> announcements(String groupId) => liveQuery(s.groupsTick, () {
        final g = s.groups[groupId];
        final me = s.authUid.value;
        if (g == null || me == null || !g.members.containsKey(me)) return const <Announcement>[];
        final l = List<Announcement>.of(g.announcements);
        l.sort((a, b) => (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));
        return l;
      });

  @override
  Future<void> addAnnouncement(String groupId,
      {required String title,
      required String content,
      XFile? media,
      MediaType mediaType = MediaType.none,
      ProgressCallback? onProgress}) async {
    final me = s.me;
    final g = _group(groupId);
    _requireMember(g, me);
    if (!g.isAdmin(me) && !g.membersCanPost) {
      throw const AppException('Only the group owner or an admin can post announcements.', code: 'permission-denied');
    }
    if (title.trim().isEmpty || content.trim().isEmpty) {
      throw const AppException('Add a title and a message.', code: 'invalid-argument');
    }
    var url = '';
    var type = MediaType.none;
    if (media != null && mediaType != MediaType.none) {
      url = (await this.media.upload(media, 'groups/$groupId/$me/${media.name}', type: mediaType, onProgress: onProgress)).url;
      type = mediaType;
    } else {
      await s.lag();
    }
    g.announcements.add(Announcement(
      id: s.newId('a'),
      authorId: me,
      authorName: s.profileOf(me).name,
      title: title.trim(),
      content: content.trim(),
      mediaType: type,
      mediaUrl: url,
      createdAt: DateTime.now(),
    ));
    DemoStore.bump(s.groupsTick);
    _notifyMembers(g, me, 'announcement', 'Your boss has spoken', '${g.name}: ${title.trim()}');
  }

  @override
  Stream<List<Poll>> polls(String groupId) => liveQuery(s.groupsTick, () {
        final g = s.groups[groupId];
        final me = s.authUid.value;
        if (g == null || me == null || !g.members.containsKey(me)) return const <Poll>[];
        final l = [for (final r in g.polls) _view(r, me)];
        l.sort((a, b) => (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));
        return l;
      });

  Poll _view(PollRec r, String me) {
    final p = r.poll;
    return Poll(
      id: p.id,
      groupId: p.groupId,
      question: p.question,
      category: p.category,
      options: p.options,
      voteCounts: p.voteCounts,
      totalVotes: p.totalVotes,
      imageUrl: p.imageUrl,
      creatorId: p.creatorId,
      anonymous: p.anonymous,
      createdAt: p.createdAt,
      myVote: r.votes[me],
    );
  }

  @override
  Future<void> createPoll(String groupId,
      {required String question, required String category, required List<String> options, XFile? image}) async {
    final me = s.me;
    final g = _group(groupId);
    _requireMember(g, me);
    final q = question.trim();
    final opts = options.map((o) => o.trim()).where((o) => o.isNotEmpty).toList();
    if (q.isEmpty) throw const AppException('Write a question.', code: 'invalid-argument');
    if (opts.length < 2 || opts.length > 5) throw const AppException('Polls need 2 to 5 options.', code: 'invalid-argument');
    if (!pollCategories.containsKey(category)) throw const AppException('Choose a poll type.', code: 'invalid-argument');
    var url = '';
    if (image != null) {
      url = (await media.upload(image, 'groups/$groupId/$me/${image.name}', type: MediaType.image)).url;
    } else {
      await s.lag();
    }
    g.polls.add(PollRec(Poll(
      id: s.newId('poll'),
      groupId: groupId,
      question: q,
      category: category,
      options: opts,
      voteCounts: {for (var i = 0; i < opts.length; i++) '$i': 0},
      imageUrl: url,
      creatorId: me,
      anonymous: category == 'hr_scenario',
      createdAt: DateTime.now(),
    )));
    DemoStore.bump(s.groupsTick);
    _notifyMembers(g, me, 'poll', 'Your team wants your opinion', '${g.name}: $q');
  }

  @override
  Future<void> vote(String groupId, String pollId, int option) async {
    final me = s.me;
    final g = _group(groupId);
    _requireMember(g, me);
    final r = g.polls.where((p) => p.poll.id == pollId).firstOrNull;
    if (r == null) throw const AppException('This poll no longer exists.', code: 'not-found');
    if (option < 0 || option >= r.poll.options.length) throw const AppException('Choose an option.', code: 'invalid-argument');
    if (r.votes.containsKey(me)) throw const AppException('You have already voted.', code: 'already-exists');
    await s.lag();
    r.votes[me] = option;
    final counted = r.poll.withVote(option);
    r.poll = Poll(
      id: counted.id,
      groupId: counted.groupId,
      question: counted.question,
      category: counted.category,
      options: counted.options,
      voteCounts: counted.voteCounts,
      totalVotes: counted.totalVotes,
      imageUrl: counted.imageUrl,
      creatorId: counted.creatorId,
      anonymous: counted.anonymous,
      createdAt: counted.createdAt,
    );
    DemoStore.bump(s.groupsTick);
  }
}
