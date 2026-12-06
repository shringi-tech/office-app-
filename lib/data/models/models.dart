// Data models matching docs/DATA_CONTRACT.md. Field names are exact.
// All models are immutable; use copyWith to change them.

import 'package:equatable/equatable.dart';

DateTime? _ts(Object? v) {
  if (v == null) return null;
  if (v is DateTime) return v;
  // cloud_firestore Timestamp, without importing it here.
  try {
    return (v as dynamic).toDate() as DateTime;
  } catch (_) {}
  if (v is int) return DateTime.fromMillisecondsSinceEpoch(v);
  if (v is String) return DateTime.tryParse(v);
  return null;
}

List<String> _strs(Object? v) => v is List ? v.map((e) => '$e').toList() : const [];
Map<String, int> _ints(Object? v) =>
    v is Map ? v.map((k, val) => MapEntry('$k', (val is num) ? val.toInt() : 0)) : <String, int>{};

DateTime? parseTime(Object? v) => _ts(v);

enum UserRole { student, employee }

UserRole roleFrom(Object? v) => v == 'student' ? UserRole.student : UserRole.employee;

// ---------------------------------------------------------------------------
// Users
// ---------------------------------------------------------------------------

class UserSettings extends Equatable {
  final bool pushEnabled;
  final Map<String, bool> pushCategories;
  final bool privateProfile;
  final String themeMode; // light, dark, system
  final String language;

  const UserSettings({
    this.pushEnabled = true,
    this.pushCategories = const {'likes': true, 'groups': true, 'messages': true, 'friends': true, 'calls': true},
    this.privateProfile = false,
    this.themeMode = 'light',
    this.language = 'English',
  });

  factory UserSettings.fromMap(Map<String, dynamic>? m) {
    if (m == null) return const UserSettings();
    final cats = m['pushCategories'];
    return UserSettings(
      pushEnabled: m['pushEnabled'] ?? true,
      pushCategories: cats is Map
          ? cats.map((k, v) => MapEntry('$k', v == true))
          : const UserSettings().pushCategories,
      privateProfile: m['privateProfile'] ?? false,
      themeMode: m['themeMode'] ?? 'light',
      language: m['language'] ?? 'English',
    );
  }

  Map<String, dynamic> toMap() => {
        'pushEnabled': pushEnabled,
        'pushCategories': pushCategories,
        'privateProfile': privateProfile,
        'themeMode': themeMode,
        'language': language,
      };

  UserSettings copyWith({bool? pushEnabled, Map<String, bool>? pushCategories, bool? privateProfile, String? themeMode, String? language}) =>
      UserSettings(
        pushEnabled: pushEnabled ?? this.pushEnabled,
        pushCategories: pushCategories ?? this.pushCategories,
        privateProfile: privateProfile ?? this.privateProfile,
        themeMode: themeMode ?? this.themeMode,
        language: language ?? this.language,
      );

  @override
  List<Object?> get props => [pushEnabled, pushCategories, privateProfile, themeMode, language];
}

/// Private user document `users/{uid}`.
class AppUser extends Equatable {
  final String uid;
  final String email;
  final int age;
  final List<String> friends;
  final List<String> blockedUsers;
  final List<String> blockedPosterKeys;
  final bool hasSeenWalkthrough;
  final bool emailVerified;
  final UserSettings settings;

  const AppUser({
    required this.uid,
    required this.email,
    required this.age,
    this.friends = const [],
    this.blockedUsers = const [],
    this.blockedPosterKeys = const [],
    this.hasSeenWalkthrough = false,
    this.emailVerified = false,
    this.settings = const UserSettings(),
  });

  factory AppUser.fromMap(Map<String, dynamic> m) => AppUser(
        uid: m['uid'] ?? '',
        email: m['email'] ?? '',
        age: (m['age'] as num?)?.toInt() ?? 0,
        friends: _strs(m['friends']),
        blockedUsers: _strs(m['blockedUsers']),
        blockedPosterKeys: _strs(m['blockedPosterKeys']),
        hasSeenWalkthrough: m['hasSeenWalkthrough'] ?? false,
        emailVerified: m['emailVerified'] ?? false,
        settings: UserSettings.fromMap((m['settings'] as Map?)?.cast<String, dynamic>()),
      );

