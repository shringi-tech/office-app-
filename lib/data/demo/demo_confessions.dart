// Demo anonymous confessions. The owner of each confession is kept inside the
// store and never appears on a Confession or Comment object.

import '../../core/config/app_config.dart';
import '../models/models.dart';
import '../repositories/repositories.dart';
import 'demo_store.dart';

final _blocked = RegExp(r'\b(kill|hate|trash|scam|leak|stupid\s+manager)\b', caseSensitive: false);

void _moderate(String text) {
  if (_blocked.hasMatch(text)) {
    throw const AppException('Please rephrase this. It contains words that are not allowed here.', code: 'moderation');
  }
}

const _avatarSeeds = ['owl', 'fox', 'cat', 'panda', 'otter', 'koala', 'tiger', 'whale', 'heron', 'lynx'];

class DemoConfessionRepository implements ConfessionRepository {
  final DemoStore s;
  DemoConfessionRepository(this.s);

  ConfessionRec _rec(String id) {
    for (final c in s.confessions) {
      if (c.id == id && !c.hidden) return c;
    }
    throw const AppException('This confession is no longer available.', code: 'not-found');
  }

  @override
  Future<Paged<Confession>> fetch({Object? cursor}) async {
    final me = s.me;
    await s.lag();
    final blocked = s.users[me]?.blockedPosterKeys ?? const <String>[];
    final all = s.confessions
        .where((c) => !c.hidden && !blocked.contains(DemoStore.posterKeyOf(c.ownerUid)))
        .map((c) => c.view(me))
        .toList();
    final start = cursor is int ? cursor : 0;
    final end = (start + AppConfig.feedPageSize).clamp(0, all.length);
    return Paged(start >= all.length ? <Confession>[] : all.sublist(start, end), cursor: end, hasMore: end < all.length);
  }

  @override
  Future<String> create(String text, {required bool savedToActivity}) async {
    final me = s.me;
    final body = text.trim();
    if (body.isEmpty) throw const AppException('Write your confession first.', code: 'invalid-argument');
    if (body.length > 1000) throw const AppException('Confessions can be up to 1,000 characters.', code: 'invalid-argument');
    _moderate(body);
    await s.lag();
    final rec = ConfessionRec(
      id: s.newId('cf'),
      text: body,
      avatarSeed: _avatarSeeds[s.rnd.nextInt(_avatarSeeds.length)],
      ownerUid: me,
      savedToActivity: savedToActivity,
      createdAt: DateTime.now(),
    );
    s.confessions.insert(0, rec);
    if (savedToActivity) {
      s.savedConfessions.putIfAbsent(me, () => []).insert(0, SavedConfession(id: rec.id, text: body, createdAt: rec.createdAt));
    }
    DemoStore.bump(s.confTick);
    return rec.id;
  }

  @override
  Future<void> delete(String id) async {
    final me = s.me;
    final rec = s.confessions.where((c) => c.id == id).firstOrNull;
    if (rec == null) throw const AppException('This confession is no longer available.', code: 'not-found');
    if (rec.ownerUid != me) throw const AppException('You can only delete your own confessions.', code: 'permission-denied');
    await s.lag();
    s.confessions.remove(rec);
    s.savedConfessions[me]?.removeWhere((c) => c.id == id);
    DemoStore.bump(s.confTick);
  }

  @override
  Future<void> react(String id, String? type) async {
    final me = s.me;
    if (type != null && !reactionLabels.containsKey(type)) throw const AppException('Unknown reaction.', code: 'invalid-argument');
    final rec = _rec(id);
    await s.lag();
    if (type == null) {
      rec.reactionsBy.remove(me);
    } else {
      rec.reactionsBy[me] = type;
    }
    DemoStore.bump(s.confTick);
  }

  @override
  Stream<List<Comment>> comments(String id) => liveQuery(s.confTick, () {
        final rec = s.confessions.where((c) => c.id == id).firstOrNull;
        return rec == null ? const <Comment>[] : List<Comment>.of(rec.comments);
      });

  @override
  Future<void> addComment(String id, String text) async {
    final me = s.me;
    final body = text.trim();
    if (body.isEmpty) throw const AppException('Write a comment first.', code: 'invalid-argument');
    if (body.length > 500) throw const AppException('Comments can be up to 500 characters.', code: 'invalid-argument');
    _moderate(body);
    final rec = _rec(id);
    await s.lag();
    final name = DemoStore.pseudonymFor(me, id);
    rec.comments.add(Comment(
      id: s.newId('cc'),
      authorId: '',
      authorName: name,
      authorAvatar: '',
      text: body,
      createdAt: DateTime.now(),
    ));
    DemoStore.bump(s.confTick);
  }

  @override
  Future<void> report(String id, String reason) async {
    final me = s.me;
    final rec = _rec(id);
    await s.lag();
    if (!rec.reporters.add(me)) throw const AppException('You have already reported this confession.', code: 'already-exists');
    if (rec.reporters.length >= 5) rec.hidden = true;
    DemoStore.bump(s.confTick);
  }

  @override
  Future<void> blockPoster(String id) async {
    final me = s.me;
    final rec = _rec(id);
    if (rec.ownerUid == me) throw const AppException('You cannot block yourself.', code: 'invalid-argument');
    await s.lag();
    final key = DemoStore.posterKeyOf(rec.ownerUid);
    s.updateUser(me, (u) => u.blockedPosterKeys.contains(key) ? u : u.copyWith(blockedPosterKeys: [...u.blockedPosterKeys, key]));
    DemoStore.bump(s.confTick);
  }

  @override
  Future<String> myPosterKey() async {
    final me = s.me;
    await s.lag();
    return DemoStore.posterKeyOf(me);
  }

  @override
  Stream<List<SavedConfession>> saved(String uid) =>
      liveQuery(s.confTick, () => List<SavedConfession>.of(s.savedConfessions[uid] ?? const <SavedConfession>[]));

  @override
  Future<void> deleteSaved(String uid, String id) async {
    await s.lag();
    s.savedConfessions[uid]?.removeWhere((c) => c.id == id);
    DemoStore.bump(s.confTick);
  }
}
