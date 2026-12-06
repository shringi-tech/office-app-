// In-memory database for demo mode. Every collection lives here so the demo
// repositories share one consistent state, and every stream replays its
// latest value to new listeners.

import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/models.dart';
import '../repositories/repositories.dart';

/// A value with change notification. [stream] replays the current value to
/// every new listener and then forwards later changes.
class Live<T> {
  T _value;
  final StreamController<T> _ctrl = StreamController<T>.broadcast();

  Live(this._value);

  T get value => _value;

  set value(T v) {
    _value = v;
    _ctrl.add(v);
  }

  /// Re-emits the current value, after mutating it in place.
  void touch() => _ctrl.add(_value);

  Stream<T> get stream => Stream<T>.multi((c) {
        c.add(_value);
        final s = _ctrl.stream.listen(c.add, onError: c.addError);
        c.onCancel = s.cancel;
      }, isBroadcast: true);
}

/// Stream of a query result recomputed whenever [tick] changes. Equal
/// consecutive results are dropped.
Stream<R> liveQuery<R>(Live<int> tick, R Function() query) =>
    tick.stream.map((_) => query()).distinct(_sameResult);

bool _sameResult(Object? a, Object? b) {
  if (a is List && b is List) return listEquals(a, b);
  return a == b;
}

/// 32-bit FNV-1a over UTF-16 code units; deterministic across runs.
int fnv1a(String s) {
  var h = 0x811c9dc5;
  for (final c in s.codeUnits) {
    h ^= c;
    h = (h * 0x01000193) & 0xffffffff;
  }
  return h;
}

class PostRec {
  Post post; // likedByMe is always false here
  final Map<String, DateTime> likes = {};
  int likeBase; // likes from accounts outside the demo
  final List<Comment> comments = [];
  final Set<String> reporters = {};
  bool hidden = false;
  PostRec(this.post, {this.likeBase = 0});

  Post view(String? me) => post.copyWith(
        likeCount: likeBase + likes.length,
        commentCount: comments.length,
        likedByMe: me != null && likes.containsKey(me),
      );
}

class PollRec {
  Poll poll; // myVote is always null here
  final Map<String, int> votes = {};
  PollRec(this.poll);
}

class GroupRec {
  final String id;
  String name;
  String type;
  String ownerId;
  bool isOpen;
  bool membersCanPost;
  final DateTime createdAt;
  final Map<String, GroupMember> members = {};
  final Map<String, JoinRequest> requests = {};
  final List<Announcement> announcements = [];
  final List<PollRec> polls = [];

  GroupRec({
    required this.id,
    required this.name,
    required this.type,
    required this.ownerId,
    required this.isOpen,
    this.membersCanPost = false,
    required this.createdAt,
  });

  Group get group => Group(
        id: id,
        name: name,
        type: type,
        ownerId: ownerId,
        isOpen: isOpen,
        membersCanPost: membersCanPost,
        memberCount: members.length,
        createdAt: createdAt,
      );

  GroupRole? roleOf(String uid) => members[uid]?.role;
  bool isAdmin(String uid) => roleOf(uid) == GroupRole.owner || roleOf(uid) == GroupRole.admin;
}

class ConfessionRec {
  final String id;
  final String text;
  final String avatarSeed;
  final String ownerUid; // never leaves the store
  final bool savedToActivity;
  final DateTime createdAt;
  final Map<String, int> reactionBase;
  final Map<String, String> reactionsBy = {};
  final List<Comment> comments = [];
  final Set<String> reporters = {};
  bool hidden = false;

  ConfessionRec({
    required this.id,
    required this.text,
    required this.avatarSeed,
    required this.ownerUid,
    required this.savedToActivity,
    required this.createdAt,
    Map<String, int>? reactionBase,
  }) : reactionBase = reactionBase ?? {};

  Confession view(String? me) {
    final r = <String, int>{for (final k in reactionLabels.keys) k: reactionBase[k] ?? 0};
    for (final t in reactionsBy.values) {
      r[t] = (r[t] ?? 0) + 1;
    }
    return Confession(
      id: id,
      text: text,
      avatarSeed: avatarSeed,
      posterKey: DemoStore.posterKeyOf(ownerUid),
      reactions: r,
      commentCount: comments.length,
      createdAt: createdAt,
      myReaction: me == null ? null : reactionsBy[me],
    );
  }
}

class ChatRec {
  final String id;
  final List<String> participants;
  String lastMessage = '';
  DateTime? lastMessageAt;
  String lastSenderId = '';
  final Map<String, int> unread = {};
  final List<ChatMessage> messages = [];
  ChatRec(this.id, this.participants);

  String otherOf(String me) => participants.firstWhere((p) => p != me, orElse: () => me);

  Chat get chat => Chat(
        id: id,
        participants: participants,
        lastMessage: lastMessage,
        lastMessageAt: lastMessageAt,
        lastSenderId: lastSenderId,
        unread: Map.of(unread),
      );
}

