// Repository interfaces (PRD AR-02). Screens and cubits depend only on these.
// Two implementations exist: Firebase (lib/data/firebase/) and Demo
// (lib/data/demo/), selected once at start-up in lib/app/di.dart.

import 'package:image_picker/image_picker.dart';

import '../models/models.dart';

/// Thrown by repositories with a message that is safe to show to the user.
class AppException implements Exception {
  final String message;
  final String code;
  const AppException(this.message, {this.code = 'error'});
  @override
  String toString() => message;
}

/// Reported progress of a media upload, from 0 to 1.
typedef ProgressCallback = void Function(double progress);

class UploadResult {
  final String url;
  final String path;
  const UploadResult(this.url, this.path);
}

/// Allows a running upload to be cancelled.
class CancelToken {
  bool _cancelled = false;
  final List<void Function()> _listeners = [];
  bool get isCancelled => _cancelled;
  void cancel() {
    _cancelled = true;
    for (final l in _listeners) {
      l();
    }
  }

  void onCancel(void Function() f) => _listeners.add(f);
}

class RegistrationData {
  final String name;
  final String username;
  final String email;
  final String password;
  final int age;
  final UserRole role;
  final String organization;

  /// Either a preset avatar URL or a picked file to upload (MD-03).
  final String presetAvatarUrl;
  final XFile? avatarFile;
  final bool acceptedTerms;

  const RegistrationData({
    required this.name,
    required this.username,
    required this.email,
    required this.password,
    required this.age,
    required this.role,
    required this.organization,
    this.presetAvatarUrl = '',
    this.avatarFile,
    required this.acceptedTerms,
  });
}

abstract class AuthRepository {
  /// Emits the signed-in uid, or null when signed out.
  Stream<String?> authUid();
  String? get currentUid;
  bool get isGoogleUser;

  Future<void> signIn(String email, String password);

  /// Creates the Auth user, private user doc, public profile and username
  /// claim, uploading a custom avatar if given. Does not verify the email.
  Future<void> register(RegistrationData data);

  /// Returns true when a new profile was created for this Google account.
  Future<bool> signInWithGoogle();

  Future<void> sendPasswordReset(String email);
  Future<void> requestEmailVerification();
  Future<void> verifyEmailCode(String code);
  Future<bool> isUsernameAvailable(String username);
  Future<void> reauthenticate(String password);

  /// Re-authenticates when needed (password users pass [password]), deletes
  /// all data through the server and then the Auth user (AU-10).
  Future<void> deleteAccount({String? password});
  Future<void> signOut();
}

abstract class ProfileRepository {
  Stream<AppUser?> watchMe(String uid);
  Stream<PublicProfile?> watchProfile(String uid);
  Future<PublicProfile?> getProfile(String uid);
  Future<List<PublicProfile>> getProfiles(List<String> uids);

  /// Saves name, username, bio, organisation and avatar. Claims a new
  /// username when it changed. Uploads [avatar] when given (PF-01, PF-02).
  Future<PublicProfile> updateProfile(PublicProfile profile, {XFile? avatar, ProgressCallback? onProgress});

  /// Sends a confirmation link. Firestore is updated only after the user
  /// confirms and signs in again (PF-03).
  Future<void> requestEmailChange(String newEmail);
  Future<void> updateSettings(String uid, UserSettings settings);
  Future<void> setWalkthroughSeen(String uid);

  /// Prefix search on username and name, at most 20 results (PF-06).
  Future<List<PublicProfile>> search(String query);

  /// Presence heartbeat (PR-01).
  Future<void> heartbeat(String uid);
  Future<void> addPushToken(String uid, String token);
  Future<void> removePushToken(String uid, String token);
}

abstract class SocialRepository {
  Stream<List<FriendRequest>> incomingRequests(String uid);
  Future<Relation> relationTo(String me, String other);
  Future<void> sendRequest(String toUid);
  Future<void> respond(String requestId, bool accept);
  Future<void> removeFriend(String uid);
  Future<void> blockUser(String uid);
}

abstract class FeedRepository {
  Future<Paged<Post>> fetchFeed({Object? cursor});
  Future<Paged<Post>> fetchUserPosts(String uid, {Object? cursor});
  Future<List<Post>> likedPosts(String uid);
  Future<List<Post>> commentedPosts(String uid);
  Future<Post?> getPost(String postId);

  Future<Post> createPost({
    required String text,
    XFile? media,
    MediaType mediaType = MediaType.none,
    ProgressCallback? onProgress,
    CancelToken? cancel,
  });
  Future<void> deletePost(Post post);
  Future<void> setLike(String postId, bool liked);
  Stream<List<Comment>> watchComments(String postId);
  Future<void> addComment(String postId, String text);
  Future<void> deleteComment(String postId, String commentId);
  Future<void> report(String postId, String reason);
}