  AppUser copyWith({
    String? email,
    int? age,
    List<String>? friends,
    List<String>? blockedUsers,
    List<String>? blockedPosterKeys,
    bool? hasSeenWalkthrough,
    bool? emailVerified,
    UserSettings? settings,
  }) =>
      AppUser(
        uid: uid,
        email: email ?? this.email,
        age: age ?? this.age,
        friends: friends ?? this.friends,
        blockedUsers: blockedUsers ?? this.blockedUsers,
        blockedPosterKeys: blockedPosterKeys ?? this.blockedPosterKeys,
        hasSeenWalkthrough: hasSeenWalkthrough ?? this.hasSeenWalkthrough,
        emailVerified: emailVerified ?? this.emailVerified,
        settings: settings ?? this.settings,
      );

  @override
  List<Object?> get props => [uid, email, age, friends, blockedUsers, blockedPosterKeys, hasSeenWalkthrough, emailVerified, settings];
}

/// Public profile `public_profiles/{uid}`.
class PublicProfile extends Equatable {
  final String uid;
  final String name;
  final String username; // always starts with "@"
  final String bio;
  final UserRole role;
  final String organization;
  final String profilePicUrl;
  final bool privateProfile;
  final int friendCount;
  final int postCount;
  final DateTime? lastSeen;

  const PublicProfile({
    required this.uid,
    required this.name,
    required this.username,
    this.bio = '',
    this.role = UserRole.employee,
    this.organization = '',
    this.profilePicUrl = '',
    this.privateProfile = false,
    this.friendCount = 0,
    this.postCount = 0,
    this.lastSeen,
  });

  String get roleLabel => role == UserRole.student ? 'Student' : 'Employee';

  factory PublicProfile.fromMap(Map<String, dynamic> m) => PublicProfile(
        uid: m['uid'] ?? '',
        name: m['name'] ?? '',
        username: m['username'] ?? '',
        bio: m['bio'] ?? '',
        role: roleFrom(m['role']),
        organization: m['organization'] ?? '',
        profilePicUrl: m['profilePicUrl'] ?? '',
        privateProfile: m['privateProfile'] ?? false,
        friendCount: (m['friendCount'] as num?)?.toInt() ?? 0,
        postCount: (m['postCount'] as num?)?.toInt() ?? 0,
        lastSeen: _ts(m['lastSeen']),
      );

  Map<String, dynamic> toMap() => {
        'uid': uid,
        'name': name,
        'nameLower': name.toLowerCase(),
        'username': username,
        'usernameLower': username.replaceFirst('@', '').toLowerCase(),
        'bio': bio,
        'role': role.name,
        'organization': organization,
        'profilePicUrl': profilePicUrl,
        'privateProfile': privateProfile,
      };

  PublicProfile copyWith({
    String? name,
    String? username,
    String? bio,
    UserRole? role,
    String? organization,
    String? profilePicUrl,
    bool? privateProfile,
    int? friendCount,
    int? postCount,
    DateTime? lastSeen,
  }) =>
      PublicProfile(
        uid: uid,
        name: name ?? this.name,
        username: username ?? this.username,
        bio: bio ?? this.bio,
        role: role ?? this.role,
        organization: organization ?? this.organization,
        profilePicUrl: profilePicUrl ?? this.profilePicUrl,
        privateProfile: privateProfile ?? this.privateProfile,
        friendCount: friendCount ?? this.friendCount,
        postCount: postCount ?? this.postCount,
        lastSeen: lastSeen ?? this.lastSeen,
      );

  @override
  List<Object?> get props => [uid, name, username, bio, role, organization, profilePicUrl, privateProfile, friendCount, postCount, lastSeen];
}

// ---------------------------------------------------------------------------
// Feed
// ---------------------------------------------------------------------------

enum MediaType { none, image, video }

MediaType mediaFrom(Object? v) => switch (v) {
      'image' => MediaType.image,
      'video' => MediaType.video,
      _ => MediaType.none,
    };

