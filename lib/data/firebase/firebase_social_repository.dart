import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/models.dart';
import '../repositories/repositories.dart';
import 'firebase_common.dart';

/// Friend requests, friends and blocking (FR-01 to FR-06).
class FirebaseSocialRepository implements SocialRepository {
  FirebaseFirestore get _db => FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _requests => _db.collection('friend_requests');

  @override
  Stream<List<FriendRequest>> incomingRequests(String uid) => guardStream(_requests
      .where('to', isEqualTo: uid)
      .where('status', isEqualTo: 'pending')
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((s) => s.docs.map((d) => FriendRequest.fromMap(d.id, d.data())).toList()));

  Future<bool> _pending(String id) async {
    try {
      final d = await _requests.doc(id).get();
      return d.exists && d.data()?['status'] == 'pending';
    } on FirebaseException {
      // A missing request may be unreadable under the rules.
      return false;
    }
  }

  @override
  Future<Relation> relationTo(String me, String other) => guard(() async {
        if (me == other) return Relation.self;
        final meDoc = await _db.collection('users').doc(me).get();
        final m = meDoc.data() ?? const <String, dynamic>{};
        final blocked = (m['blockedUsers'] as List?)?.contains(other) ?? false;
        if (blocked) return Relation.blocked;
        final friends = (m['friends'] as List?)?.contains(other) ?? false;
        if (friends) return Relation.friends;
        final results = await Future.wait([_pending('${me}_$other'), _pending('${other}_$me')]);
        if (results[0]) return Relation.requestSent;
        if (results[1]) return Relation.requestReceived;
        return Relation.none;
      });

  @override
  Future<void> sendRequest(String toUid) => callFunction('sendFriendRequest', data: {'toUid': toUid}, messages: const {
        'already-exists': 'You have already sent a request',
        'failed-precondition': 'You cannot send a request to this person',
        'permission-denied': 'You cannot send a request to this person',
      });

  @override
  Future<void> respond(String requestId, bool accept) =>
      callFunction('respondFriendRequest', data: {'requestId': requestId, 'accept': accept}, messages: const {
        'not-found': 'That request is no longer available',
        'failed-precondition': 'That request is no longer available',
      });

  @override
  Future<void> removeFriend(String uid) => callFunction('removeFriend', data: {'uid': uid});

  @override
  Future<void> blockUser(String uid) => callFunction('blockUser', data: {'uid': uid});
}
