import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/config/app_config.dart';
import '../models/models.dart';
import '../repositories/repositories.dart';
import 'firebase_common.dart';
import 'firebase_media_repository.dart';
import 'firebase_profile_repository.dart';

/// Posts, likes, comments and reports (FD-01 to FD-10).
class FirebaseFeedRepository implements FeedRepository {
  final FirebaseProfileRepository profiles;
  final MediaRepository media;
  FirebaseFeedRepository({required this.profiles, required this.media});

  FirebaseFirestore get _db => FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _posts => _db.collection('posts');

  Future<List<Post>> _withLikes(List<DocumentSnapshot<Map<String, dynamic>>> docs) async {
    final uid = requireUid();
    final liked = await Future.wait(docs.map((d) async {
      try {
        return (await d.reference.collection('likes').doc(uid).get()).exists;
      } catch (_) {
        return false;
      }
    }));
    return [
      for (var i = 0; i < docs.length; i++)
        if (docs[i].data() != null) Post.fromMap(docs[i].id, docs[i].data()!, likedByMe: liked[i]),
    ];
  }

  Future<Paged<Post>> _page(Query<Map<String, dynamic>> q, Object? cursor) => guard(() async {
        var query = q.orderBy('createdAt', descending: true).limit(AppConfig.feedPageSize);
        if (cursor is DocumentSnapshot) query = query.startAfterDocument(cursor);
        final snap = await query.get();
        final items = await _withLikes(snap.docs);
        return Paged(items,
            cursor: snap.docs.isEmpty ? cursor : snap.docs.last, hasMore: snap.docs.length == AppConfig.feedPageSize);
      });

  @override
  Future<Paged<Post>> fetchFeed({Object? cursor}) => _page(_posts.where('hidden', isEqualTo: false), cursor);

  @override
  Future<Paged<Post>> fetchUserPosts(String uid, {Object? cursor}) =>
      _page(_posts.where('authorId', isEqualTo: uid).where('hidden', isEqualTo: false), cursor);

  /// Loads the parent posts of liked or commented sub-documents, newest first.
  Future<List<Post>> _parents(QuerySnapshot<Map<String, dynamic>> snap) async {
    final seen = <String>{};
    final refs = <DocumentReference<Map<String, dynamic>>>[];
    for (final d in snap.docs) {
      final parent = d.reference.parent.parent;
      if (parent != null && seen.add(parent.id)) refs.add(parent);
    }
    final docs = await Future.wait(refs.map((r) async {
      try {
        return await r.get();
      } catch (_) {
        return null; // Hidden or deleted posts are skipped.
      }
    }));
    final present = [
      for (final d in docs)
        if (d != null && d.exists && d.data()?['hidden'] != true) d,
    ];
    return _withLikes(present);
  }

  @override
  Future<List<Post>> likedPosts(String uid) => guard(() async {
        final snap = await _db
            .collectionGroup('likes')
            .where('uid', isEqualTo: uid)
            .orderBy('createdAt', descending: true)
            .limit(50)
            .get();
        return _parents(snap);
      });

  @override
  Future<List<Post>> commentedPosts(String uid) => guard(() async {
        final snap = await _db
            .collectionGroup('comments')
            .where('authorId', isEqualTo: uid)
            .orderBy('createdAt', descending: true)
            .limit(50)
            .get();
        // Confession comments carry no authorId, so only post comments match.
        return _parents(snap);
      });

  @override
  Future<Post?> getPost(String postId) async {
    try {
      final d = await _posts.doc(postId).get();
      if (!d.exists || d.data()?['hidden'] == true) return null;
      return (await _withLikes([d])).firstOrNull;
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied' || e.code == 'not-found') return null;
      throw mapError(e);
    }
  }

  @override
  Future<Post> createPost({
    required String text,
    XFile? media,
    MediaType mediaType = MediaType.none,
    ProgressCallback? onProgress,
    CancelToken? cancel,
  }) async {
    final uid = requireUid();
    final me = await guard(() => profiles.currentProfile());
    final ref = _posts.doc();
    var url = '';
    var path = '';
    var type = media == null ? MediaType.none : mediaType;
    if (media != null) {
      if (type == MediaType.none) type = MediaType.image;
      final res = await this.media.upload(media, 'posts/$uid/${ref.id}/${FirebaseMediaRepository.fileNameFor(media, type)}',
          type: type, onProgress: onProgress, cancel: cancel);
      url = res.url;
      path = res.path;
    }
    if (cancel?.isCancelled ?? false) {
      if (path.isNotEmpty) await this.media.deleteByPath(path).catchError((_) {});
      throw const AppException('Upload cancelled', code: 'cancelled');
    }
    final data = <String, dynamic>{
      'authorId': uid,
      'authorName': me.name,
      'authorAvatar': me.profilePicUrl,
      'authorRole': me.role.name,
      'authorOrg': me.organization,
      'text': text.trim(),
      'mediaType': type.name,
      'mediaUrl': url,
      'mediaPath': path,
      'likeCount': 0,
      'commentCount': 0,
      'reportCount': 0,
      'hidden': false,
      'createdAt': FieldValue.serverTimestamp(),
    };
    try {
      await ref.set(data);
    } catch (e) {
      if (path.isNotEmpty) await this.media.deleteByPath(path).catchError((_) {});
      throw mapError(e);
    }
    return Post.fromMap(ref.id, {...data, 'createdAt': DateTime.now()});
  }

  @override
  Future<void> deletePost(Post post) => guard(() async {
        await _posts.doc(post.id).delete();
        if (post.mediaPath.isNotEmpty) {
          try {
            await media.deleteByPath(post.mediaPath);
          } catch (_) {
            // The post is gone; an orphaned file is cleaned up server side.
          }
        }
      });

  @override
  Future<void> setLike(String postId, bool liked) => guard(() async {
        final uid = requireUid();
        final ref = _posts.doc(postId).collection('likes').doc(uid);
        if (liked) {
          await ref.set({'uid': uid, 'postId': postId, 'createdAt': FieldValue.serverTimestamp()});
        } else {
          await ref.delete();
        }
      });

  @override
  Stream<List<Comment>> watchComments(String postId) => guardStream(_posts
      .doc(postId)
      .collection('comments')
      .orderBy('createdAt')
      .snapshots()
      .map((s) => s.docs.map((d) => Comment.fromMap(d.id, d.data())).toList()));

  @override
  Future<void> addComment(String postId, String text) => guard(() async {
        final uid = requireUid();
        final me = await profiles.currentProfile();
        await _posts.doc(postId).collection('comments').add({
          'postId': postId,
          'authorId': uid,
          'authorName': me.name,
          'authorAvatar': me.profilePicUrl,
          'text': text.trim(),
          'createdAt': FieldValue.serverTimestamp(),
        });
      });

  @override
  Future<void> deleteComment(String postId, String commentId) =>
      guard(() => _posts.doc(postId).collection('comments').doc(commentId).delete());

  @override
  Future<void> report(String postId, String reason) => guard(() async {
        final uid = requireUid();
        await _posts.doc(postId).collection('reports').doc(uid).set({'reason': reason, 'createdAt': FieldValue.serverTimestamp()});
      }, messages: const {
        'already-exists': 'You have already reported this',
        'permission-denied': 'You have already reported this',
      });
}
