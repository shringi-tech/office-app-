// Demo one-to-one chat. The other participant replies automatically.

import 'dart:async';

import 'package:image_picker/image_picker.dart';

import '../models/models.dart';
import '../repositories/repositories.dart';
import 'demo_misc.dart';
import 'demo_store.dart';

const _replies = [
  'Ha, fair point!',
  'Sounds good to me.',
  'On it. Give me five minutes.',
  'Totally agree.',
  'Let us talk about it over coffee.',
  'Nice! Tell me more.',
  'That made my day.',
  'Sure, I am free after 4.',
];

class DemoChatRepository implements ChatRepository {
  final DemoStore s;
  final DemoMediaRepository media;
  DemoChatRepository(this.s, this.media);

  ChatRec _chat(String chatId, String me) {
    final c = s.chats[chatId];
    if (c == null || !c.participants.contains(me)) throw const AppException('This chat is not available.', code: 'not-found');
    return c;
  }

  @override
  Stream<List<Chat>> chats(String uid) => liveQuery(s.chatTick, () {
        final l = s.chats.values.where((c) => c.participants.contains(uid)).map((c) => c.chat).toList();
        l.sort((a, b) => (b.lastMessageAt ?? DateTime(0)).compareTo(a.lastMessageAt ?? DateTime(0)));
        return l;
      });

  /// The latest [limit] messages, oldest first.
  @override
  Stream<List<ChatMessage>> messages(String chatId, {int limit = 50}) => liveQuery(s.chatTick, () {
        final c = s.chats[chatId];
        final me = s.authUid.value;
        if (c == null || me == null || !c.participants.contains(me)) return const <ChatMessage>[];
        final all = c.messages;
        return List<ChatMessage>.of(all.length > limit ? all.sublist(all.length - limit) : all);
      });

  void _deliver(ChatRec chat, String sender, MessageType type, {String text = '', String imageUrl = ''}) {
    s.addMessage(chat, sender, type, text: text, imageUrl: imageUrl);
    final name = s.profileOf(sender).name;
    final preview = type == MessageType.image ? 'Sent a photo' : text;
    for (final p in chat.participants) {
      s.notify(p, 'message', '$name slid into your messages', preview, data: {'chatId': chat.id, 'userId': sender}, actor: sender);
    }
  }

  void _scheduleReply(ChatRec chat, String me) {
    final other = chat.otherOf(me);
    if (other == me || !s.users.containsKey(other)) return;
    Timer(const Duration(milliseconds: 1500), () {
      if (!s.chats.containsKey(chat.id) || !s.users.containsKey(other)) return;
      // The reply means the other person has read everything so far.
      for (var i = 0; i < chat.messages.length; i++) {
        final m = chat.messages[i];
        if (m.senderId == me && !m.seen) chat.messages[i] = m.copyWith(seen: true);
      }
      chat.unread[other] = 0;
      _deliver(chat, other, MessageType.text, text: _replies[s.rnd.nextInt(_replies.length)]);
    });
  }

  @override
  Future<void> sendText(String chatId, String text, {MessageType type = MessageType.text}) async {
    final me = s.me;
    final chat = _chat(chatId, me);
    final body = text.trim();
    if (body.isEmpty) throw const AppException('Write a message first.', code: 'invalid-argument');
    if (body.length > 2000) throw const AppException('Messages can be up to 2,000 characters.', code: 'invalid-argument');
    if (s.isBlockedBetween(me, chat.otherOf(me))) {
      throw const AppException('You cannot message this user.', code: 'permission-denied');
    }
    await s.lag();
    _deliver(chat, me, type, text: body);
    if (type == MessageType.text || type == MessageType.emoji) _scheduleReply(chat, me);
  }

  @override
  Future<void> sendImage(String chatId, XFile image, {ProgressCallback? onProgress}) async {
    final me = s.me;
    final chat = _chat(chatId, me);
    if (s.isBlockedBetween(me, chat.otherOf(me))) {
      throw const AppException('You cannot message this user.', code: 'permission-denied');
    }
    final r = await media.upload(image, 'chats/$chatId/$me/${image.name}', type: MediaType.image, onProgress: onProgress);
    _deliver(chat, me, MessageType.image, imageUrl: r.url);
    _scheduleReply(chat, me);
  }

  @override
  Future<void> markSeen(String chatId, List<String> messageIds) async {
    final me = s.me;
    final chat = s.chats[chatId];
    if (chat == null || !chat.participants.contains(me)) return;
    final ids = messageIds.toSet();
    for (var i = 0; i < chat.messages.length; i++) {
      final m = chat.messages[i];
      if (ids.contains(m.id) && m.senderId != me && !m.seen) chat.messages[i] = m.copyWith(seen: true);
    }
    chat.unread[me] = 0;
    DemoStore.bump(s.chatTick);
  }
}