class Post extends Equatable {
  final String id;
  final String authorId;
  final String authorName;
  final String authorAvatar;
  final String authorRole;
  final String authorOrg;
  final String text;
  final MediaType mediaType;
  final String mediaUrl;
  final String mediaPath;
  final int likeCount;
  final int commentCount;
  final int reportCount;
  final DateTime? createdAt;
  final bool likedByMe;

  const Post({
    required this.id,
    required this.authorId,
    required this.authorName,
    this.authorAvatar = '',
    this.authorRole = '',
    this.authorOrg = '',
    required this.text,
    this.mediaType = MediaType.none,
    this.mediaUrl = '',
    this.mediaPath = '',
    this.likeCount = 0,
    this.commentCount = 0,
    this.reportCount = 0,
    this.createdAt,
    this.likedByMe = false,
  });

  factory Post.fromMap(String id, Map<String, dynamic> m, {bool likedByMe = false}) => Post(
        id: id,
        authorId: m['authorId'] ?? '',
        authorName: m['authorName'] ?? '',
        authorAvatar: m['authorAvatar'] ?? '',
        authorRole: m['authorRole'] ?? '',
        authorOrg: m['authorOrg'] ?? '',
        text: m['text'] ?? '',
        mediaType: mediaFrom(m['mediaType']),
        mediaUrl: m['mediaUrl'] ?? '',
        mediaPath: m['mediaPath'] ?? '',
        likeCount: (m['likeCount'] as num?)?.toInt() ?? 0,
        commentCount: (m['commentCount'] as num?)?.toInt() ?? 0,
        reportCount: (m['reportCount'] as num?)?.toInt() ?? 0,
        createdAt: _ts(m['createdAt']),
        likedByMe: likedByMe,
      );

  Post copyWith({int? likeCount, int? commentCount, bool? likedByMe}) => Post(
        id: id,
        authorId: authorId,
        authorName: authorName,
        authorAvatar: authorAvatar,
        authorRole: authorRole,
        authorOrg: authorOrg,
        text: text,
        mediaType: mediaType,
        mediaUrl: mediaUrl,
        mediaPath: mediaPath,
        likeCount: likeCount ?? this.likeCount,
        commentCount: commentCount ?? this.commentCount,
        reportCount: reportCount,
        createdAt: createdAt,
        likedByMe: likedByMe ?? this.likedByMe,
      );

  @override
  List<Object?> get props => [id, likeCount, commentCount, likedByMe, text, mediaUrl, createdAt];
}

class Comment extends Equatable {
  final String id;
  final String authorId;
  final String authorName;
  final String authorAvatar;
  final String text;
  final DateTime? createdAt;
  const Comment({required this.id, required this.authorId, required this.authorName, this.authorAvatar = '', required this.text, this.createdAt});

  factory Comment.fromMap(String id, Map<String, dynamic> m) => Comment(
        id: id,
        authorId: m['authorId'] ?? '',
        authorName: m['authorName'] ?? m['pseudonym'] ?? '',
        authorAvatar: m['authorAvatar'] ?? '',
        text: m['text'] ?? '',
        createdAt: _ts(m['createdAt']),
      );

  @override
  List<Object?> get props => [id, text, createdAt];
}

// ---------------------------------------------------------------------------
// Groups
// ---------------------------------------------------------------------------

enum GroupRole { owner, admin, member }

GroupRole groupRoleFrom(Object? v) => switch (v) {
      'owner' => GroupRole.owner,
      'admin' => GroupRole.admin,
      _ => GroupRole.member,
    };

const groupTypes = ['College', 'School', 'Office/Company'];

class Group extends Equatable {
  final String id;
  final String name;
  final String type;
  final String ownerId;
  final bool isOpen;
  final bool membersCanPost;
  final int memberCount;
  final DateTime? createdAt;
  const Group({
    required this.id,
    required this.name,
    required this.type,
    required this.ownerId,
    this.isOpen = false,
    this.membersCanPost = false,
    this.memberCount = 0,
    this.createdAt,
  });

  bool get isCampus => type == 'College' || type == 'School';