/// The whole demo database.
class DemoStore {
  final Random rnd = Random();
  int _seq = 0;

  // Auth
  final Live<String?> authUid = Live<String?>(null);
  bool googleUser = false;
  final Map<String, String> passwords = {}; // email lower -> password
  final Map<String, String> emailCodes = {}; // uid -> code

  // Collections
  final Map<String, AppUser> users = {};
  final Map<String, PublicProfile> profiles = {};
  final Map<String, FriendRequest> friendRequests = {};
  final List<PostRec> posts = []; // newest first
  final Map<String, GroupRec> groups = {};
  final Map<String, Map<String, GroupInvite>> invites = {}; // uid -> groupId -> invite
  final List<ConfessionRec> confessions = []; // newest first
  final Map<String, List<SavedConfession>> savedConfessions = {};
  final Map<String, ChatRec> chats = {};
  final Map<String, List<AppNotification>> notifications = {};
  final Map<String, List<MailDraft>> drafts = {};
  final Map<String, CallSession> calls = {};

  // Change tickers, one per area.
  final Live<int> usersTick = Live(0);
  final Live<int> socialTick = Live(0);
  final Live<int> feedTick = Live(0);
  final Live<int> groupsTick = Live(0);
  final Live<int> confTick = Live(0);
  final Live<int> chatTick = Live(0);
  final Live<int> notifTick = Live(0);
  final Live<int> draftsTick = Live(0);
  final Live<int> callsTick = Live(0);

  bool incomingCallSimulated = false;

  static void bump(Live<int> t) => t.value = t.value + 1;

  String newId(String prefix) {
    _seq++;
    return '${prefix}_${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}$_seq';
  }

  /// Artificial latency of 150 to 400 ms so loading states are visible.
  Future<void> lag([int extraMs = 0]) => Future<void>.delayed(Duration(milliseconds: 150 + rnd.nextInt(251) + extraMs));

  String get me {
    final uid = authUid.value;
    if (uid == null) throw const AppException('Please sign in again.', code: 'unauthenticated');
    return uid;
  }

  PublicProfile profileOf(String uid) =>
      profiles[uid] ?? PublicProfile(uid: uid, name: 'Former member', username: '@former');

  static String posterKeyOf(String uid) => 'pk_${fnv1a('poster:$uid').toRadixString(16).padLeft(8, '0')}';

  static String pseudonymFor(String uid, String confessionId) =>
      'Anonymous #${1000 + fnv1a('$uid:$confessionId') % 9000}';

  void updateUser(String uid, AppUser Function(AppUser u) f) {
    final u = users[uid];
    if (u == null) return;
    users[uid] = f(u);
    bump(usersTick);
  }

  void updateProfile(String uid, PublicProfile Function(PublicProfile p) f) {
    final p = profiles[uid];
    if (p == null) return;
    profiles[uid] = f(p);
    bump(usersTick);
  }

  bool isBlockedBetween(String a, String b) =>
      (users[a]?.blockedUsers.contains(b) ?? false) || (users[b]?.blockedUsers.contains(a) ?? false);

  /// Adds an in-app notification for [uid]. Self notifications are skipped.
  void notify(String uid, String type, String title, String body, {Map<String, String> data = const {}, String? actor}) {
    if (actor != null && actor == uid) return;
    if (!users.containsKey(uid)) return;
    final list = notifications.putIfAbsent(uid, () => []);
    list.insert(
      0,
      AppNotification(id: newId('n'), type: type, title: title, body: body, data: data, createdAt: DateTime.now()),
    );
    bump(notifTick);
  }

  /// Creates the chat for two users if missing.
  ChatRec ensureChat(String a, String b) {
    final id = chatIdFor(a, b);
    return chats.putIfAbsent(id, () {
      final ids = [a, b]..sort();
      final c = ChatRec(id, ids);
      c.unread[a] = 0;
      c.unread[b] = 0;
      return c;
    });
  }

  /// Appends a message and updates the chat summary and unread counter.
  ChatMessage addMessage(ChatRec chat, String senderId, MessageType type, {String text = '', String imageUrl = '', DateTime? at}) {
    final now = at ?? DateTime.now();
    final m = ChatMessage(id: newId('m'), senderId: senderId, type: type, text: text, imageUrl: imageUrl, createdAt: now);
    chat.messages.add(m);
    chat.lastMessage = switch (type) {
      MessageType.image => 'Photo',
      _ => text,
    };
    chat.lastMessageAt = now;
    chat.lastSenderId = senderId;
    if (type != MessageType.system) {
      for (final p in chat.participants) {
        if (p != senderId) chat.unread[p] = (chat.unread[p] ?? 0) + 1;
      }
    }
    bump(chatTick);
    return m;
  }
}
