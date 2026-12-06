// Demo friends and feed.

import 'package:image_picker/image_picker.dart';

import '../../core/config/app_config.dart';
import '../models/models.dart';
import '../repositories/repositories.dart';
import 'demo_misc.dart';
import 'demo_store.dart';

class DemoSocialRepository implements SocialRepository {
  final DemoStore s;
  DemoSocialRepository(this.s);

  @override
  Stream<List<FriendRequest>> incomingRequests(String uid) => liveQuery(s.socialTick, () {
        final l = s.friendRequests.values
            .where((r) => r.to == uid && r.status == RequestStatus.pending && !s.isBlockedBetween(uid, r.from))
            .toList();
        l.sort((a, b) => (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));
        return l;
      });

  Relation _relation(String me, String other) {
    if (me == other) return Relation.self;
    if (s.users[me]?.blockedUsers.contains(other) ?? false) return Relation.blocked;
    if (s.users[me]?.friends.contains(other) ?? false) return Relation.friends;
    if (s.friendRequests['${me}_$other']?.status == RequestStatus.pending) return Relation.requestSent;
    if (s.friendRequests['${other}_$me']?.status == RequestStatus.pending) return Relation.requestReceived;
    return Relation.none;
  }

  @override
  Future<Relation> relationTo(String me, String other) async {
    await s.lag();
    return _relation(me, other);
  }

  @override
  Future<void> sendRequest(String toUid) async {
    final me = s.me;
    await s.lag();
    if (toUid == me) throw const AppException('You cannot send a friend request to yourself.', code: 'invalid-argument');
    if (!s.profiles.containsKey(toUid)) throw const AppException('This user is no longer available.', code: 'not-found');
    if (s.isBlockedBetween(me, toUid)) throw const AppException('You cannot send a request to this user.', code: 'permission-denied');
    switch (_relation(me, toUid)) {
      case Relation.friends:
        throw const AppException('You are already friends.', code: 'already-exists');
      case Relation.requestSent:
        throw const AppException('Request already sent.', code: 'already-exists');
      case Relation.requestReceived:
        throw const AppException('They have already sent you a request. Accept it from your requests.', code: 'already-exists');
      default:
        break;
    }
    final id = '${me}_$toUid';
    final p = s.profileOf(me);
    s.friendRequests[id] = FriendRequest(
        id: id, from: me, to: toUid, fromName: p.name, fromAvatar: p.profilePicUrl, createdAt: DateTime.now());
    DemoStore.bump(s.socialTick);
    s.notify(toUid, 'friend_request', 'Someone wants to connect', '${p.name} sent you a friend request.',
        data: {'requestId': id, 'userId': me}, actor: me);
  }

  @override
  Future<void> respond(String requestId, bool accept) async {
    final me = s.me;
    await s.lag();
    final r = s.friendRequests[requestId];
    if (r == null || r.to != me) throw const AppException('This request no longer exists.', code: 'not-found');
    if (r.status != RequestStatus.pending) throw const AppException('This request has already been answered.', code: 'failed-precondition');
    s.friendRequests[requestId] = FriendRequest(
      id: r.id,
      from: r.from,
      to: r.to,
      fromName: r.fromName,
      fromAvatar: r.fromAvatar,
      status: accept ? RequestStatus.accepted : RequestStatus.declined,
      createdAt: r.createdAt,
    );
    if (accept) {
      for (final (a, b) in [(me, r.from), (r.from, me)]) {
        if (!(s.users[a]?.friends.contains(b) ?? true)) {
          s.updateUser(a, (u) => u.copyWith(friends: [...u.friends, b]));
          s.updateProfile(a, (p) => p.copyWith(friendCount: p.friendCount + 1));
        }
      }
      final chat = s.ensureChat(me, r.from);
      s.addMessage(chat, me, MessageType.system, text: 'You are now friends. Say hello.');
      final name = s.profileOf(me).name;
      s.notify(r.from, 'friend_accept', '$name accepted your request', 'You can now chat with $name.',
          data: {'userId': me, 'chatId': chat.id}, actor: me);
    }
    DemoStore.bump(s.socialTick);
  }

