import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';

import '../models/models.dart';
import '../repositories/repositories.dart';
import 'firebase_common.dart';
import 'firebase_media_repository.dart';
import 'firebase_profile_repository.dart';

/// Groups, membership, announcements and polls (GR-01 to GR-14).
/// All membership changes go through callables.
class FirebaseGroupRepository implements GroupRepository {
  final FirebaseProfileRepository profiles;
  final MediaRepository media;
  FirebaseGroupRepository({required this.profiles, required this.media});

  FirebaseFirestore get _db => FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _groups => _db.collection('groups');

  static const _notAllowed = {'permission-denied': 'Only group admins can do that'};

  @override
  Stream<List<Membership>> myMemberships(String uid) => guardStream(_db
      .collection('users')
      .doc(uid)
      .collection('memberships')
      .orderBy('joinedAt', descending: true)
      .snapshots()
      .map((s) => s.docs.map((d) => Membership.fromMap({...d.data(), 'groupId': d.id})).toList()));

  @override
  Stream<List<GroupInvite>> myInvites(String uid) => guardStream(_db
      .collection('users')
      .doc(uid)
      .collection('groupInvites')
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((s) => s.docs.map((d) => GroupInvite.fromMap({...d.data(), 'groupId': d.id})).toList()));

  @override
  Future<List<Group>> discover({String query = '', String? type}) => guard(() async {
        final q = query.trim().toLowerCase();
        Query<Map<String, dynamic>> ref = _groups.orderBy('nameLower');
        if (q.isNotEmpty) ref = ref.where('nameLower', isGreaterThanOrEqualTo: q).where('nameLower', isLessThan: '$q');
        final snap = await ref.limit(30).get();
        return [
          for (final d in snap.docs)
            if (type == null || type.isEmpty || d.data()['type'] == type) Group.fromMap(d.id, d.data()),
        ];
      });

  @override
  Stream<Group?> watchGroup(String groupId) =>
      guardStream(_groups.doc(groupId).snapshots().map((d) => d.data() == null ? null : Group.fromMap(d.id, d.data()!)));

  @override
  Future<String> createGroup({required String name, required String type, required bool isOpen}) async {
    final res = await callFunction('createGroup',
        data: {'name': name.trim(), 'type': type, 'isOpen': isOpen},
        messages: const {'already-exists': 'A group with that name already exists'});
    return '${res['groupId'] ?? ''}';
  }

  @override
  Future<String> requestJoin(String groupId) async {
    final res = await callFunction('requestJoin', data: {'groupId': groupId}, messages: const {
      'already-exists': 'You have already asked to join',
      'failed-precondition': 'You cannot join this group',
    });
    return res['status'] == 'joined' ? 'joined' : 'requested';
  }

  @override
  Future<bool> hasPendingRequest(String groupId, String uid) async {
    try {
      return (await _groups.doc(groupId).collection('joinRequests').doc(uid).get()).exists;
    } on FirebaseException {
      return false;
    }
  }

  @override
  Stream<List<GroupMember>> members(String groupId) => guardStream(_groups
      .doc(groupId)
      .collection('members')
      .snapshots()
      .map((s) => s.docs.map((d) => GroupMember.fromMap({...d.data(), 'uid': d.id})).toList()));

  @override
  Stream<List<JoinRequest>> joinRequests(String groupId) => guardStream(_groups
      .doc(groupId)
      .collection('joinRequests')
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((s) => s.docs.map((d) => JoinRequest.fromMap({...d.data(), 'uid': d.id})).toList()));

  @override
  Future<void> respondJoin(String groupId, String uid, bool approve) =>
      callFunction('respondJoin', data: {'groupId': groupId, 'uid': uid, 'approve': approve}, messages: _notAllowed);

  @override
  Future<void> invite(String groupId, String uid) => callFunction('inviteToGroup', data: {'groupId': groupId, 'uid': uid}, messages: const {
        'already-exists': 'That person is already invited or a member',
        'permission-denied': 'Only group admins can invite',
      });

  @override
  Future<void> respondInvite(String groupId, bool accept) => callFunction('respondInvite',
      data: {'groupId': groupId, 'accept': accept}, messages: const {'not-found': 'That invitation is no longer available'});

  @override
  Future<void> leave(String groupId) => callFunction('leaveGroup',
      data: {'groupId': groupId}, messages: const {'failed-precondition': 'Hand over ownership before leaving the group'});

  @override
  Future<void> setRole(String groupId, String uid, GroupRole role) => callFunction('setMemberRole',
      data: {'groupId': groupId, 'uid': uid, 'role': role == GroupRole.admin ? 'admin' : 'member'}, messages: _notAllowed);

