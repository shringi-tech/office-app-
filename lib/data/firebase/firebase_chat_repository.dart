import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';

import '../models/models.dart';
import '../repositories/repositories.dart';
import 'firebase_common.dart';
import 'firebase_media_repository.dart';

/// One-to-one chats (MS-01 to MS-09). Chats are created by the server when a
/// friend request is accepted.
class FirebaseChatRepository implements ChatRepository {
  final MediaRepository media;
  FirebaseChatRepository({required this.media});

  static const _sendTimeout = Duration(seconds: 30);

  FirebaseFirestore get _db => FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _chats => _db.collection('chats');

  @override
  Stream<List<Chat>> chats(String uid) => guardStream(_chats
      .where('participants', arrayContains: uid)
      .orderBy('lastMessageAt', descending: true)
      .snapshots()
      .map((s) => s.docs.map((d) => Chat.fromMap(d.id, d.data())).toList()));

  @override
  Stream<List<ChatMessage>> messages(String chatId, {int limit = 50}) => guardStream(_chats
      .doc(chatId)
      .collection('messages')
      .orderBy('createdAt', descending: true)
      .limit(limit)
      .snapshots(includeMetadataChanges: true)
      .map((s) => s.docs.reversed
          .map((d) => ChatMessage.fromMap(d.id, d.data(), pending: d.metadata.hasPendingWrites))
          .toList()));

  Future<void> _write(String chatId, Map<String, dynamic> data) async {
    final uid = requireUid();
    try {
      await _chats.doc(chatId).collection('messages').add({
        'senderId': uid,
        'seen': false,
        'text': '',
        'imageUrl': '',
        ...data,
        'createdAt': FieldValue.serverTimestamp(),
      }).timeout(_sendTimeout);
    } catch (e) {
      final mapped = mapError(e, messages: const {'permission-denied': 'You can no longer message this person'});
      if (mapped.code == 'timeout' || mapped.code == 'unavailable') {
        throw AppException('Message not sent. Check your connection and retry.', code: mapped.code);
      }
      throw mapped;
    }
  }

  @override
  Future<void> sendText(String chatId, String text, {MessageType type = MessageType.text}) {
    final t = text.trim();
    if (t.isEmpty) return Future.value();
    return _write(chatId, {'type': type.name, 'text': t});
  }

  @override
  Future<void> sendImage(String chatId, XFile image, {ProgressCallback? onProgress}) async {
    final uid = requireUid();
    final res = await media.upload(image, 'chats/$chatId/$uid/${FirebaseMediaRepository.fileNameFor(image, MediaType.image)}',
        type: MediaType.image, onProgress: onProgress);
    await _write(chatId, {'type': MessageType.image.name, 'imageUrl': res.url});
  }

  @override
  Future<void> markSeen(String chatId, List<String> messageIds) => guard(() async {
        final uid = requireUid();
        final chatRef = _chats.doc(chatId);
        final ids = messageIds.toSet().toList();
        // A batch holds at most 500 writes; keep one slot for the chat summary.
        for (var start = 0; start < ids.length || start == 0; start += 499) {
          final batch = _db.batch();
          for (final id in ids.skip(start).take(499)) {
            batch.update(chatRef.collection('messages').doc(id), {'seen': true});
          }
          if (start == 0) batch.update(chatRef, {'unread.$uid': 0});
          await batch.commit();
          if (ids.length <= 499) break;
        }
      });
}
