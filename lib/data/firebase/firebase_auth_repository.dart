import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../core/config/app_config.dart';
import '../models/models.dart';
import '../repositories/repositories.dart';
import 'firebase_common.dart';
import 'firebase_media_repository.dart';
import 'firebase_profile_repository.dart';

/// Firebase Auth plus the profile documents created at sign-up (AU-01 to AU-10).
class FirebaseAuthRepository implements AuthRepository {
  final FirebaseProfileRepository profiles;
  final MediaRepository media;
  final PushService push;

  FirebaseAuthRepository({required this.profiles, required this.media, required this.push});

  FirebaseAuth get _auth => FirebaseAuth.instance;
  FirebaseFirestore get _db => FirebaseFirestore.instance;

  static bool _googleInitialized = false;
  static Future<void>? _googleInit;

  @override
  Stream<String?> authUid() => _auth.authStateChanges().map((u) {
        if (u != null) unawaited(_syncEmail(u));
        return u?.uid;
      });

  @override
  String? get currentUid => _auth.currentUser?.uid;

  @override
  bool get isGoogleUser => _auth.currentUser?.providerData.any((p) => p.providerId == 'google.com') ?? false;

  /// PF-03: after a confirmed email change, mirror the Auth email into users/{uid}.
  Future<void> _syncEmail(User u) async {
    try {
      final email = u.email;
      if (email == null || email.isEmpty) return;
      final ref = _db.collection('users').doc(u.uid);
      final snap = await ref.get();
      final stored = snap.data()?['email'];
      if (snap.exists && stored != email) await ref.update({'email': email});
    } catch (_) {
      // Best effort; retried on the next sign-in.
    }
  }

  @override
  Future<void> signIn(String email, String password) => guard(() async {
        // Passwords are never trimmed.
        await _auth.signInWithEmailAndPassword(email: email.trim(), password: password);
      });

  Map<String, dynamic> _userDoc(String uid, String email, int age, {required bool emailVerified}) => {
        'uid': uid,
        'email': email,
        'age': age,
        'friends': <String>[],
        'blockedUsers': <String>[],
        'blockedPosterKeys': <String>[],
        'hasSeenWalkthrough': false,
        'emailVerified': emailVerified,
        'settings': const UserSettings().toMap(),
        'fcmTokens': <String>[],
        'createdAt': FieldValue.serverTimestamp(),
      };

  Map<String, dynamic> _profileDoc(String uid,
          {required String name, required String username, required UserRole role, required String organization, required String avatar}) =>
      {
        'uid': uid,
        'name': name,
        'nameLower': name.toLowerCase(),
        'username': '@$username',
        'usernameLower': username.toLowerCase(),
        'bio': '',
        'role': role.name,
        'organization': organization,
        'profilePicUrl': avatar,
        'privateProfile': false,
        'friendCount': 0,
        'postCount': 0,
        'lastSeen': FieldValue.serverTimestamp(),
      };

  @override
  Future<void> register(RegistrationData data) async {
    final username = data.username.trim().replaceFirst(RegExp('^@+'), '');
    final key = username.toLowerCase();
    if (!data.acceptedTerms) throw const AppException('Please accept the terms to continue', code: 'terms');
    if (!await isUsernameAvailable(key)) throw const AppException('That username is taken', code: 'username-taken');

    final cred = await guard(() => _auth.createUserWithEmailAndPassword(email: data.email.trim(), password: data.password));
    final user = cred.user!;
    final uid = user.uid;
    String? avatarPath;
    try {
      var avatarUrl = data.presetAvatarUrl;
      final file = data.avatarFile;
      if (file != null) {
        final res = await media.upload(file, 'users/$uid/avatar/${FirebaseMediaRepository.fileNameFor(file, MediaType.image)}',
            type: MediaType.image);
        avatarPath = res.path;
        avatarUrl = res.url;
      }
      final batch = _db.batch();
      batch.set(_db.collection('users').doc(uid), _userDoc(uid, data.email.trim(), data.age, emailVerified: false));
      batch.set(
          _db.collection('public_profiles').doc(uid),
          _profileDoc(uid,
              name: data.name.trim(),
              username: username,
              role: data.role,
              organization: data.organization.trim(),
              avatar: avatarUrl));
      batch.set(_db.collection('usernames').doc(key), {'uid': uid});
      await guard(() => batch.commit(), messages: const {'permission-denied': 'That username is taken'});
      unawaited(user.updateDisplayName(data.name.trim()).catchError((_) {}));
    } catch (e) {
      // Roll back so the email can be used again.
      if (avatarPath != null) await media.deleteByPath(avatarPath).catchError((_) {});
      await user.delete().catchError((_) {});
      throw mapError(e);
    }
    try {
      await requestEmailVerification();
    } catch (_) {
      // The verification screen offers a resend.
    }
  }

  Future<void> _ensureGoogleInit() {
    if (_googleInitialized) return Future.value();
    return _googleInit ??= GoogleSignIn.instance
        .initialize(serverClientId: AppConfig.googleServerClientId.isEmpty ? null : AppConfig.googleServerClientId)
        .then((_) => _googleInitialized = true)
        .catchError((Object e) {
      _googleInit = null;
      throw e;
    });
  }

