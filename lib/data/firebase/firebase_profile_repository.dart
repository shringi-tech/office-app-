import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/config/app_config.dart';
import '../models/models.dart';
import '../repositories/repositories.dart';
import 'firebase_common.dart';
import 'firebase_media_repository.dart';

/// `users/{uid}` and `public_profiles/{uid}` (PF-01 to PF-06, PR-01).
class FirebaseProfileRepository implements ProfileRepository {
  final MediaRepository media;
  FirebaseProfileRepository(this.media);

  FirebaseFirestore get _db => FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _users => _db.collection('users');
  CollectionReference<Map<String, dynamic>> get _profiles => _db.collection('public_profiles');

  PublicProfile? _meCache;

  /// The signed-in user's public profile, cached for author fields.
  Future<PublicProfile> currentProfile({bool refresh = false}) async {
    final uid = requireUid();
    final cached = _meCache;
    if (!refresh && cached != null && cached.uid == uid) return cached;
    final p = await getProfile(uid);
    if (p == null) throw const AppException('Your profile could not be loaded', code: 'not-found');
    _meCache = p;
    return p;
  }

  void clearCache() => _meCache = null;

  @override
  Stream<AppUser?> watchMe(String uid) => guardStream(_users.doc(uid).snapshots().map((d) {
        final m = d.data();
        if (m == null) return null;
        return AppUser.fromMap({...m, 'uid': uid});
      }));

  @override
  Stream<PublicProfile?> watchProfile(String uid) => guardStream(_profiles.doc(uid).snapshots().map((d) {
        final m = d.data();
        if (m == null) return null;
        final p = PublicProfile.fromMap({...m, 'uid': uid});
        if (uid == FirebaseAuth.instance.currentUser?.uid) _meCache = p;
        return p;
      }));

  @override
  Future<PublicProfile?> getProfile(String uid) => guard(() async {
        final d = await _profiles.doc(uid).get();
        final m = d.data();
        return m == null ? null : PublicProfile.fromMap({...m, 'uid': uid});
      });

  @override
  Future<List<PublicProfile>> getProfiles(List<String> uids) => guard(() async {
        final unique = uids.toSet().where((u) => u.isNotEmpty).toList();
        final docs = await Future.wait(unique.map((u) => _profiles.doc(u).get()));
        return [
          for (final d in docs)
            if (d.data() != null) PublicProfile.fromMap({...d.data()!, 'uid': d.id}),
        ];
      });

  @override
  Future<PublicProfile> updateProfile(PublicProfile profile, {XFile? avatar, ProgressCallback? onProgress}) async {
    final uid = requireUid();
    if (profile.uid != uid) throw const AppException('You can only edit your own profile', code: 'permission-denied');
    final newKey = usernameKey(profile.username);
    if (!RegExp(r'^[a-z0-9_.]{3,30}$').hasMatch(newKey)) {
      throw const AppException('Usernames use 3 to 30 letters, numbers, dots or underscores', code: 'invalid-username');
    }
    var updated = profile.copyWith(name: profile.name.trim(), username: '@${profile.username.trim().replaceFirst(RegExp('^@+'), '')}', bio: profile.bio.trim(), organization: profile.organization.trim());

    String? uploadedPath;
    if (avatar != null) {
      final res = await media.upload(avatar, 'users/$uid/avatar/${FirebaseMediaRepository.fileNameFor(avatar, MediaType.image)}',
          type: MediaType.image, onProgress: onProgress);
      uploadedPath = res.path;
      updated = updated.copyWith(profilePicUrl: res.url);
    }

    try {
      await _db.runTransaction((tx) async {
        final profileRef = _profiles.doc(uid);
        final current = await tx.get(profileRef);
        final oldKey = usernameKey((current.data()?['username'] as String?) ?? '');
        if (oldKey != newKey) {
          final claimRef = _db.collection('usernames').doc(newKey);
          final claim = await tx.get(claimRef);
          if (claim.exists && claim.data()?['uid'] != uid) {
            throw const AppException('That username is taken', code: 'username-taken');
          }
          tx.set(claimRef, {'uid': uid});
          if (oldKey.isNotEmpty) tx.delete(_db.collection('usernames').doc(oldKey));
        }
        final map = updated.toMap()..remove('privateProfile');
        tx.set(profileRef, map, SetOptions(merge: true));
      });
    } catch (e) {
      if (uploadedPath != null) await media.deleteByPath(uploadedPath).catchError((_) {});
      throw mapError(e, messages: const {'permission-denied': 'That username is taken'});
    }
    _meCache = updated;
    return updated;
  }

  @override
  Future<void> requestEmailChange(String newEmail) => guard(() async {
        final user = FirebaseAuth.instance.currentUser;
        if (user == null) throw const AppException('Please sign in again', code: 'unauthenticated');
        await user.verifyBeforeUpdateEmail(newEmail.trim());
      }, messages: const {'email-already-in-use': 'That email is already in use'});

  @override
  Future<void> updateSettings(String uid, UserSettings settings) => guard(() async {
        final batch = _db.batch();
        batch.update(_users.doc(uid), {'settings': settings.toMap()});
        batch.update(_profiles.doc(uid), {'privateProfile': settings.privateProfile});
        await batch.commit();
      });

  @override
  Future<void> setWalkthroughSeen(String uid) => guard(() => _users.doc(uid).update({'hasSeenWalkthrough': true}));

  @override
  Future<List<PublicProfile>> search(String query) => guard(() async {
        final q = usernameKey(query);
        if (q.isEmpty) return <PublicProfile>[];
        final me = FirebaseAuth.instance.currentUser?.uid;
        const limit = AppConfig.searchLimit;
        final results = await Future.wait([
          _profiles.where('usernameLower', isGreaterThanOrEqualTo: q).where('usernameLower', isLessThan: '$q').limit(limit).get(),
          _profiles.where('nameLower', isGreaterThanOrEqualTo: q).where('nameLower', isLessThan: '$q').limit(limit).get(),
        ]);
        final seen = <String>{};
        final out = <PublicProfile>[];
        for (final snap in results) {
          for (final d in snap.docs) {
            if (d.id == me || !seen.add(d.id)) continue;
            out.add(PublicProfile.fromMap({...d.data(), 'uid': d.id}));
            if (out.length >= limit) return out;
          }
        }
        return out;
      });

  @override
  Future<void> heartbeat(String uid) async {
    try {
      await _profiles.doc(uid).update({'lastSeen': FieldValue.serverTimestamp()});
    } catch (_) {
      // Presence is best effort.
    }
  }

  @override
  Future<void> addPushToken(String uid, String token) =>
      guard(() => _users.doc(uid).update({'fcmTokens': FieldValue.arrayUnion([token])}));

  @override
  Future<void> removePushToken(String uid, String token) =>
      guard(() => _users.doc(uid).update({'fcmTokens': FieldValue.arrayRemove([token])}));
}