  factory Group.fromMap(String id, Map<String, dynamic> m) => Group(
        id: id,
        name: m['name'] ?? '',
        type: m['type'] ?? 'Office/Company',
        ownerId: m['ownerId'] ?? '',
        isOpen: m['isOpen'] ?? false,
        membersCanPost: m['membersCanPost'] ?? false,
        memberCount: (m['memberCount'] as num?)?.toInt() ?? 0,
        createdAt: _ts(m['createdAt']),
      );

  @override
  List<Object?> get props => [id, name, type, ownerId, isOpen, membersCanPost, memberCount];
}

class Membership extends Equatable {
  final String groupId;
  final String name;
  final String type;
  final GroupRole role;
  const Membership({required this.groupId, required this.name, required this.type, required this.role});
  factory Membership.fromMap(Map<String, dynamic> m) =>
      Membership(groupId: m['groupId'] ?? '', name: m['name'] ?? '', type: m['type'] ?? '', role: groupRoleFrom(m['role']));
  @override
  List<Object?> get props => [groupId, name, type, role];
}

class GroupMember extends Equatable {
  final String uid;
  final GroupRole role;
  final String name;
  final String avatar;
  const GroupMember({required this.uid, required this.role, required this.name, this.avatar = ''});
  factory GroupMember.fromMap(Map<String, dynamic> m) =>
      GroupMember(uid: m['uid'] ?? '', role: groupRoleFrom(m['role']), name: m['name'] ?? '', avatar: m['avatar'] ?? '');
  @override
  List<Object?> get props => [uid, role, name, avatar];
}

class JoinRequest extends Equatable {
  final String uid;
  final String name;
  final String avatar;
  final DateTime? createdAt;
  const JoinRequest({required this.uid, required this.name, this.avatar = '', this.createdAt});
  factory JoinRequest.fromMap(Map<String, dynamic> m) =>
      JoinRequest(uid: m['uid'] ?? '', name: m['name'] ?? '', avatar: m['avatar'] ?? '', createdAt: _ts(m['createdAt']));
  @override
  List<Object?> get props => [uid, name];
}

class GroupInvite extends Equatable {
  final String groupId;
  final String groupName;
  final String invitedBy;
  final String invitedByName;
  const GroupInvite({required this.groupId, required this.groupName, required this.invitedBy, required this.invitedByName});
  factory GroupInvite.fromMap(Map<String, dynamic> m) => GroupInvite(
      groupId: m['groupId'] ?? '', groupName: m['groupName'] ?? '', invitedBy: m['invitedBy'] ?? '', invitedByName: m['invitedByName'] ?? '');
  @override
  List<Object?> get props => [groupId];
}

class Announcement extends Equatable {
  final String id;
  final String authorId;
  final String authorName;
  final String title;
  final String content;
  final MediaType mediaType;
  final String mediaUrl;
  final DateTime? createdAt;
  const Announcement({
    required this.id,
    required this.authorId,
    required this.authorName,
    required this.title,
    required this.content,
    this.mediaType = MediaType.none,
    this.mediaUrl = '',
    this.createdAt,
  });
  factory Announcement.fromMap(String id, Map<String, dynamic> m) => Announcement(
        id: id,
        authorId: m['authorId'] ?? '',
        authorName: m['authorName'] ?? '',
        title: m['title'] ?? '',
        content: m['content'] ?? '',
        mediaType: mediaFrom(m['mediaType']),
        mediaUrl: m['mediaUrl'] ?? '',
        createdAt: _ts(m['createdAt']),
      );
  @override
  List<Object?> get props => [id, title, content, mediaUrl];
}

const pollCategories = <String, String>{
  'mood': 'Mood Poll',
  'hr_scenario': 'HR Scenario (Anon)',
  'employee_vs_management': 'Management Vote',
  'truth_bomb': 'Truth Bomb',
  'weekly_challenge': 'Weekly Challenge',
};

class Poll extends Equatable {
  final String id;
  final String groupId;
  final String question;
  final String category;
  final List<String> options;
  final Map<String, int> voteCounts;
  final int totalVotes;
  final String imageUrl;
  final String creatorId;
  final bool anonymous;
  final DateTime? createdAt;

