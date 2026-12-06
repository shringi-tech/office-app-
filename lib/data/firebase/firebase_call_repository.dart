import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/models.dart';
import '../repositories/repositories.dart';
import 'firebase_common.dart';

/// Call signalling through `calls/{callId}` (CL-01 to CL-06).
class FirebaseCallRepository implements CallRepository {
  CollectionReference<Map<String, dynamic>> get _calls => FirebaseFirestore.instance.collection('calls');

  @override
  Future<CallSession> startCall({required PublicProfile me, required String calleeId, required String chatId, required bool isVideo}) =>
      guard(() async {
        final uid = requireUid();
        final ref = _calls.doc();
        final data = <String, dynamic>{
          'callerId': uid,
          'callerName': me.name,
          'callerAvatar': me.profilePicUrl,
          'calleeId': calleeId,
          'chatId': chatId,
          'channel': ref.id,
          'isVideo': isVideo,
          'status': CallStatus.ringing.name,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        };
        await ref.set(data);
        return CallSession.fromMap(ref.id, {...data, 'createdAt': DateTime.now()});
      }, messages: const {'permission-denied': 'You cannot call this person'});

  @override
  Stream<CallSession?> watchCall(String callId) => guardStream(
      _calls.doc(callId).snapshots().map((d) => d.data() == null ? null : CallSession.fromMap(d.id, d.data()!)));

  @override
  Stream<List<CallSession>> incoming(String uid) => guardStream(_calls
      .where('calleeId', isEqualTo: uid)
      .where('status', isEqualTo: CallStatus.ringing.name)
      .snapshots()
      .map((s) => s.docs.map((d) => CallSession.fromMap(d.id, d.data())).toList()));

  @override
  Future<void> setStatus(String callId, CallStatus status) =>
      guard(() => _calls.doc(callId).update({'status': status.name, 'updatedAt': FieldValue.serverTimestamp()}));

  @override
  Future<CallToken> token(String callId) async {
    final res = await callFunction('issueCallToken', data: {'callId': callId}, messages: const {
      'failed-precondition': 'Calling is not available right now',
      'permission-denied': 'You are not part of this call',
    });
    final token = '${res['token'] ?? ''}';
    final appId = '${res['appId'] ?? ''}';
    if (token.isEmpty || appId.isEmpty) throw const AppException('Calling is not available right now', code: 'call-config');
    return CallToken(
      appId: appId,
      token: token,
      channel: '${res['channel'] ?? callId}',
      uid: (res['uid'] is num) ? (res['uid'] as num).toInt() : int.tryParse('${res['uid']}') ?? 0,
    );
  }
}
