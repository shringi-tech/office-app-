// Demo authentication and profiles.

import 'package:image_picker/image_picker.dart';

import '../../core/config/app_config.dart';
import '../models/models.dart';
import '../repositories/repositories.dart';
import 'demo_misc.dart';
import 'demo_seed.dart';
import 'demo_store.dart';

const _sessionKey = 'demo.uid';
const demoVerificationCode = '123456';

final _usernamePattern = RegExp(r'^[a-z0-9_.]{3,20}$');
final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

String normalizeUsername(String u) => u.trim().replaceFirst(RegExp('^@'), '').toLowerCase();

class DemoAuthRepository implements AuthRepository {
  final DemoStore s;
  final LocalPrefs prefs;
  final DemoMediaRepository media;

  DemoAuthRepository(this.s, this.prefs, this.media) {
    final saved = prefs.getString(_sessionKey);
    if (saved != null && saved.isNotEmpty && s.users.containsKey(saved)) {
      s.authUid.value = saved;
      s.googleUser = prefs.getBool('demo.google');
    }
  }

  Future<void> _setSession(String? uid, {bool google = false}) async {
    s.googleUser = uid != null && google;
    await prefs.setString(_sessionKey, uid ?? '');
    await prefs.setBool('demo.google', s.googleUser);
    s.authUid.value = uid;
  }

  String? _uidForEmail(String email) {
    final e = email.trim().toLowerCase();
    for (final u in s.users.values) {
      if (u.email.toLowerCase() == e) return u.uid;
    }
    return null;
  }

  @override
  Stream<String?> authUid() => s.authUid.stream;

  @override
  String? get currentUid => s.authUid.value;

  @override
  bool get isGoogleUser => s.googleUser;

  @override
  Future<void> signIn(String email, String password) async {
    await s.lag();
    final uid = _uidForEmail(email);
    if (uid == null || s.passwords[email.trim().toLowerCase()] != password) {
      throw const AppException('Incorrect email or password.', code: 'invalid-credential');
    }
    await _setSession(uid);
  }

  @override
  Future<void> register(RegistrationData data) async {
    await s.lag();
    final email = data.email.trim().toLowerCase();
    final uname = normalizeUsername(data.username);
    if (!data.acceptedTerms) throw const AppException('Please accept the terms to continue.', code: 'invalid-argument');
    if (data.name.trim().isEmpty) throw const AppException('Please enter your name.', code: 'invalid-argument');
    if (!_emailPattern.hasMatch(email)) throw const AppException('Please enter a valid email address.', code: 'invalid-email');
    if (data.password.length < 8) throw const AppException('Password must be at least 8 characters.', code: 'weak-password');
    if (data.age < AppConfig.minAge || data.age > AppConfig.maxAge) {
      throw const AppException('Age must be between 13 and 100.', code: 'invalid-argument');
    }
    if (!_usernamePattern.hasMatch(uname)) {
      throw const AppException('Usernames use 3 to 20 letters, numbers, dots or underscores.', code: 'invalid-argument');
    }
    if (_uidForEmail(email) != null) throw const AppException('An account already exists for this email.', code: 'email-already-in-use');
    if (!_usernameFree(uname)) throw const AppException('That username is taken.', code: 'username-taken');

    final uid = s.newId('u');
    var avatar = data.presetAvatarUrl;
    if (data.avatarFile != null) {
      avatar = (await media.upload(data.avatarFile!, 'users/$uid/avatar/avatar.jpg', type: MediaType.image)).url;
    }
    s.passwords[email] = data.password;
    s.users[uid] = AppUser(uid: uid, email: email, age: data.age);
    s.profiles[uid] = PublicProfile(
      uid: uid,
      name: data.name.trim(),
      username: '@$uname',
      role: data.role,
      organization: data.organization.trim(),
      profilePicUrl: avatar,
      lastSeen: DateTime.now(),
    );
    DemoStore.bump(s.usersTick);
    await _setSession(uid);
  }