  /// Option index the current user voted for, or null.
  final int? myVote;

  const Poll({
    required this.id,
    required this.groupId,
    required this.question,
    required this.category,
    required this.options,
    this.voteCounts = const {},
    this.totalVotes = 0,
    this.imageUrl = '',
    this.creatorId = '',
    this.anonymous = false,
    this.createdAt,
    this.myVote,
  });

  String get categoryLabel => pollCategories[category] ?? category;
  int countFor(int i) => voteCounts['$i'] ?? 0;
  double shareFor(int i) => totalVotes == 0 ? 0 : countFor(i) / totalVotes;

  factory Poll.fromMap(String id, String groupId, Map<String, dynamic> m, {int? myVote}) => Poll(
        id: id,
        groupId: groupId,
        question: m['question'] ?? '',
        category: m['category'] ?? 'mood',
        options: _strs(m['options']),
        voteCounts: _ints(m['voteCounts']),
        totalVotes: (m['totalVotes'] as num?)?.toInt() ?? 0,
        imageUrl: m['imageUrl'] ?? '',
        creatorId: m['creatorId'] ?? '',
        anonymous: m['anonymous'] ?? false,
        createdAt: _ts(m['createdAt']),
        myVote: myVote,
      );

  Poll withVote(int option) {
    final counts = Map<String, int>.from(voteCounts);
    counts['$option'] = (counts['$option'] ?? 0) + 1;
    return Poll(
      id: id,
      groupId: groupId,
      question: question,
      category: category,
      options: options,
      voteCounts: counts,
      totalVotes: totalVotes + 1,
      imageUrl: imageUrl,
      creatorId: creatorId,
      anonymous: anonymous,
      createdAt: createdAt,
      myVote: option,
    );
  }

  @override
  List<Object?> get props => [id, voteCounts, totalVotes, myVote, question];
}

// ---------------------------------------------------------------------------
// Confessions
// ---------------------------------------------------------------------------

/// Reaction keys with their visible labels. Text labelled, no emoji (D.4).
const reactionLabels = <String, String>{
  'laugh': 'Funny',
  'sad': 'Sad',
  'skull': 'Dead',
  'handshake': 'Same',
  'fire': 'Fire',
};

class Confession extends Equatable {
  final String id;
  final String text;
  final String avatarSeed;
  final String posterKey;
  final Map<String, int> reactions;
  final int commentCount;
  final DateTime? createdAt;
  final String? myReaction;

  const Confession({
    required this.id,
    required this.text,
    this.avatarSeed = '',
    this.posterKey = '',
    this.reactions = const {},
    this.commentCount = 0,
    this.createdAt,
    this.myReaction,
  });

  factory Confession.fromMap(String id, Map<String, dynamic> m, {String? myReaction}) => Confession(
        id: id,
        text: m['text'] ?? '',
        avatarSeed: m['avatarSeed'] ?? '',
        posterKey: m['posterKey'] ?? '',
        reactions: _ints(m['reactions']),
        commentCount: (m['commentCount'] as num?)?.toInt() ?? 0,
        createdAt: _ts(m['createdAt']),
        myReaction: myReaction,
      );

  /// Apply a local reaction change so the UI updates immediately.
  Confession react(String type) {
    final r = Map<String, int>.from(reactions);
    String? next = type;
    if (myReaction != null) r[myReaction!] = ((r[myReaction!] ?? 1) - 1).clamp(0, 1 << 30);
    if (myReaction == type) {
      next = null;
    } else {
      r[type] = (r[type] ?? 0) + 1;
    }
    return Confession(
        id: id, text: text, avatarSeed: avatarSeed, posterKey: posterKey, reactions: r, commentCount: commentCount, createdAt: createdAt, myReaction: next);
  }

  @override
  List<Object?> get props => [id, reactions, commentCount, myReaction, text];
}

class SavedConfession extends Equatable {
  final String id;
  final String text;
  final DateTime? createdAt;
  const SavedConfession({required this.id, required this.text, this.createdAt});
  @override
  List<Object?> get props => [id];
}

