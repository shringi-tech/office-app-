import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/models.dart';
import '../repositories/repositories.dart';
import 'firebase_common.dart';

/// In-app notifications `notifications/{uid}/items` (NT-01, NT-03).
class FirebaseNotificationRepository implements NotificationRepository {
  CollectionReference<Map<String, dynamic>> _items(String uid) =>
      FirebaseFirestore.instance.collection('notifications').doc(uid).collection('items');

  @override
  Stream<List<AppNotification>> watch(String uid) => guardStream(_items(uid)
      .orderBy('createdAt', descending: true)
      .limit(100)
      .snapshots()
      .map((s) => s.docs.map((d) => AppNotification.fromMap(d.id, d.data())).toList()));

  @override
  Future<void> markRead(String uid, String id) => guard(() => _items(uid).doc(id).update({'read': true}));

  @override
  Future<void> markAllRead(String uid) => guard(() async {
        final unread = await _items(uid).where('read', isEqualTo: false).limit(500).get();
        if (unread.docs.isEmpty) return;
        final batch = FirebaseFirestore.instance.batch();
        for (final d in unread.docs) {
          batch.update(d.reference, {'read': true});
        }
        await batch.commit();
      });

  @override
  Future<void> delete(String uid, String id) => guard(() => _items(uid).doc(id).delete());
}
