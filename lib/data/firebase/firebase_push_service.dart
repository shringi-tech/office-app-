import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';

import '../repositories/repositories.dart';
import 'firebase_common.dart';

/// FCM registration and notification taps (NT-02). Not supported on Windows
/// or Linux, where it does nothing.
class FirebasePushService implements PushService {
  final ProfileRepository profiles;
  FirebasePushService(this.profiles);

  final List<Map<String, String>> _pending = [];
  late final StreamController<Map<String, String>> _taps =
      StreamController<Map<String, String>>.broadcast(onListen: _flush);

  final List<StreamSubscription<dynamic>> _subs = [];
  String? _token;
  String? _uid;
  bool _initialHandled = false;

  @override
  Stream<Map<String, String>> get taps => _taps.stream;

  void _flush() {
    for (final m in List.of(_pending)) {
      _taps.add(m);
    }
    _pending.clear();
  }

  void _emit(RemoteMessage msg) {
    final data = msg.data.map((k, v) => MapEntry(k, '$v'));
    if (_taps.hasListener) {
      _taps.add(data);
    } else {
      _pending.add(data);
    }
  }

  @override
  Future<void> start(String uid) async {
    if (isDesktopUnsupported) return;
    if (_uid == uid && _subs.isNotEmpty) return;
    await _cancelSubs();
    _uid = uid;
    try {
      final fm = FirebaseMessaging.instance;
      final settings = await fm.requestPermission();
      final allowed = settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;

      _subs.add(FirebaseMessaging.onMessageOpenedApp.listen(_emit, onError: (_) {}));
      if (!_initialHandled) {
        _initialHandled = true;
        final initial = await fm.getInitialMessage();
        if (initial != null) _emit(initial);
      }
      if (!allowed) return;

      final token = await fm.getToken();
      if (token != null && token.isNotEmpty) {
        _token = token;
        await profiles.addPushToken(uid, token);
      }
      _subs.add(fm.onTokenRefresh.listen((t) async {
        try {
          final old = _token;
          _token = t;
          if (old != null && old != t) await profiles.removePushToken(uid, old);
          await profiles.addPushToken(uid, t);
        } catch (_) {}
      }, onError: (_) {}));
    } catch (_) {
      // Push is optional; the in-app notification list still works.
    }
  }

  Future<void> _cancelSubs() async {
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
  }

  @override
  Future<void> stop(String uid) async {
    await _cancelSubs();
    _uid = null;
    if (isDesktopUnsupported) return;
    final token = _token;
    _token = null;
    try {
      if (token != null) await profiles.removePushToken(uid, token);
    } catch (_) {}
    try {
      await FirebaseMessaging.instance.deleteToken();
    } catch (_) {}
  }
}