// ---------------------------------------------------------------------------
// Chat and friends
// ---------------------------------------------------------------------------

String chatIdFor(String a, String b) => (a.compareTo(b) < 0) ? '${a}_$b' : '${b}_$a';

class Chat extends Equatable {
  final String id;
  final List<String> participants;
  final String lastMessage;
  final DateTime? lastMessageAt;
  final String lastSenderId;
  final Map<String, int> unread;
  const Chat({
    required this.id,
    required this.participants,
    this.lastMessage = '',
    this.lastMessageAt,
    this.lastSenderId = '',
    this.unread = const {},
  });

  /// The other participant, resolved from the participants array (MS-04).
  String otherOf(String me) => participants.firstWhere((p) => p != me, orElse: () => me);
  int unreadFor(String me) => unread[me] ?? 0;

  factory Chat.fromMap(String id, Map<String, dynamic> m) => Chat(
        id: id,
        participants: _strs(m['participants']),
        lastMessage: m['lastMessage'] ?? '',
        lastMessageAt: _ts(m['lastMessageAt']),
        lastSenderId: m['lastSenderId'] ?? '',
        unread: _ints(m['unread']),
      );
  @override
  List<Object?> get props => [id, lastMessage, lastMessageAt, unread];
}

enum MessageType { text, emoji, image, system, call }

enum SendState { sent, pending, failed }

class ChatMessage extends Equatable {
  final String id;
  final String senderId;
  final MessageType type;
  final String text;
  final String imageUrl;
  final bool seen;
  final DateTime? createdAt;
  final SendState sendState;

  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.type,
    this.text = '',
    this.imageUrl = '',
    this.seen = false,
    this.createdAt,
    this.sendState = SendState.sent,
  });

  factory ChatMessage.fromMap(String id, Map<String, dynamic> m, {bool pending = false}) => ChatMessage(
        id: id,
        senderId: m['senderId'] ?? '',
        type: MessageType.values.firstWhere((t) => t.name == m['type'], orElse: () => MessageType.text),
        text: m['text'] ?? '',
        imageUrl: m['imageUrl'] ?? '',
        seen: m['seen'] ?? false,
        createdAt: _ts(m['createdAt']),
        sendState: pending ? SendState.pending : SendState.sent,
      );

  ChatMessage copyWith({SendState? sendState, bool? seen}) => ChatMessage(
      id: id,
      senderId: senderId,
      type: type,
      text: text,
      imageUrl: imageUrl,
      seen: seen ?? this.seen,
      createdAt: createdAt,
      sendState: sendState ?? this.sendState);

  @override
  List<Object?> get props => [id, seen, sendState, text, imageUrl];
}

enum RequestStatus { pending, accepted, declined }

class FriendRequest extends Equatable {
  final String id;
  final String from;
  final String to;
  final String fromName;
  final String fromAvatar;
  final RequestStatus status;
  final DateTime? createdAt;
  const FriendRequest({
    required this.id,
    required this.from,
    required this.to,
    required this.fromName,
    this.fromAvatar = '',
    this.status = RequestStatus.pending,
    this.createdAt,
  });
  factory FriendRequest.fromMap(String id, Map<String, dynamic> m) => FriendRequest(
        id: id,
        from: m['from'] ?? '',
        to: m['to'] ?? '',
        fromName: m['fromName'] ?? '',
        fromAvatar: m['fromAvatar'] ?? '',
        status: RequestStatus.values.firstWhere((s) => s.name == m['status'], orElse: () => RequestStatus.pending),
        createdAt: _ts(m['createdAt']),
      );
  @override
  List<Object?> get props => [id, status];
}

/// Relationship between the signed-in user and another user.
enum Relation { self, none, friends, requestSent, requestReceived, blocked }

// ---------------------------------------------------------------------------
// Notifications, drafts, calls
// ---------------------------------------------------------------------------

