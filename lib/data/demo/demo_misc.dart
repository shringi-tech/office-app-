// Demo media, push, notifications, Smart Mail and calls.

import 'dart:async';

import 'package:image_picker/image_picker.dart';

import '../../core/config/app_config.dart';
import '../mail_templates.dart';
import '../models/models.dart';
import '../repositories/repositories.dart';
import 'demo_seed.dart';
import 'demo_store.dart';

class DemoMediaRepository implements MediaRepository {
  final DemoStore s;
  final ImagePicker _picker = ImagePicker();
  DemoMediaRepository(this.s);

  @override
  Future<XFile?> pickImage({bool camera = false}) async {
    try {
      return await _picker.pickImage(
          source: camera ? ImageSource.camera : ImageSource.gallery, imageQuality: 85, maxWidth: 2048);
    } catch (_) {
      throw const AppException('Could not open the photo picker. Check the app permissions.', code: 'picker');
    }
  }

  @override
  Future<XFile?> pickVideo({bool camera = false}) async {
    try {
      return await _picker.pickVideo(source: camera ? ImageSource.camera : ImageSource.gallery);
    } catch (_) {
      throw const AppException('Could not open the video picker. Check the app permissions.', code: 'picker');
    }
  }

  /// Simulates an upload: reports progress over about 600 ms and returns a
  /// usable URL without sending anything anywhere.
  @override
  Future<UploadResult> upload(XFile file, String path,
      {required MediaType type, ProgressCallback? onProgress, CancelToken? cancel}) async {
    int size = 0;
    try {
      size = await file.length();
    } catch (_) {}
    final limit = type == MediaType.video ? AppConfig.maxVideoBytes : AppConfig.maxImageBytes;
    if (size > limit) {
      throw AppException(type == MediaType.video ? 'Videos must be 100 MB or smaller.' : 'Images must be 10 MB or smaller.',
          code: 'too-large');
    }
    const steps = 6;
    for (var i = 0; i <= steps; i++) {
      if (cancel?.isCancelled ?? false) throw const AppException('Upload cancelled.', code: 'cancelled');
      onProgress?.call(i / steps);
      if (i < steps) await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    final String url;
    if (file.path.startsWith('http')) {
      url = file.path;
    } else if (type == MediaType.video) {
      url = '';
    } else {
      url = 'https://picsum.photos/seed/${s.rnd.nextInt(1 << 30)}/800/600';
    }
    return UploadResult(url, path);
  }

  @override
  Future<void> deleteByPath(String path) async {}
}

class DemoPushService implements PushService {
  @override
  Future<void> start(String uid) async {}

  @override
  Future<void> stop(String uid) async {}

  @override
  Stream<Map<String, String>> get taps => const Stream<Map<String, String>>.empty();
}

class DemoNotificationRepository implements NotificationRepository {
  final DemoStore s;
  DemoNotificationRepository(this.s);

  @override
  Stream<List<AppNotification>> watch(String uid) =>
      liveQuery(s.notifTick, () => List<AppNotification>.of(s.notifications[uid] ?? const []));

  void _edit(String uid, List<AppNotification> Function(List<AppNotification>) f) {
    s.notifications[uid] = f(s.notifications[uid] ?? []);
    DemoStore.bump(s.notifTick);
  }

  @override
  Future<void> markRead(String uid, String id) async {
    _edit(uid, (l) => [for (final n in l) n.id == id ? n.markRead() : n]);
  }

  @override
  Future<void> markAllRead(String uid) async {
    await s.lag();
    _edit(uid, (l) => [for (final n in l) n.read ? n : n.markRead()]);
  }

  @override
  Future<void> delete(String uid, String id) async {
    _edit(uid, (l) => l.where((n) => n.id != id).toList());
  }
}

class DemoMailRepository implements MailRepository {
  final DemoStore s;
  DemoMailRepository(this.s);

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
    s.me;
    if (rawText.trim().isEmpty) throw const AppException('Type a few words about the email first.', code: 'invalid-argument');
    await s.lag(400);
    final r = localMailTemplates(
      rawText: rawText,
      mode: mode,
      length: length,
      variation: variation,
      greeting: greeting,
      senderName: senderName,
      recipientName: recipientName,
    );
    return MailResult(category: r.category, emails: r.emails, fromFallback: false);
  }

  @override
  Stream<List<MailDraft>> drafts(String uid) => liveQuery(s.draftsTick, () {
        final l = List<MailDraft>.of(s.drafts[uid] ?? const []);
        l.sort((a, b) => (b.updatedAt ?? DateTime(0)).compareTo(a.updatedAt ?? DateTime(0)));
        return l;
      });