  Future<AuthCredential> _googleCredential() async {
    await _ensureGoogleInit();
    final account = await GoogleSignIn.instance.authenticate();
    final idToken = account.authentication.idToken;
    if (idToken == null) throw const AppException('Google sign-in failed. Try again.', code: 'google');
    return GoogleAuthProvider.credential(idToken: idToken);
  }

  @override
  Future<bool> signInWithGoogle() => guard(() async {
        final UserCredential cred;
        if (kIsWeb) {
          cred = await _auth.signInWithPopup(GoogleAuthProvider());
        } else {
          cred = await _auth.signInWithCredential(await _googleCredential());
        }
        final user = cred.user!;
        final existing = await _db.collection('users').doc(user.uid).get();
        if (existing.exists) return false;
        await _createGoogleProfile(user);
        return true;
      });

  Future<void> _createGoogleProfile(User user) async {
    final email = user.email ?? '';
    var base = email.split('@').first.toLowerCase().replaceAll(RegExp('[^a-z0-9_]'), '');
    if (base.length < 3) base = 'user$base';
    if (base.length > 20) base = base.substring(0, 20);
    final rnd = Random.secure();
    final name = (user.displayName?.trim().isNotEmpty ?? false) ? user.displayName!.trim() : base;
    for (var attempt = 0; attempt < 6; attempt++) {
      final username = '$base${rnd.nextInt(10000).toString().padLeft(4, '0')}';
      if (!await isUsernameAvailable(username)) continue;
      final batch = _db.batch();
      batch.set(_db.collection('users').doc(user.uid), _userDoc(user.uid, email, 0, emailVerified: true));
      batch.set(
          _db.collection('public_profiles').doc(user.uid),
          _profileDoc(user.uid,
              name: name, username: username, role: UserRole.employee, organization: '', avatar: user.photoURL ?? ''));
      batch.set(_db.collection('usernames').doc(username), {'uid': user.uid});
      try {
        await batch.commit();
        return;
      } on FirebaseException catch (e) {
        if (e.code != 'permission-denied' || attempt == 5) rethrow;
      }
    }
    throw const AppException('Could not create your profile. Try again.', code: 'profile');
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      // Do not reveal whether an account exists.
      if (e.code == 'user-not-found') return;
      throw mapError(e);
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<void> requestEmailVerification() => callFunction('requestEmailVerification', messages: const {
        'resource-exhausted': tooManyError,
        'failed-precondition': 'Your email is already verified',
      });

  @override
  Future<void> verifyEmailCode(String code) => callFunction('verifyEmailCode', data: {'code': code.trim()}, messages: const {
        'invalid-argument': 'That code is wrong. Check it and try again.',
        'failed-precondition': 'That code has expired. Request a new one.',
        'deadline-exceeded': 'That code has expired. Request a new one.',
        'not-found': 'That code has expired. Request a new one.',
        'resource-exhausted': tooManyError,
        'permission-denied': 'That code is wrong. Check it and try again.',
      });

  @override
  Future<bool> isUsernameAvailable(String username) async {
    final key = usernameKey(username);
    if (key.isEmpty) return false;
    try {
      final d = await _db.collection('usernames').doc(key).get();
      if (!d.exists) return true;
      return d.data()?['uid'] == _auth.currentUser?.uid && _auth.currentUser != null;
    } on FirebaseException catch (e) {
      // Signed-out callers may not be allowed to read claims; the claim in the
      // registration batch is then the authoritative check.
      if (e.code == 'permission-denied' && _auth.currentUser == null) return true;
      throw mapError(e);
    }
  }

  @override
  Future<void> reauthenticate(String password) => guard(() async {
        final user = _auth.currentUser;
        final email = user?.email;
        if (user == null || email == null) throw const AppException('Please sign in again', code: 'unauthenticated');
        await user.reauthenticateWithCredential(EmailAuthProvider.credential(email: email, password: password));
      });

  Future<void> _reauthGoogle(User user) async {
    if (kIsWeb) {
      await user.reauthenticateWithPopup(GoogleAuthProvider());
    } else {
      await user.reauthenticateWithCredential(await _googleCredential());
    }
  }

  @override
  Future<void> deleteAccount({String? password}) => guard(() async {
        final user = _auth.currentUser;
        if (user == null) throw const AppException('Please sign in again', code: 'unauthenticated');
        if (password != null && password.isNotEmpty) {
          await user.reauthenticateWithCredential(EmailAuthProvider.credential(email: user.email ?? '', password: password));
        } else if (isGoogleUser) {
          await _reauthGoogle(user);
        }
        await _stopPush(user.uid);
        await callFunction('deleteAccountData');
        final still = _auth.currentUser;
        if (still != null) {
          try {
            await still.delete();
          } on FirebaseAuthException catch (e) {
            if (e.code != 'user-not-found' && e.code != 'user-token-expired') rethrow;
          }
        }
        await _signOutProviders();
        profiles.clearCache();
      });

  Future<void> _stopPush(String uid) async {
    try {
      await push.stop(uid);
    } catch (_) {}
  }

  Future<void> _signOutProviders() async {
    if (!kIsWeb && _googleInitialized) {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {}
    }
    await _auth.signOut();
  }

  @override
  Future<void> signOut() => guard(() async {
        final uid = _auth.currentUser?.uid;
        if (uid != null) await _stopPush(uid);
        await _signOutProviders();
        profiles.clearCache();
      });
}