class AppNotification extends Equatable {
  final String id;
  final String type;
  final String title;
  final String body;
  final Map<String, String> data;
  final bool read;
  final DateTime? createdAt;
  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    this.data = const {},
    this.read = false,
    this.createdAt,
  });
  factory AppNotification.fromMap(String id, Map<String, dynamic> m) => AppNotification(
        id: id,
        type: m['type'] ?? '',
        title: m['title'] ?? '',
        body: m['body'] ?? '',
        data: (m['data'] is Map) ? (m['data'] as Map).map((k, v) => MapEntry('$k', '$v')) : const {},
        read: m['read'] ?? false,
        createdAt: _ts(m['createdAt']),
      );
  AppNotification markRead() =>
      AppNotification(id: id, type: type, title: title, body: body, data: data, read: true, createdAt: createdAt);
  @override
  List<Object?> get props => [id, read];
}

class MailDraft extends Equatable {
  final String id;
  final String originalText;
  final String refinedText;
  final String tone;
  final String category;
  final DateTime? updatedAt;
  const MailDraft({
    required this.id,
    required this.originalText,
    required this.refinedText,
    required this.tone,
    this.category = 'general',
    this.updatedAt,
  });
  factory MailDraft.fromMap(String id, Map<String, dynamic> m) => MailDraft(
        id: id,
        originalText: m['originalText'] ?? '',
        refinedText: m['refinedText'] ?? '',
        tone: m['tone'] ?? '',
        category: m['category'] ?? 'general',
        updatedAt: _ts(m['updatedAt']),
      );
  Map<String, dynamic> toMap() =>
      {'originalText': originalText, 'refinedText': refinedText, 'tone': tone, 'category': category};
  @override
  List<Object?> get props => [id, refinedText, tone, updatedAt];
}

class GeneratedEmail extends Equatable {
  final String tone;
  final String text;
  const GeneratedEmail(this.tone, this.text);
  @override
  List<Object?> get props => [tone, text];
}

class MailResult extends Equatable {
  final String category;
  final List<GeneratedEmail> emails;

  /// True when the server failed and local templates were used (SM-10).
  final bool fromFallback;
  const MailResult({required this.category, required this.emails, this.fromFallback = false});
  @override
  List<Object?> get props => [category, emails, fromFallback];
}

enum CallStatus { ringing, accepted, declined, ended, missed }

class CallSession extends Equatable {
  final String id;
  final String callerId;
  final String callerName;
  final String callerAvatar;
  final String calleeId;
  final String chatId;
  final String channel;
  final bool isVideo;
  final CallStatus status;
  final DateTime? createdAt;
  const CallSession({
    required this.id,
    required this.callerId,
    required this.callerName,
    this.callerAvatar = '',
    required this.calleeId,
    required this.chatId,
    required this.channel,
    required this.isVideo,
    this.status = CallStatus.ringing,
    this.createdAt,
  });
  factory CallSession.fromMap(String id, Map<String, dynamic> m) => CallSession(
        id: id,
        callerId: m['callerId'] ?? '',
        callerName: m['callerName'] ?? '',
        callerAvatar: m['callerAvatar'] ?? '',
        calleeId: m['calleeId'] ?? '',
        chatId: m['chatId'] ?? '',
        channel: m['channel'] ?? id,
        isVideo: m['isVideo'] ?? false,
        status: CallStatus.values.firstWhere((s) => s.name == m['status'], orElse: () => CallStatus.ringing),
        createdAt: _ts(m['createdAt']),
      );
  CallSession withStatus(CallStatus s) => CallSession(
      id: id,
      callerId: callerId,
      callerName: callerName,
      callerAvatar: callerAvatar,
      calleeId: calleeId,
      chatId: chatId,
      channel: channel,
      isVideo: isVideo,
      status: s,
      createdAt: createdAt);
  @override
  List<Object?> get props => [id, status];
}

class CallToken {
  final String appId;
  final String token;
  final String channel;
  final int uid;
  const CallToken({required this.appId, required this.token, required this.channel, required this.uid});
}

/// A page of results with an opaque cursor for the next page.
class Paged<T> {
  final List<T> items;
  final Object? cursor;
  final bool hasMore;
  const Paged(this.items, {this.cursor, this.hasMore = false});
}