abstract class GroupRepository {
  Stream<List<Membership>> myMemberships(String uid);
  Stream<List<GroupInvite>> myInvites(String uid);
  Future<List<Group>> discover({String query = '', String? type});
  Stream<Group?> watchGroup(String groupId);
  Future<String> createGroup({required String name, required String type, required bool isOpen});

  /// Returns "joined" for open groups and "requested" for closed ones.
  Future<String> requestJoin(String groupId);
  Future<bool> hasPendingRequest(String groupId, String uid);
  Stream<List<GroupMember>> members(String groupId);
  Stream<List<JoinRequest>> joinRequests(String groupId);
  Future<void> respondJoin(String groupId, String uid, bool approve);
  Future<void> invite(String groupId, String uid);
  Future<void> respondInvite(String groupId, bool accept);
  Future<void> leave(String groupId);
  Future<void> setRole(String groupId, String uid, GroupRole role);
  Future<void> removeMember(String groupId, String uid);

  /// Owner hands the group to another member and becomes an admin (GR-10).
  Future<void> transferOwnership(String groupId, String uid);
  Future<void> deleteGroup(String groupId);
  Future<void> updateSettings(String groupId, {bool? isOpen, bool? membersCanPost});

  Stream<List<Announcement>> announcements(String groupId);
  Future<void> addAnnouncement(String groupId,
      {required String title, required String content, XFile? media, MediaType mediaType = MediaType.none, ProgressCallback? onProgress});

  Stream<List<Poll>> polls(String groupId);
  Future<void> createPoll(String groupId,
      {required String question, required String category, required List<String> options, XFile? image});
  Future<void> vote(String groupId, String pollId, int option);
}

abstract class MailRepository {
  /// Generates five emails in one server call. When the server fails, local
  /// templates are returned with [MailResult.fromFallback] set (SM-10).
  Future<MailResult> generate({
    required String rawText,
    required String mode,
    required String length,
    required int variation,
    required String greeting,
    String senderName,
    String recipientName,
  });
  Stream<List<MailDraft>> drafts(String uid);
  Future<void> saveDraft(String uid, MailDraft draft);
  Future<void> deleteDraft(String uid, String draftId);
}

abstract class ConfessionRepository {
  Future<Paged<Confession>> fetch({Object? cursor});
  Future<String> create(String text, {required bool savedToActivity});
  Future<void> delete(String id);

  /// Sets the caller's reaction; null removes it (CF-04).
  Future<void> react(String id, String? type);
  Stream<List<Comment>> comments(String id);
  Future<void> addComment(String id, String text);
  Future<void> report(String id, String reason);
  Future<void> blockPoster(String id);
  Future<String> myPosterKey();
  Stream<List<SavedConfession>> saved(String uid);
  Future<void> deleteSaved(String uid, String id);
}

abstract class ChatRepository {
  Stream<List<Chat>> chats(String uid);
  Stream<List<ChatMessage>> messages(String chatId, {int limit = 50});
  Future<void> sendText(String chatId, String text, {MessageType type = MessageType.text});
  Future<void> sendImage(String chatId, XFile image, {ProgressCallback? onProgress});

  /// Marks the given received messages seen in one batch and resets the
  /// caller's unread counter (MS-07).
  Future<void> markSeen(String chatId, List<String> messageIds);
}

abstract class NotificationRepository {
  Stream<List<AppNotification>> watch(String uid);
  Future<void> markRead(String uid, String id);
  Future<void> markAllRead(String uid);
  Future<void> delete(String uid, String id);
}

abstract class CallRepository {
  Future<CallSession> startCall({required PublicProfile me, required String calleeId, required String chatId, required bool isVideo});
  Stream<CallSession?> watchCall(String callId);
  Stream<List<CallSession>> incoming(String uid);
  Future<void> setStatus(String callId, CallStatus status);
  Future<CallToken> token(String callId);
}

abstract class MediaRepository {
  Future<XFile?> pickImage({bool camera = false});
  Future<XFile?> pickVideo({bool camera = false});

  /// Compresses images where supported, checks size limits (10 MB images,
  /// 100 MB videos) and uploads to [path]. Throws [AppException] on failure.
  Future<UploadResult> upload(XFile file, String path, {required MediaType type, ProgressCallback? onProgress, CancelToken? cancel});
  Future<void> deleteByPath(String path);
}

/// Device push registration (NT-02).
abstract class PushService {
  Future<void> start(String uid);
  Future<void> stop(String uid);

  /// Taps on push messages, as notification data maps.
  Stream<Map<String, String>> get taps;
}

/// Device-local preferences (LC-01).
abstract class LocalPrefs {
  String? getString(String key);
  Future<void> setString(String key, String value);
  bool getBool(String key, {bool fallback = false});
  Future<void> setBool(String key, bool value);
}