  bool _usernameFree(String uname, {String? except}) =>
      !s.profiles.values.any((p) => p.uid != except && normalizeUsername(p.username) == uname);

  @override
  Future<bool> signInWithGoogle() async {
    await s.lag();
    await _setSession(uidAlex, google: true);
    return false;
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    if (!_emailPattern.hasMatch(email.trim())) throw const AppException('Please enter a valid email address.', code: 'invalid-email');
    await s.lag();
  }

  @override
  Future<void> requestEmailVerification() async {
    final uid = s.me;
    await s.lag();
    s.emailCodes[uid] = (100000 + s.rnd.nextInt(900000)).toString();
  }

  @override
  Future<void> verifyEmailCode(String code) async {
    final uid = s.me;
    await s.lag();
    final c = code.trim();
    if (c != demoVerificationCode && c != s.emailCodes[uid]) {
      throw const AppException('That code is not right. Check it and try again.', code: 'invalid-code');
    }
    s.emailCodes.remove(uid);
    s.updateUser(uid, (u) => u.copyWith(emailVerified: true));
  }

  @override
  Future<bool> isUsernameAvailable(String username) async {
    await s.lag();
    final u = normalizeUsername(username);
    return _usernamePattern.hasMatch(u) && _usernameFree(u, except: s.authUid.value);
  }

  @override
  Future<void> reauthenticate(String password) async {
    final uid = s.me;
    await s.lag();
    if (s.googleUser) return;
    final email = s.users[uid]?.email.toLowerCase() ?? '';
    if (s.passwords[email] != password) throw const AppException('Incorrect password.', code: 'wrong-password');
  }

  @override
  Future<void> deleteAccount({String? password}) async {
    final uid = s.me;
    if (!s.googleUser) await reauthenticate(password ?? '');
    await s.lag();
    _purge(uid);
    await _setSession(null);
  }

  void _purge(String uid) {
    final email = s.users[uid]?.email.toLowerCase();
    if (email != null) s.passwords.remove(email);
    for (final f in s.users[uid]?.friends ?? const <String>[]) {
      s.updateUser(f, (u) => u.copyWith(friends: u.friends.where((x) => x != uid).toList()));
      s.updateProfile(f, (p) => p.copyWith(friendCount: (p.friendCount - 1).clamp(0, 1 << 30)));
    }
    s.users.remove(uid);
    s.profiles.remove(uid);
    s.friendRequests.removeWhere((_, r) => r.from == uid || r.to == uid);
    s.posts.removeWhere((p) => p.post.authorId == uid);
    for (final p in s.posts) {
      p.likes.remove(uid);
      p.comments.removeWhere((c) => c.authorId == uid);
    }
    for (final g in s.groups.values.toList()) {
      if (g.ownerId == uid) {
        s.groups.remove(g.id);
        continue;
      }
      g.members.remove(uid);
      g.requests.remove(uid);
    }
    s.invites.remove(uid);
    for (final c in s.confessions) {
      c.reactionsBy.remove(uid);
    }
    s.confessions.removeWhere((c) => c.ownerUid == uid);
    s.savedConfessions.remove(uid);
    s.chats.removeWhere((_, c) => c.participants.contains(uid));
    s.notifications.remove(uid);
    s.drafts.remove(uid);
    for (final t in [s.usersTick, s.socialTick, s.feedTick, s.groupsTick, s.confTick, s.chatTick, s.notifTick, s.draftsTick]) {
      DemoStore.bump(t);
    }
  }

  @override
  Future<void> signOut() => _setSession(null);
}

class DemoProfileRepository implements ProfileRepository {
  final DemoStore s;
  final DemoMediaRepository media;
  DemoProfileRepository(this.s, this.media);

  @override
  Stream<AppUser?> watchMe(String uid) => liveQuery(s.usersTick, () => s.users[uid]);

