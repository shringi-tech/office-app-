import 'package:cloud_firestore/cloud_firestore.dart';

import '../mail_templates.dart';
import '../models/models.dart';
import '../repositories/repositories.dart';
import 'firebase_common.dart';

/// Smart Mail generation and drafts (SM-01 to SM-10).
class FirebaseMailRepository implements MailRepository {
  FirebaseFirestore get _db => FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> _drafts(String uid) => _db.collection('users').doc(uid).collection('drafts');

  @override
  Future<MailResult> generate({
    required String rawText,
    required String mode,
    required String length,
    required int variation,
    required String greeting,
    String senderName = '',
    String recipientName = '',
  }) async {
    try {
      final res = await callFunction('generateEmails', data: {
        'rawText': rawText,
        'mode': mode,
        'length': length,
        'variation': variation,
        'greeting': greeting,
        if (recipientName.trim().isNotEmpty) 'recipientName': recipientName.trim(),
      });
      final list = res['emails'];
      if (list is List && list.length == 5) {
        final emails = <GeneratedEmail>[];
        for (final e in list) {
          if (e is! Map) throw const FormatException();
          final text = '${e['text'] ?? ''}';
          if (text.trim().isEmpty) throw const FormatException();
          emails.add(GeneratedEmail('${e['tone'] ?? ''}', text));
        }
        final category = '${res['category'] ?? 'general'}';
        return MailResult(category: category, emails: emails);
      }
    } catch (_) {
      // Fall through to the local templates (SM-10).
    }
    final local = localMailTemplates(
        rawText: rawText, mode: mode, length: length, variation: variation, greeting: greeting, senderName: senderName, recipientName: recipientName);
    return MailResult(category: local.category, emails: local.emails, fromFallback: true);
  }

  @override
  Stream<List<MailDraft>> drafts(String uid) => guardStream(_drafts(uid)
      .orderBy('updatedAt', descending: true)
      .snapshots()
      .map((s) => s.docs.map((d) => MailDraft.fromMap(d.id, d.data())).toList()));

  @override
  Future<void> saveDraft(String uid, MailDraft draft) => guard(() async {
        final ref = draft.id.isEmpty ? _drafts(uid).doc() : _drafts(uid).doc(draft.id);
        await ref.set({...draft.toMap(), 'updatedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));
      });

  @override
  Future<void> deleteDraft(String uid, String draftId) => guard(() => _drafts(uid).doc(draftId).delete());
}