  void _unfriend(String a, String b) {
    for (final (x, y) in [(a, b), (b, a)]) {
      if (s.users[x]?.friends.contains(y) ?? false) {
        s.updateUser(x, (u) => u.copyWith(friends: u.friends.where((f) => f != y).toList()));
        s.updateProfile(x, (p) => p.copyWith(friendCount: (p.friendCount - 1).clamp(0, 1 << 30)));
      }
    }
    s.friendRequests.remove('${a}_$b');
    s.friendRequests.remove('${b}_$a');
    DemoStore.bump(s.socialTick);
  }

  @override
  Future<void> removeFriend(String uid) async {
    final me = s.me;
    await s.lag();
    _unfriend(me, uid);
  }

  @override
  Future<void> blockUser(String uid) async {
    final me = s.me;
    if (uid == me) throw const AppException('You cannot block yourself.', code: 'invalid-argument');
    await s.lag();
    _unfriend(me, uid);
    s.updateUser(me, (u) => u.blockedUsers.contains(uid) ? u : u.copyWith(blockedUsers: [...u.blockedUsers, uid]));
    DemoStore.bump(s.feedTick);
  }
}

class DemoFeedRepository implements FeedRepository {
  final DemoStore s;
  final DemoMediaRepository media;
  DemoFeedRepository(this.s, this.media);

  Paged<Post> _page(List<Post> all, Object? cursor) {
    final start = cursor is int ? cursor : 0;
    final end = (start + AppConfig.feedPageSize).clamp(0, all.length);
    final items = start >= all.length ? <Post>[] : all.sublist(start, end);
    return Paged(items, cursor: end, hasMore: end < all.length);
  }

  Iterable<PostRec> _visible(String me) =>
      s.posts.where((r) => !r.hidden && !s.isBlockedBetween(me, r.post.authorId));

  PostRec _rec(String postId) {
    for (final r in s.posts) {
      if (r.post.id == postId) return r;
    }
    throw const AppException('This post is no longer available.', code: 'not-found');
  }

  @override
  Future<Paged<Post>> fetchFeed({Object? cursor}) async {
    final me = s.me;
    await s.lag();
    return _page(_visible(me).map((r) => r.view(me)).toList(), cursor);
  }

  @override
  Future<Paged<Post>> fetchUserPosts(String uid, {Object? cursor}) async {
    final me = s.me;
    await s.lag();
    return _page(_visible(me).where((r) => r.post.authorId == uid).map((r) => r.view(me)).toList(), cursor);
  }

  @override
  Future<List<Post>> likedPosts(String uid) async {
    final me = s.me;
    await s.lag();
    final l = _visible(me).where((r) => r.likes.containsKey(uid)).toList();
    l.sort((a, b) => b.likes[uid]!.compareTo(a.likes[uid]!));
    return l.map((r) => r.view(me)).toList();
  }

  @override
  Future<List<Post>> commentedPosts(String uid) async {
    final me = s.me;
    await s.lag();
    DateTime? last(PostRec r) {
      DateTime? t;
      for (final c in r.comments) {
        if (c.authorId == uid && (t == null || (c.createdAt?.isAfter(t) ?? false))) t = c.createdAt;
      }
      return t;
    }

    final l = _visible(me).where((r) => r.comments.any((c) => c.authorId == uid)).toList();
    l.sort((a, b) => (last(b) ?? DateTime(0)).compareTo(last(a) ?? DateTime(0)));
    return l.map((r) => r.view(me)).toList();
  }

  @override
  Future<Post?> getPost(String postId) async {
    final me = s.me;
    await s.lag();
    for (final r in _visible(me)) {
      if (r.post.id == postId) return r.view(me);
    }
    return null;
  }