  @override
  Future<void> transferOwnership(String groupId, String uid) => callFunction('transferOwnership',
      data: {'groupId': groupId, 'uid': uid}, messages: const {'permission-denied': 'Only the owner can transfer the group'});

  @override
  Future<void> removeMember(String groupId, String uid) =>
      callFunction('removeMember', data: {'groupId': groupId, 'uid': uid}, messages: _notAllowed);

  @override
  Future<void> deleteGroup(String groupId) =>
      callFunction('deleteGroup', data: {'groupId': groupId}, messages: const {'permission-denied': 'Only the owner can delete the group'});

  @override
  Future<void> updateSettings(String groupId, {bool? isOpen, bool? membersCanPost}) => callFunction('updateGroupSettings',
      data: {
        'groupId': groupId,
        'isOpen': ?isOpen,
        'membersCanPost': ?membersCanPost,
      },
      messages: _notAllowed);

  @override
  Stream<List<Announcement>> announcements(String groupId) => guardStream(_groups
      .doc(groupId)
      .collection('announcements')
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((s) => s.docs.map((d) => Announcement.fromMap(d.id, d.data())).toList()));

  Future<UploadResult?> _uploadGroupMedia(String groupId, XFile? file, MediaType type, ProgressCallback? onProgress) async {
    if (file == null) return null;
    final uid = requireUid();
    final t = type == MediaType.none ? MediaType.image : type;
    return media.upload(file, 'groups/$groupId/$uid/${FirebaseMediaRepository.fileNameFor(file, t)}', type: t, onProgress: onProgress);
  }

  @override
  Future<void> addAnnouncement(String groupId,
      {required String title,
      required String content,
      XFile? media,
      MediaType mediaType = MediaType.none,
      ProgressCallback? onProgress}) async {
    final uid = requireUid();
    final me = await guard(() => profiles.currentProfile());
    final up = await _uploadGroupMedia(groupId, media, mediaType, onProgress);
    try {
      await _groups.doc(groupId).collection('announcements').add({
        'authorId': uid,
        'authorName': me.name,
        'title': title.trim(),
        'content': content.trim(),
        'mediaType': up == null ? 'none' : (mediaType == MediaType.none ? 'image' : mediaType.name),
        'mediaUrl': up?.url ?? '',
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      if (up != null) await this.media.deleteByPath(up.path).catchError((_) {});
      throw mapError(e, messages: const {'permission-denied': 'Only group admins can post announcements'});
    }
  }

  @override
  Stream<List<Poll>> polls(String groupId) {
    final pollsRef = _groups.doc(groupId).collection('polls');
    return guardStream(pollsRef.orderBy('createdAt', descending: true).snapshots().asyncMap((s) async {
      final uid = requireUid();
      final votes = await Future.wait(s.docs.map((d) async {
        try {
          final v = await d.reference.collection('votes').doc(uid).get();
          return (v.data()?['option'] as num?)?.toInt();
        } catch (_) {
          return null;
        }
      }));
      return [
        for (var i = 0; i < s.docs.length; i++) Poll.fromMap(s.docs[i].id, groupId, s.docs[i].data(), myVote: votes[i]),
      ];
    }));
  }

  @override
  Future<void> createPoll(String groupId,
      {required String question, required String category, required List<String> options, XFile? image}) async {
    final uid = requireUid();
    final opts = options.map((o) => o.trim()).where((o) => o.isNotEmpty).toList();
    if (opts.length < 2 || opts.length > 5) throw const AppException('Polls need 2 to 5 options', code: 'invalid-argument');
    final up = await _uploadGroupMedia(groupId, image, MediaType.image, null);
    try {
      await _groups.doc(groupId).collection('polls').add({
        'question': question.trim(),
        'category': category,
        'options': opts,
        'voteCounts': {for (var i = 0; i < opts.length; i++) '$i': 0},
        'totalVotes': 0,
        'imageUrl': up?.url ?? '',
        'creatorId': uid,
        'anonymous': category == 'hr_scenario',
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      if (up != null) await media.deleteByPath(up.path).catchError((_) {});
      throw mapError(e, messages: const {'permission-denied': 'Only group members can create polls'});
    }
  }

  @override
  Future<void> vote(String groupId, String pollId, int option) => guard(() async {
        final uid = requireUid();
        await _groups
            .doc(groupId)
            .collection('polls')
            .doc(pollId)
            .collection('votes')
            .doc(uid)
            .set({'option': option, 'createdAt': FieldValue.serverTimestamp()});
      }, messages: const {
        'permission-denied': 'You have already voted',
        'already-exists': 'You have already voted',
      });
}