  @override
  Stream<PublicProfile?> watchProfile(String uid) => liveQuery(s.usersTick, () => s.profiles[uid]);

  @override
  Future<PublicProfile?> getProfile(String uid) async {
    await s.lag();
    return s.profiles[uid];
  }

  @override
  Future<List<PublicProfile>> getProfiles(List<String> uids) async {
    await s.lag();
    return [for (final u in uids) ?s.profiles[u]];
  }

  @override
  Future<PublicProfile> updateProfile(PublicProfile profile, {XFile? avatar, ProgressCallback? onProgress}) async {
    final uid = s.me;
    if (profile.uid != uid) throw const AppException('You can only edit your own profile.', code: 'permission-denied');
    final current = s.profiles[uid];
    if (current == null) throw const AppException('Profile not found.', code: 'not-found');
    if (profile.name.trim().isEmpty) throw const AppException('Please enter your name.', code: 'invalid-argument');
    final uname = normalizeUsername(profile.username);
    if (!_usernamePattern.hasMatch(uname)) {
      throw const AppException('Usernames use 3 to 20 letters, numbers, dots or underscores.', code: 'invalid-argument');
    }
    if (s.profiles.values.any((p) => p.uid != uid && normalizeUsername(p.username) == uname)) {
      throw const AppException('That username is taken.', code: 'username-taken');
    }
    await s.lag();
    var pic = profile.profilePicUrl;
    if (avatar != null) {
      pic = (await media.upload(avatar, 'users/$uid/avatar/avatar.jpg', type: MediaType.image, onProgress: onProgress)).url;
    }
    final next = PublicProfile(
      uid: uid,
      name: profile.name.trim(),
      username: '@$uname',
      bio: profile.bio.trim(),
      role: profile.role,
      organization: profile.organization.trim(),
      profilePicUrl: pic,
      privateProfile: current.privateProfile,
      friendCount: current.friendCount,
      postCount: current.postCount,
      lastSeen: current.lastSeen,
    );
    s.profiles[uid] = next;
    DemoStore.bump(s.usersTick);
    return next;
  }

  @override
  Future<void> requestEmailChange(String newEmail) async {
    s.me;
    if (!_emailPattern.hasMatch(newEmail.trim())) throw const AppException('Please enter a valid email address.', code: 'invalid-email');
    await s.lag();
  }

  @override
  Future<void> updateSettings(String uid, UserSettings settings) async {
    s.updateUser(uid, (u) => u.copyWith(settings: settings));
    s.updateProfile(uid, (p) => p.copyWith(privateProfile: settings.privateProfile));
  }

  @override
  Future<void> setWalkthroughSeen(String uid) async {
    s.updateUser(uid, (u) => u.copyWith(hasSeenWalkthrough: true));
  }

  @override
  Future<List<PublicProfile>> search(String query) async {
    final me = s.me;
    final q = query.trim().replaceFirst(RegExp('^@'), '').toLowerCase();
    await s.lag();
    if (q.isEmpty) return const [];
    final prefix = <PublicProfile>[];
    final contains = <PublicProfile>[];
    for (final p in s.profiles.values) {
      if (p.uid == me || s.isBlockedBetween(me, p.uid)) continue;
      final name = p.name.toLowerCase();
      final uname = normalizeUsername(p.username);
      if (name.startsWith(q) || uname.startsWith(q) || name.split(' ').any((w) => w.startsWith(q))) {
        prefix.add(p);
      } else if (name.contains(q) || uname.contains(q)) {
        contains.add(p);
      }
    }
    return [...prefix, ...contains].take(AppConfig.searchLimit).toList();
  }

  @override
  Future<void> heartbeat(String uid) async {
    s.updateProfile(uid, (p) => p.copyWith(lastSeen: DateTime.now()));
  }

  @override
  Future<void> addPushToken(String uid, String token) async {}

  @override
  Future<void> removePushToken(String uid, String token) async {}
}