  @override
  Future<Post> createPost({
    required String text,
    XFile? media,
    MediaType mediaType = MediaType.none,
    ProgressCallback? onProgress,
    CancelToken? cancel,
  }) async {
    final me = s.me;
    final body = text.trim();
    if (body.isEmpty && media == null) throw const AppException('Write something or add a photo or video.', code: 'invalid-argument');
    if (body.length > 2000) throw const AppException('Posts can be up to 2,000 characters.', code: 'invalid-argument');
    final id = s.newId('p');
    var url = '';
    var path = '';
    var type = MediaType.none;
    if (media != null && mediaType != MediaType.none) {
      final r = await this.media.upload(media, 'posts/$me/$id/${media.name}', type: mediaType, onProgress: onProgress, cancel: cancel);
      url = r.url;
      path = r.path;
      type = mediaType;
    } else {
      await s.lag();
    }
    if (cancel?.isCancelled ?? false) throw const AppException('Upload cancelled.', code: 'cancelled');
    final p = s.profileOf(me);
    final rec = PostRec(Post(
      id: id,
      authorId: me,
      authorName: p.name,
      authorAvatar: p.profilePicUrl,
      authorRole: p.role.name,
      authorOrg: p.organization,
      text: body,
      mediaType: type,
      mediaUrl: url,
      mediaPath: path,
      createdAt: DateTime.now(),
    ));
    s.posts.insert(0, rec);
    s.updateProfile(me, (pr) => pr.copyWith(postCount: pr.postCount + 1));
    DemoStore.bump(s.feedTick);
    return rec.view(me);
  }

  @override
  Future<void> deletePost(Post post) async {
    final me = s.me;
    final r = _rec(post.id);
    if (r.post.authorId != me) throw const AppException('You can only delete your own posts.', code: 'permission-denied');
    await s.lag();
    s.posts.remove(r);
    s.updateProfile(me, (pr) => pr.copyWith(postCount: (pr.postCount - 1).clamp(0, 1 << 30)));
    DemoStore.bump(s.feedTick);
  }

  @override
  Future<void> setLike(String postId, bool liked) async {
    final me = s.me;
    final r = _rec(postId);
    await s.lag();
    if (liked == r.likes.containsKey(me)) return;
    if (liked) {
      r.likes[me] = DateTime.now();
      s.notify(r.post.authorId, 'like', 'Someone liked your post', '${s.profileOf(me).name} liked your post.',
          data: {'postId': postId, 'userId': me}, actor: me);
    } else {
      r.likes.remove(me);
    }
    DemoStore.bump(s.feedTick);
  }

  @override
  Stream<List<Comment>> watchComments(String postId) => liveQuery(s.feedTick, () {
        for (final r in s.posts) {
          if (r.post.id == postId) return List<Comment>.of(r.comments);
        }
        return const <Comment>[];
      });

  @override
  Future<void> addComment(String postId, String text) async {
    final me = s.me;
    final body = text.trim();
    if (body.isEmpty) throw const AppException('Write a comment first.', code: 'invalid-argument');
    if (body.length > 500) throw const AppException('Comments can be up to 500 characters.', code: 'invalid-argument');
    final r = _rec(postId);
    await s.lag();
    final p = s.profileOf(me);
    r.comments.add(Comment(
        id: s.newId('c'), authorId: me, authorName: p.name, authorAvatar: p.profilePicUrl, text: body, createdAt: DateTime.now()));
    DemoStore.bump(s.feedTick);
    s.notify(r.post.authorId, 'comment', 'New comment on your post', '${p.name}: $body',
        data: {'postId': postId, 'userId': me}, actor: me);
  }

  @override
  Future<void> deleteComment(String postId, String commentId) async {
    final me = s.me;
    final r = _rec(postId);
    final i = r.comments.indexWhere((c) => c.id == commentId);
    if (i < 0) return;
    if (r.comments[i].authorId != me && r.post.authorId != me) {
      throw const AppException('You can only delete your own comments.', code: 'permission-denied');
    }
    await s.lag();
    r.comments.removeAt(i);
    DemoStore.bump(s.feedTick);
  }

  @override
  Future<void> report(String postId, String reason) async {
    final me = s.me;
    final r = _rec(postId);
    await s.lag();
    if (!r.reporters.add(me)) throw const AppException('You have already reported this post.', code: 'already-exists');
    if (r.reporters.length >= 5) r.hidden = true;
    DemoStore.bump(s.feedTick);
  }
}