  @override
  Future<void> saveDraft(String uid, MailDraft draft) async {
    await s.lag();
    final id = draft.id.isEmpty ? s.newId('d') : draft.id;
    final saved = MailDraft(
      id: id,
      originalText: draft.originalText,
      refinedText: draft.refinedText,
      tone: draft.tone,
      category: draft.category,
      updatedAt: DateTime.now(),
    );
    final list = s.drafts.putIfAbsent(uid, () => []);
    list.removeWhere((d) => d.id == id);
    list.insert(0, saved);
    DemoStore.bump(s.draftsTick);
  }

  @override
  Future<void> deleteDraft(String uid, String draftId) async {
    s.drafts[uid]?.removeWhere((d) => d.id == draftId);
    DemoStore.bump(s.draftsTick);
  }
}

class DemoCallRepository implements CallRepository {
  final DemoStore s;
  DemoCallRepository(this.s);

  static const _ringTimeout = Duration(seconds: 45);

  void _setStatus(String id, CallStatus status) {
    final c = s.calls[id];
    if (c == null) return;
    s.calls[id] = c.withStatus(status);
    DemoStore.bump(s.callsTick);
  }

  void _armMissedTimer(String id) {
    Timer(_ringTimeout, () {
      final c = s.calls[id];
      if (c == null || c.status != CallStatus.ringing) return;
      _setStatus(id, CallStatus.missed);
      s.notify(c.calleeId, 'missed_call', 'Missed call from ${c.callerName}', 'Tap to call back.',
          data: {'callId': id, 'chatId': c.chatId, 'userId': c.callerId});
    });
  }

  CallSession _create(PublicProfile caller, String calleeId, String chatId, bool isVideo) {
    final id = s.newId('call');
    final call = CallSession(
      id: id,
      callerId: caller.uid,
      callerName: caller.name,
      callerAvatar: caller.profilePicUrl,
      calleeId: calleeId,
      chatId: chatId,
      channel: id,
      isVideo: isVideo,
      createdAt: DateTime.now(),
    );
    s.calls[id] = call;
    DemoStore.bump(s.callsTick);
    s.notify(calleeId, 'call', '${caller.name} is calling you', isVideo ? 'Incoming video call' : 'Incoming voice call',
        data: {'callId': id, 'chatId': chatId, 'userId': caller.uid});
    _armMissedTimer(id);
    return call;
  }

  @override
  Future<CallSession> startCall(
      {required PublicProfile me, required String calleeId, required String chatId, required bool isVideo}) async {
    final uid = s.me;
    if (calleeId == uid) throw const AppException('You cannot call yourself.', code: 'invalid-argument');
    if (!s.profiles.containsKey(calleeId)) throw const AppException('This user is no longer available.', code: 'not-found');
    if (s.isBlockedBetween(uid, calleeId)) throw const AppException('You cannot call this user.', code: 'permission-denied');
    await s.lag();
    final call = _create(s.profileOf(uid), calleeId, chatId, isVideo);
    Timer(const Duration(seconds: 2), () {
      if (s.calls[call.id]?.status == CallStatus.ringing) _setStatus(call.id, CallStatus.accepted);
    });
    return call;
  }

  @override
  Stream<CallSession?> watchCall(String callId) => liveQuery(s.callsTick, () => s.calls[callId]);

  @override
  Stream<List<CallSession>> incoming(String uid) {
    final base = liveQuery(s.callsTick, () {
      final l = s.calls.values.where((c) => c.calleeId == uid && c.status == CallStatus.ringing).toList();
      l.sort((a, b) => (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));
      return l;
    });
    return Stream<List<CallSession>>.multi((c) {
      if (uid == uidAlex && !s.incomingCallSimulated) {
        s.incomingCallSimulated = true;
        Timer(const Duration(seconds: 20), () {
          if (s.authUid.value != uidAlex || !s.profiles.containsKey(uidSarah)) return;
          _create(s.profileOf(uidSarah), uidAlex, chatIdFor(uidAlex, uidSarah), false);
        });
      }
      final sub = base.listen(c.add, onError: c.addError);
      c.onCancel = sub.cancel;
    }, isBroadcast: true);
  }

  @override
  Future<void> setStatus(String callId, CallStatus status) async {
    final uid = s.me;
    final c = s.calls[callId];
    if (c == null) throw const AppException('This call has ended.', code: 'not-found');
    if (c.callerId != uid && c.calleeId != uid) throw const AppException('You are not part of this call.', code: 'permission-denied');
    _setStatus(callId, status);
  }

  @override
  Future<CallToken> token(String callId) async {
    s.me;
    await s.lag();
    final c = s.calls[callId];
    if (c == null) throw const AppException('This call has ended.', code: 'not-found');
    return CallToken(appId: '', token: '', channel: c.channel, uid: 0);
  }
}
