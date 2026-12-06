import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/config/app_config.dart';
import '../models/models.dart';
import '../repositories/repositories.dart';
import 'firebase_common.dart';

/// Anonymous confessions (CF-01 to CF-08). Writes other than reactions and
/// reports go through callables so the poster stays anonymous.
class FirebaseConfessionRepository implements ConfessionRepository {
  FirebaseFirestore get _db => FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _confessions => _db.collection('confessions');

  String? _posterKey;
  String? _posterKeyUid;

  Future<Set<String>> _blockedKeys(String uid) async {
    try {
      final d = await _db.collection('users').doc(uid).get();
      final list = d.data()?['blockedPosterKeys'];
      return list is List ? list.map((e) => '$e').toSet() : <String>{};
    } catch (_) {
      return <String>{};
    }
  }

  @override
  Future<Paged<Confession>> fetch({Object? cursor}) => guard(() async {
        final uid = requireUid();
        var q = _confessions.where('hidden', isEqualTo: false).orderBy('createdAt', descending: true).limit(AppConfig.feedPageSize);
        if (cursor is DocumentSnapshot) q = q.startAfterDocument(cursor);
        final results = await Future.wait([q.get(), _blockedKeys(uid)]);
        final snap = results[0] as QuerySnapshot<Map<String, dynamic>>;
        final blocked = results[1] as Set<String>;
        final visible = snap.docs.where((d) => !blocked.contains(d.data()['posterKey'])).toList();
        final reactions = await Future.wait(visible.map((d) async {
          try {
            final r = await d.reference.collection('reactions').doc(uid).get();
            return r.data()?['type'] as String?;
          } catch (_) {
            return null;
          }
        }));
        return Paged([
          for (var i = 0; i < visible.length; i++) Confession.fromMap(visible[i].id, visible[i].data(), myReaction: reactions[i]),
        ], cursor: snap.docs.isEmpty ? cursor : snap.docs.last, hasMore: snap.docs.length == AppConfig.feedPageSize);
      });

  @override
  Future<String> create(String text, {required bool savedToActivity}) async {
    final res = await callFunction('createConfession', data: {'text': text.trim(), 'savedToActivity': savedToActivity}, messages: const {
      'resource-exhausted': 'You are posting too fast. Try again later.',
      'invalid-argument': 'Write between 3 and 1,000 characters',
    });
    return '${res['id'] ?? ''}';
  }

  @override
  Future<void> delete(String id) => callFunction('deleteConfession',
      data: {'id': id}, messages: const {'permission-denied': 'You can only delete your own confessions'});

  @override
  Future<void> react(String id, String? type) => guard(() async {
        final uid = requireUid();
        final ref = _confessions.doc(id).collection('reactions').doc(uid);
        if (type == null) {
          await ref.delete();
        } else {
          await ref.set({'type': type});
        }
      });

  @override
  Stream<List<Comment>> comments(String id) => guardStream(_confessions
      .doc(id)
      .collection('comments')
      .orderBy('createdAt')
      .snapshots()
      .map((s) => s.docs.map((d) => Comment.fromMap(d.id, d.data())).toList()));

  @override
  Future<void> addComment(String id, String text) => callFunction('addConfessionComment',
      data: {'id': id, 'text': text.trim()}, messages: const {'resource-exhausted': 'You are commenting too fast. Try again later.'});

  @override
  Future<void> report(String id, String reason) => guard(() async {
        final uid = requireUid();
        await _confessions.doc(id).collection('reports').doc(uid).set({'reason': reason, 'createdAt': FieldValue.serverTimestamp()});
      }, messages: const {
        'already-exists': 'You have already reported this',
        'permission-denied': 'You have already reported this',
      });

  @override
  Future<void> blockPoster(String id) => callFunction('blockConfessionPoster', data: {'id': id});

  @override
  Future<String> myPosterKey() async {
    final uid = requireUid();
    final cached = _posterKey;
    if (cached != null && _posterKeyUid == uid) return cached;
    final res = await callFunction('getMyPosterKey');
    final key = '${res['posterKey'] ?? ''}';
    if (key.isNotEmpty) {
      _posterKey = key;
      _posterKeyUid = uid;
    }
    return key;
  }

  @override
  Stream<List<SavedConfession>> saved(String uid) => guardStream(_db
      .collection('users')
      .doc(uid)
      .collection('savedConfessions')
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((s) => s.docs
          .map((d) => SavedConfession(id: d.id, text: '${d.data()['text'] ?? ''}', createdAt: parseTime(d.data()['createdAt'])))
          .toList()));

  @override
  Future<void> deleteSaved(String uid, String id) =>
      guard(() => _db.collection('users').doc(uid).collection('savedConfessions').doc(id).delete());
}
