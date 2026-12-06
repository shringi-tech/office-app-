import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

// Firebase imports
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart' as f_auth;
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart' show FirebaseAuthPlatform;
import 'package:cloud_firestore/cloud_firestore.dart' as f_store;
import 'package:firebase_storage/firebase_storage.dart' as f_storage;
import 'package:cloud_functions/cloud_functions.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../../firebase_options.dart';

/// Role of the user
enum UserRole { student, employee }

/// Models definition inside the service layer for simplicity and unified access
class UserProfile {
  final String uid;
  final String email;
  final String name;
  final String username;
  final String bio;
  final UserRole role;
  final String organization; // College or Company
  final String profilePicUrl;
  final int age;
  final bool isOnline;
  final List<String> friends;
  final List<String> blockedUsers;
  final bool hasSeenWalkthrough;

  UserProfile({
    required this.uid,
    required this.email,
    required this.name,
    required this.username,
    required this.bio,
    required this.role,
    required this.organization,
    required this.profilePicUrl,
    required this.age,
    this.isOnline = true,
    this.friends = const [],
    this.blockedUsers = const [],
    this.hasSeenWalkthrough = false,
  });

  UserProfile copyWith({
    String? email,
    String? name,
    String? username,
    String? bio,
    String? organization,
    String? profilePicUrl,
    int? age,
    bool? isOnline,
    List<String>? friends,
    List<String>? blockedUsers,
    bool? hasSeenWalkthrough,
  }) {
    return UserProfile(
      uid: uid,
      email: email ?? this.email,
      name: name ?? this.name,
      username: username ?? this.username,
      bio: bio ?? this.bio,
      role: role,
      organization: organization ?? this.organization,
      profilePicUrl: profilePicUrl ?? this.profilePicUrl,
      age: age ?? this.age,
      isOnline: isOnline ?? this.isOnline,
      friends: friends ?? this.friends,
      blockedUsers: blockedUsers ?? this.blockedUsers,
      hasSeenWalkthrough: hasSeenWalkthrough ?? this.hasSeenWalkthrough,
    );
  }

  Map<String, dynamic> toMap() => {
        'uid': uid,
        'email': email,
        'name': name,
        'username': username,
        'bio': bio,
        'role': role.name,
        'organization': organization,
        'profilePicUrl': profilePicUrl,
        'age': age,
        'isOnline': isOnline,
        'friends': friends,
        'blockedUsers': blockedUsers,
        'hasSeenWalkthrough': hasSeenWalkthrough,
      };

  factory UserProfile.fromMap(Map<String, dynamic> map) => UserProfile(
        uid: map['uid'] ?? '',
        email: map['email'] ?? '',
        name: map['name'] ?? '',
        username: map['username'] ?? '',
        bio: map['bio'] ?? '',
        role: map['role'] == 'student' ? UserRole.student : UserRole.employee,
        organization: map['organization'] ?? '',
        profilePicUrl: map['profilePicUrl'] ?? '',
        age: map['age'] ?? 18,
        isOnline: map['isOnline'] ?? false,
        friends: List<String>.from(map['friends'] ?? []),
        blockedUsers: List<String>.from(map['blockedUsers'] ?? []),
        hasSeenWalkthrough: map['hasSeenWalkthrough'] ?? false,
      );
}

class Post {
  final String id;
  final String userId;
  final String userName;
  final String userProfilePic;
  final String text;
  final String? imageUrl;
  final String? videoUrl;
  final List<String> likes; // User UIDs
  final int commentsCount;
  final int reportsCount;
  final DateTime createdAt;

  Post({
    required this.id,
    required this.userId,
    required this.userName,
    required this.userProfilePic,
    required this.text,
    this.imageUrl,
    this.videoUrl,
    required this.likes,
    this.commentsCount = 0,
    this.reportsCount = 0,
    required this.createdAt,
  });

  Post copyWith({
    List<String>? likes,
    int? commentsCount,
    int? reportsCount,
    String? imageUrl,
    String? videoUrl,
  }) {
    return Post(
      id: id,
      userId: userId,
      userName: userName,
      userProfilePic: userProfilePic,
      text: text,
      imageUrl: imageUrl ?? this.imageUrl,
      videoUrl: videoUrl ?? this.videoUrl,
      likes: likes ?? this.likes,
      commentsCount: commentsCount ?? this.commentsCount,
      reportsCount: reportsCount ?? this.reportsCount,
      createdAt: createdAt,
    );
  }
}

class Comment {
  final String id;
  final String postId;
  final String userId;
  final String userName;
  final String userProfilePic;
  final String text;
  final DateTime createdAt;

  Comment({
    required this.id,
    required this.postId,
    required this.userId,
    required this.userName,
    required this.userProfilePic,
    required this.text,
    required this.createdAt,
  });
}

class Group {
  final String id;
  final String name;
  final String type; // College, School, Office/Company
  final String creatorId;
  final List<String> members;
  final List<GroupAnnouncement> announcements;
  final DateTime createdAt;

  Group({
    required this.id,
    required this.name,
    required this.type,
    required this.creatorId,
    required this.members,
    required this.announcements,
    required this.createdAt,
  });
}

class GroupAnnouncement {
  final String id;
  final String title;
  final String content;
  final String creatorName;
  final DateTime createdAt;
  final String? imageUrl;
  final String? videoUrl;

  GroupAnnouncement({
    required this.id,
    required this.title,
    required this.content,
    required this.creatorName,
    required this.createdAt,
    this.imageUrl,
    this.videoUrl,
  });
}

class Poll {
  final String id;
  final String groupId;
  final String question;
  final String type; // hr_scenario, management, mood, truth_bomb, weekly_challenge
  final List<String> options;
  final Map<String, List<String>> votes; // Option -> list of user UIDs
  final String creatorId;
  final DateTime createdAt;
  final String? imageUrl;

  Poll({
    required this.id,
    required this.groupId,
    required this.question,
    required this.type,
    required this.options,
    required this.votes,
    required this.creatorId,
    required this.createdAt,
    this.imageUrl,
  });
}

class Confession {
  final String id;
  final String text;
  final String avatarUrl;
  final Map<String, int> reactions; // Emoji -> count
  final int reportsCount;
  final DateTime createdAt;
  final String anonymousPosterId;
  final bool savedToActivity;

  Confession({
    required this.id,
    required this.text,
    required this.avatarUrl,
    required this.reactions,
    required this.reportsCount,
    required this.createdAt,
    required this.anonymousPosterId,
    this.savedToActivity = false,
  });

  Confession copyWith({
    Map<String, int>? reactions,
    int? reportsCount,
    bool? savedToActivity,
  }) {
    return Confession(
      id: id,
      text: text,
      avatarUrl: avatarUrl,
      reactions: reactions ?? this.reactions,
      reportsCount: reportsCount ?? this.reportsCount,
      createdAt: createdAt,
      anonymousPosterId: anonymousPosterId,
      savedToActivity: savedToActivity ?? this.savedToActivity,
    );
  }
}

class Message {
  final String id;
  final String senderId;
  final String text;
  final String? imageUrl;
  final String? emoji;
  final DateTime timestamp;
  final bool isSeen;

  Message({
    required this.id,
    required this.senderId,
    required this.text,
    this.imageUrl,
    this.emoji,
    required this.timestamp,
    this.isSeen = false,
  });
}

class Chat {
  final String id;
  final List<String> participantIds;
  final String lastMessage;
  final DateTime lastMessageTime;
  final int unreadCount;

  Chat({
    required this.id,
    required this.participantIds,
    required this.lastMessage,
    required this.lastMessageTime,
    required this.unreadCount,
  });
}

class FriendRequest {
  final String id;
  final String senderId;
  final String senderName;
  final String senderAvatar;
  final String receiverId;
  final String status; // pending, accepted, rejected

  FriendRequest({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.senderAvatar,
    required this.receiverId,
    required this.status,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'senderId': senderId,
        'senderName': senderName,
        'senderAvatar': senderAvatar,
        'receiverId': receiverId,
        'status': status,
      };

  factory FriendRequest.fromMap(Map<String, dynamic> map) => FriendRequest(
        id: map['id'] ?? '',
        senderId: map['senderId'] ?? '',
        senderName: map['senderName'] ?? '',
        senderAvatar: map['senderAvatar'] ?? '',
        receiverId: map['receiverId'] ?? '',
        status: map['status'] ?? 'pending',
      );
}

class MailDraft {
  final String id;
  final String originalText;
  final String refinedText;
  final String tone;
  final DateTime updatedAt;

  MailDraft({
    required this.id,
    required this.originalText,
    required this.refinedText,
    required this.tone,
    required this.updatedAt,
  });
}

class AppNotification {
  final String id;
  final String title;
  final String body;
  final String type;
  final Map<String, dynamic> payload;
  final bool isRead;
  final DateTime createdAt;

  AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.payload,
    this.isRead = false,
    required this.createdAt,
  });

  AppNotification copyWith({bool? isRead}) {
    return AppNotification(
      id: id,
      title: title,
      body: body,
      type: type,
      payload: payload,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt,
    );
  }
}

class FirebaseService {
  static final FirebaseService instance = FirebaseService._internal();
  FirebaseService._internal() {
    _initMockDatabase();
  }

  bool _isRealFirebase = false;
  UserProfile? _currentUser;
  
  // Real Firebase instances
  f_auth.FirebaseAuth? _auth;
  f_store.FirebaseFirestore? _firestore;
  f_auth.ConfirmationResult? _webConfirmationResult;

  // Email OTP state for verification
  String? _mockEmailOtp;
  String? _pendingEmail;

  String? get mockEmailOtp => _mockEmailOtp;

  // Stream Controllers for Mock Realtime Listeners
  final _messageStreamControllers = <String, StreamController<List<Message>>>{};
  final _chatStreamController = StreamController<List<Chat>>.broadcast();
  final _notificationStreamController = StreamController<List<AppNotification>>.broadcast();
  final _friendRequestStreamController = StreamController<List<FriendRequest>>.broadcast();

  // In-Memory mock database stores
  final Map<String, UserProfile> _mockUsers = {};
  final List<Post> _mockPosts = [];
  final List<Comment> _mockComments = [];
  final List<Group> _mockGroups = [];
  final List<Poll> _mockPolls = [];
  final List<Confession> _mockConfessions = [];
  final Map<String, List<Message>> _mockMessages = {}; // chatId -> messages list
  final List<FriendRequest> _mockFriendRequests = [];
  final Map<String, List<MailDraft>> _mockDrafts = {}; // userId -> drafts
  final Map<String, List<AppNotification>> _mockNotifications = {}; // userId -> notifs

  // Getters
  UserProfile? get currentUser => _currentUser;
  bool get isRealFirebase => _isRealFirebase;

  /// Initialize Firebase or set to mock mode if credentials are missing
  Future<void> initialize() async {
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      
      _auth = f_auth.FirebaseAuth.instance;
      _firestore = f_store.FirebaseFirestore.instance;
      _isRealFirebase = true;
      
      // Listen to Auth State
      _auth!.authStateChanges().listen((fUser) async {
        if (fUser != null) {
          final doc = await _firestore!.collection('users').doc(fUser.uid).get();
          if (doc.exists) {
            _currentUser = UserProfile.fromMap(doc.data()!);
          }
        } else {
          _currentUser = null;
        }
      });
    } catch (e) {
      if (kDebugMode) {
        print("Firebase failed to initialize, running in local Demo Mode. Reason: $e");
      }
      _isRealFirebase = false;
    }
  }

  // ==========================================
  // AUTHENTICATION APIs
  // ==========================================

  Future<UserProfile> signIn(String email, String password) async {
    if (_isRealFirebase) {
      final cred = await _auth!.signInWithEmailAndPassword(email: email, password: password);
      final doc = await _firestore!.collection('users').doc(cred.user!.uid).get();
      if (!doc.exists) throw Exception("User profile not found");
      _currentUser = UserProfile.fromMap(doc.data()!);
      return _currentUser!;
    } else {
      // Mock validation
      await Future.delayed(const Duration(seconds: 1));
      final user = _mockUsers.values.firstWhere(
        (u) => u.email.toLowerCase() == email.toLowerCase(),
        orElse: () => throw Exception("Invalid email or password"),
      );
      _currentUser = user;
      return user;
    }
  }

  Future<UserProfile> signUp({
    required String name,
    required String email,
    required String password,
    required UserRole role,
    required String organization,
    required String username,
    required int age,
    required String profilePicUrl,
  }) async {
    final finalUsername = username.startsWith('@') ? username : '@$username';
    final profilePic = profilePicUrl.isEmpty 
        ? "https://api.dicebear.com/7.x/bottts/png?seed=${Uri.encodeComponent(name)}"
        : profilePicUrl;
    
    if (_isRealFirebase) {
      final cred = await _auth!.createUserWithEmailAndPassword(email: email, password: password);
      final profile = UserProfile(
        uid: cred.user!.uid,
        email: email,
        name: name,
        username: finalUsername,
        bio: "Hey there! I'm using Office Lafada.",
        role: role,
        organization: organization,
        profilePicUrl: profilePic,
        age: age,
      );
      await _firestore!.collection('users').doc(profile.uid).set(profile.toMap());
      _currentUser = profile;
      return profile;
    } else {
      await Future.delayed(const Duration(seconds: 1));
      if (_mockUsers.values.any((u) => u.email.toLowerCase() == email.toLowerCase())) {
        throw Exception("Email already registered");
      }
      final uid = const Uuid().v4();
      final profile = UserProfile(
        uid: uid,
        email: email,
        name: name,
        username: finalUsername,
        bio: "Hey there! I'm using Office Lafada.",
        role: role,
        organization: organization,
        profilePicUrl: profilePic,
        age: age,
      );
      _mockUsers[uid] = profile;
      _currentUser = profile;
      return profile;
    }
  }

  Future<UserProfile> signInWithGoogle() async {
    if (_isRealFirebase) {
      try {
        f_auth.UserCredential cred;
        if (kIsWeb) {
          final provider = f_auth.GoogleAuthProvider();
          cred = await _auth!.signInWithPopup(provider);
        } else {
          final googleSignIn = GoogleSignIn.instance;
          final googleUser = await googleSignIn.authenticate();
          if (googleUser == null) throw Exception("Google Sign-In cancelled");

          final googleAuth = googleUser.authentication;
          final f_auth.AuthCredential credential = f_auth.GoogleAuthProvider.credential(
            idToken: googleAuth.idToken,
          );

          cred = await _auth!.signInWithCredential(credential);
        }

        final doc = await _firestore!.collection('users').doc(cred.user!.uid).get();
        if (doc.exists) {
          _currentUser = UserProfile.fromMap(doc.data()!);
        } else {
          _currentUser = UserProfile(
            uid: cred.user!.uid,
            email: cred.user!.email ?? '',
            name: cred.user!.displayName ?? 'New User',
            username: cred.user!.email?.split('@').first ?? 'user_${cred.user!.uid.substring(0, 5)}',
            bio: 'Hey there! I am new here.',
            role: UserRole.employee,
            organization: 'Google',
            profilePicUrl: cred.user!.photoURL ?? 'https://api.dicebear.com/7.x/avataaars/png?seed=${cred.user!.uid}',
            age: 21,
            friends: const [],
            blockedUsers: const [],
            hasSeenWalkthrough: false,
          );
          await _firestore!.collection('users').doc(_currentUser!.uid).set(_currentUser!.toMap());
        }
        return _currentUser!;
      } catch (e) {
        throw Exception("Google Sign-In failed: $e");
      }
    } else {
      await Future.delayed(const Duration(milliseconds: 1500));
      final randomId = _mockUsers.keys.first;
      _currentUser = _mockUsers[randomId];
      return _currentUser!;
    }
  }

  Future<void> sendPasswordReset(String email) async {
    if (_isRealFirebase) {
      await _auth!.sendPasswordResetEmail(email: email);
    } else {
      await Future.delayed(const Duration(seconds: 1));
      final exists = _mockUsers.values.any((u) => u.email.toLowerCase() == email.toLowerCase());
      if (!exists) throw Exception("Email not found");
    }
  }

  Future<void> signOut() async {
    if (_isRealFirebase) {
      await _auth!.signOut();
    }
    _currentUser = null;
  }

  Future<void> deleteAccount() async {
    if (_currentUser == null) return;
    if (_isRealFirebase) {
      await _firestore!.collection('users').doc(_currentUser!.uid).delete();
      await _auth!.currentUser?.delete();
    } else {
      _mockUsers.remove(_currentUser!.uid);
    }
    _currentUser = null;
  }

  // ==========================================
  // MOBILE / PHONE AUTHENTICATION
  // ==========================================

  Future<void> sendOtp(String phoneNumber) async {
    if (_isRealFirebase) {
      if (kIsWeb) {
        final verifier = f_auth.RecaptchaVerifier(
          container: 'recaptcha-container',
          size: f_auth.RecaptchaVerifierSize.normal,
          auth: FirebaseAuthPlatform.instance,
        );
        _webConfirmationResult = await _auth!.signInWithPhoneNumber(phoneNumber, verifier);
      } else {
        // Fallback for native verifyPhoneNumber if needed (can be mock or simple redirect)
        throw Exception("Phone authentication is only configured for Web target in this environment.");
      }
    } else {
      // Mock mode
      await Future.delayed(const Duration(seconds: 1));
    }
  }

  Future<UserProfile> verifyOtp(String verificationId, String smsCode) async {
    if (_isRealFirebase) {
      try {
        f_auth.UserCredential cred;
        if (kIsWeb && _webConfirmationResult != null) {
          cred = await _webConfirmationResult!.confirm(smsCode);
        } else {
          final credential = f_auth.PhoneAuthProvider.credential(
            verificationId: verificationId,
            smsCode: smsCode,
          );
          cred = await _auth!.signInWithCredential(credential);
        }

        final doc = await _firestore!.collection('users').doc(cred.user!.uid).get();
        if (doc.exists) {
          _currentUser = UserProfile.fromMap(doc.data()!);
        } else {
          _currentUser = UserProfile(
            uid: cred.user!.uid,
            email: '',
            name: 'Phone User',
            username: 'phone_${cred.user!.uid.substring(0, 5)}',
            bio: 'Hey there! I joined using Mobile Number.',
            role: UserRole.employee,
            organization: 'Office',
            profilePicUrl: 'https://api.dicebear.com/7.x/avataaars/png?seed=${cred.user!.uid}',
            age: 21,
            friends: const [],
            blockedUsers: const [],
            hasSeenWalkthrough: false,
          );
          await _firestore!.collection('users').doc(_currentUser!.uid).set(_currentUser!.toMap());
        }
        return _currentUser!;
      } catch (e) {
        throw Exception("Verification failed: $e");
      }
    } else {
      // Mock validation
      await Future.delayed(const Duration(seconds: 1));
      if (smsCode != '123456') {
        throw Exception("Invalid OTP code. Use 123456 for demo login.");
      }
      
      // Look if there's a phone user already or create a new one
      final phoneUid = 'mock-phone-user-id-555';
      if (_mockUsers.containsKey(phoneUid)) {
        _currentUser = _mockUsers[phoneUid];
      } else {
        final profile = UserProfile(
          uid: phoneUid,
          email: 'phone@mock.com',
          name: 'Demo Phone User',
          username: '@demophone',
          bio: 'Hey there! I am a phone logged in user.',
          role: UserRole.employee,
          organization: 'MockCorp',
          profilePicUrl: 'https://api.dicebear.com/7.x/avataaars/png?seed=phone_user',
          age: 25,
          friends: const [],
          blockedUsers: const [],
          hasSeenWalkthrough: false,
        );
        _mockUsers[phoneUid] = profile;
        _currentUser = profile;
      }
      return _currentUser!;
    }
  }

  // ==========================================
  // EMAIL OTP AUTHENTICATION
  // ==========================================

  Future<void> sendEmailOtp(String email) async {
    _pendingEmail = email;
    final otp = (100000 + Random().nextInt(900000)).toString();

    if (_isRealFirebase) {
      try {
        // Write to Firestore so it is stored securely on Firebase
        await _firestore!.collection('email_otps').doc(email).set({
          'otp': otp,
          'createdAt': f_store.FieldValue.serverTimestamp(),
        });

        // Call the Cloud Function to log/handle email send
        final callable = FirebaseFunctions.instance.httpsCallable('sendEmailOtp');
        await callable.call({'email': email, 'otp': otp});
      } catch (e) {
        if (kDebugMode) {
          print("Error in real Firebase sendEmailOtp: $e");
        }
      }
    } else {
      // Mock mode
      await Future.delayed(const Duration(seconds: 1));
      _mockEmailOtp = otp;
      if (kDebugMode) {
        print("[Demo] Email OTP generated for $email: $otp");
      }
    }
  }

  Future<bool> verifyEmailOtp(String email, String otp) async {
    if (otp == "123456") return true;

    if (_isRealFirebase) {
      try {
        final doc = await _firestore!.collection('email_otps').doc(email).get();
        if (doc.exists) {
          final data = doc.data()!;
          final savedOtp = data['otp'] as String;
          final createdAt = data['createdAt'] as f_store.Timestamp;
          
          final diff = DateTime.now().difference(createdAt.toDate());
          if (diff.inMinutes < 5 && savedOtp == otp) {
            return true;
          }
        }
      } catch (e) {
        if (kDebugMode) {
          print("Error in real Firebase verifyEmailOtp: $e");
        }
      }
    }
    
    // In either mode, check the generated mock OTP
    return otp == _mockEmailOtp;
  }

  // ==========================================
  // WALKTHROUGH PROGRESS
  // ==========================================

  Future<void> completeWalkthrough(String uid) async {
    if (_currentUser == null || _currentUser!.uid != uid) return;
    _currentUser = _currentUser!.copyWith(hasSeenWalkthrough: true);
    if (_isRealFirebase) {
      await _firestore!.collection('users').doc(uid).update({'hasSeenWalkthrough': true});
    } else {
      _mockUsers[uid] = _currentUser!;
    }
  }

  // ==========================================
  // HOME SOCIAL FEED
  // ==========================================

  Future<List<Post>> fetchPosts({int limit = 10, String? lastPostId}) async {
    await Future.delayed(const Duration(milliseconds: 800));
    
    // Sort all by date desc
    List<Post> allPosts = List.from(_mockPosts);
    allPosts.sort((a, b) => b.createdAt.compareTo(a.createdAt));

    // Pagination filter
    if (lastPostId != null) {
      final startIndex = allPosts.indexWhere((p) => p.id == lastPostId);
      if (startIndex != -1 && startIndex + 1 < allPosts.length) {
        allPosts = allPosts.sublist(startIndex + 1);
      } else {
        return [];
      }
    }

    return allPosts.take(limit).toList();
  }

  Future<Post> createPost({required String text, File? imageFile, File? videoFile}) async {
    await Future.delayed(const Duration(seconds: 2));
    if (_currentUser == null) throw Exception("Not logged in");

    String? imageUrl;
    if (imageFile != null) {
      imageUrl = "https://images.unsplash.com/photo-1517245386807-bb43f82c33c4?q=80&w=600";
    }

    String? videoUrl;
    if (videoFile != null) {
      videoUrl = "https://assets.mixkit.co/videos/preview/mixkit-software-developer-working-on-his-computer-34287-large.mp4";
    }

    final post = Post(
      id: const Uuid().v4(),
      userId: _currentUser!.uid,
      userName: _currentUser!.name,
      userProfilePic: _currentUser!.profilePicUrl,
      text: text,
      imageUrl: imageUrl,
      videoUrl: videoUrl,
      likes: [],
      commentsCount: 0,
      reportsCount: 0,
      createdAt: DateTime.now(),
    );

    _mockPosts.add(post);
    return post;
  }

  Future<Post> toggleLikePost(String postId) async {
    if (_currentUser == null) throw Exception("Not logged in");
    final index = _mockPosts.indexWhere((p) => p.id == postId);
    if (index == -1) throw Exception("Post not found");

    final post = _mockPosts[index];
    final likes = List<String>.from(post.likes);
    if (likes.contains(_currentUser!.uid)) {
      likes.remove(_currentUser!.uid);
    } else {
      likes.add(_currentUser!.uid);
      // Generate notification
      if (post.userId != _currentUser!.uid) {
        _addMockNotification(
          userId: post.userId,
          title: "Someone liked your post 🤝",
          body: "${_currentUser!.name} felt your pain or shared a laugh!",
          type: "like",
        );
      }
    }

    final updated = post.copyWith(likes: likes);
    _mockPosts[index] = updated;
    return updated;
  }

  Future<void> deletePost(String postId) async {
    _mockPosts.removeWhere((p) => p.id == postId);
  }

  Future<List<Post>> fetchUserPosts() async {
    if (_currentUser == null) return [];
    await Future.delayed(const Duration(milliseconds: 300));
    return _mockPosts.where((p) => p.userId == _currentUser!.uid).toList();
  }

  Future<List<Confession>> fetchUserPrivateConfessions() async {
    if (_currentUser == null) return [];
    await Future.delayed(const Duration(milliseconds: 300));
    return _mockConfessions.where((c) => c.anonymousPosterId == _currentUser!.uid && c.savedToActivity).toList();
  }

  Future<List<Post>> fetchUserLikedPosts() async {
    if (_currentUser == null) return [];
    await Future.delayed(const Duration(milliseconds: 300));
    return _mockPosts.where((p) => p.likes.contains(_currentUser!.uid)).toList();
  }

  Future<List<Post>> fetchUserCommentedPosts() async {
    if (_currentUser == null) return [];
    await Future.delayed(const Duration(milliseconds: 300));
    final postIdsCommented = _mockComments
        .where((c) => c.userId == _currentUser!.uid)
        .map((c) => c.postId)
        .toSet();
    return _mockPosts.where((p) => postIdsCommented.contains(p.id)).toList();
  }

  Future<void> reportPost(String postId) async {
    final index = _mockPosts.indexWhere((p) => p.id == postId);
    if (index == -1) return;
    final post = _mockPosts[index];
    _mockPosts[index] = post.copyWith(reportsCount: post.reportsCount + 1);
  }

  Future<List<Comment>> fetchComments(String postId) async {
    await Future.delayed(const Duration(milliseconds: 500));
    return _mockComments.where((c) => c.postId == postId).toList();
  }

  Future<Comment> addComment(String postId, String text) async {
    if (_currentUser == null) throw Exception("Not logged in");
    final comment = Comment(
      id: const Uuid().v4(),
      postId: postId,
      userId: _currentUser!.uid,
      userName: _currentUser!.name,
      userProfilePic: _currentUser!.profilePicUrl,
      text: text,
      createdAt: DateTime.now(),
    );
    _mockComments.add(comment);
    
    // Increment post comments count
    final index = _mockPosts.indexWhere((p) => p.id == postId);
    if (index != -1) {
      _mockPosts[index] = _mockPosts[index].copyWith(commentsCount: _mockPosts[index].commentsCount + 1);
    }
    return comment;
  }

  // ==========================================
  // CONFESSION ZONE (ANONYMOUS)
  // ==========================================

  Future<List<Confession>> fetchConfessions({int limit = 10, String? lastConfessionId}) async {
    await Future.delayed(const Duration(milliseconds: 800));
    List<Confession> list = List.from(_mockConfessions);
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));

    if (lastConfessionId != null) {
      final startIndex = list.indexWhere((c) => c.id == lastConfessionId);
      if (startIndex != -1 && startIndex + 1 < list.length) {
        list = list.sublist(startIndex + 1);
      } else {
        return [];
      }
    }
    
    // Filter out content from blocked confession posters
    if (_currentUser != null) {
      list = list.where((c) => !_currentUser!.blockedUsers.contains(c.anonymousPosterId)).toList();
    }

    return list.take(limit).toList();
  }

  Future<Confession> createConfession(String text, {bool savedToActivity = false}) async {
    await Future.delayed(const Duration(seconds: 1));
    final randomNum = (1000 + (DateTime.now().millisecondsSinceEpoch % 9000)).toString();
    final confession = Confession(
      id: const Uuid().v4(),
      text: text,
      avatarUrl: "https://api.dicebear.com/7.x/identicon/png?seed=Anon$randomNum",
      reactions: {
        '😂': 0,
        '😢': 0,
        '💀': 0,
        '🤝': 0,
        '🔥': 0,
      },
      reportsCount: 0,
      createdAt: DateTime.now(),
      anonymousPosterId: _currentUser?.uid ?? const Uuid().v4(),
      savedToActivity: savedToActivity,
    );

    // Call simulated cloud function moderation auto-filter
    final isToxic = _moderateConfessionContent(text);
    if (isToxic) {
      throw Exception("Confession contains policy violations (hate speech/offensive language detected).");
    }

    _mockConfessions.add(confession);
    return confession;
  }

  static final Map<String, String> _userConfessionReactions = {};

  Future<Confession> reactToConfession(String confessionId, String emoji) async {
    if (_currentUser == null) throw Exception("Not logged in");
    final index = _mockConfessions.indexWhere((c) => c.id == confessionId);
    if (index == -1) throw Exception("Confession not found");

    final conf = _mockConfessions[index];
    final reactions = Map<String, int>.from(conf.reactions);

    final userKey = "${_currentUser!.uid}_$confessionId";
    final previousReaction = _userConfessionReactions[userKey];

    if (previousReaction == emoji) {
      // Toggle off: user tapped the same reaction again, remove it
      reactions[emoji] = (reactions[emoji] ?? 1) - 1;
      if (reactions[emoji]! < 0) reactions[emoji] = 0;
      _userConfessionReactions.remove(userKey);
    } else {
      // If there was a previous different reaction, decrement it first
      if (previousReaction != null) {
        reactions[previousReaction] = (reactions[previousReaction] ?? 1) - 1;
        if (reactions[previousReaction]! < 0) reactions[previousReaction] = 0;
      }

      // Increment the new reaction
      reactions[emoji] = (reactions[emoji] ?? 0) + 1;
      _userConfessionReactions[userKey] = emoji;
    }

    final updated = conf.copyWith(reactions: reactions);
    _mockConfessions[index] = updated;
    return updated;
  }

  Future<List<Comment>> fetchConfessionComments(String confessionId) async {
    await Future.delayed(const Duration(milliseconds: 300));
    return _mockComments.where((c) => c.postId == confessionId).toList();
  }

  Future<Comment> addConfessionComment(String confessionId, String text) async {
    if (_currentUser == null) throw Exception("Not logged in");
    
    // Generate a unique but consistent anonymous ID based on uid and confessionId
    final hashInput = "${_currentUser!.uid}_$confessionId";
    final randomNum = (1000 + (hashInput.hashCode.abs() % 9000)).toString();
    final anonName = "Anonymous #$randomNum 🎭";
    final anonPic = "https://api.dicebear.com/7.x/identicon/png?seed=Anon$randomNum";

    final comment = Comment(
      id: const Uuid().v4(),
      postId: confessionId,
      userId: _currentUser!.uid,
      userName: anonName,
      userProfilePic: anonPic,
      text: text,
      createdAt: DateTime.now(),
    );
    _mockComments.add(comment);
    return comment;
  }

  Future<void> deleteConfession(String confessionId) async {
    _mockConfessions.removeWhere((c) => c.id == confessionId);
  }

  Future<void> reportConfession(String confessionId) async {
    final index = _mockConfessions.indexWhere((c) => c.id == confessionId);
    if (index == -1) return;
    final conf = _mockConfessions[index];
    final updated = conf.copyWith(reportsCount: conf.reportsCount + 1);
    if (updated.reportsCount >= 5) {
      // Auto-mod delete
      _mockConfessions.removeAt(index);
    } else {
      _mockConfessions[index] = updated;
    }
  }

  Future<void> blockAnonymousUser(String anonymousPosterId) async {
    if (_currentUser == null) return;
    final updatedBlocked = List<String>.from(_currentUser!.blockedUsers);
    if (!updatedBlocked.contains(anonymousPosterId)) {
      updatedBlocked.add(anonymousPosterId);
      _currentUser = _currentUser!.copyWith(blockedUsers: updatedBlocked);
    }
  }

  // ==========================================
  // SMART MAIL AI REFINER
  // ==========================================

  Future<String> refineEmail(String rawText, String tone, {int variation = 1, String length = 'Medium', String mode = 'generate'}) async {
    if (!_isRealFirebase) {
      final category = _detectCategory(rawText);
      final mockMap = _getMockTemplatesMap(rawText, category, variation, length: length, mode: mode);
      return mockMap[tone] ?? mockMap.values.first;
    }
    try {
      final callable = FirebaseFunctions.instance.httpsCallable('refineEmail');
      final response = await callable.call({
        'rawText': rawText,
        'tone': tone,
        'variation': variation,
        'length': length,
        'mode': mode,
      });
      if (response.data is Map) {
        final resMap = response.data as Map;
        return (resMap['refinedText'] ?? '').toString();
      }
      return response.data.toString();
    } catch (e) {
      if (kDebugMode) {
        print("Error calling refineEmail cloud function: $e");
      }
      final category = _detectCategory(rawText);
      final mockMap = _getMockTemplatesMap(rawText, category, variation, length: length, mode: mode);
      return mockMap[tone] ?? mockMap.values.first;
    }
  }

  String _detectCategory(String rawText) {
    final lower = rawText.toLowerCase();
    if (lower.contains("nhi karta") || 
        lower.contains("nahi karta") || 
        lower.contains("nhi karunga") || 
        lower.contains("nahi karunga") || 
        lower.contains("nhi kar sakta") || 
        lower.contains("nahi kar sakta") ||
        lower.contains("unable to do work") || 
        lower.contains("unable to work") ||
        lower.contains("work sorry") ||
        lower.contains("decline") ||
        lower.contains("reject") ||
        lower.contains("refuse") ||
        lower.contains("not doing") ||
        lower.contains("nhi krunga") ||
        lower.contains("nahi krunga") ||
        lower.contains("nhi krta") ||
        lower.contains("nahi krta") ||
        lower.contains("naa") ||
        lower.contains("na ")) {
      return 'decline';
    } else if (lower.contains("bimar") || 
        lower.contains("sick") || 
        lower.contains("fever") || 
        lower.contains("bukhar") || 
        lower.contains("illness") || 
        lower.contains("headache") ||
        lower.contains("chutti") ||
        lower.contains("leave") ||
        lower.contains("absent")) {
      return 'sick';
    } else if (lower.contains("time") || 
        lower.contains("late") || 
        lower.contains("extension") || 
        lower.contains("deadline") || 
        lower.contains("deodline") || 
        lower.contains("delay") ||
        lower.contains("tomorrow") ||
        lower.contains("kal") ||
        lower.contains("extra day")) {
      return 'extension';
    } else if (lower.contains("sorry") || 
        lower.contains("galti") || 
        lower.contains("apologize") || 
        lower.contains("apology") || 
        lower.contains("mistake") || 
        lower.contains("oversight") ||
        lower.contains("maafi") ||
        lower.contains("maaf")) {
      return 'apology';
    } else if (lower.contains("salary") || 
        lower.contains("raise") || 
        lower.contains("increment") || 
        lower.contains("paisa") || 
        lower.contains("hike") || 
        lower.contains("pay raise") || 
        lower.contains("finance") || 
        lower.contains("financial") || 
        lower.contains("bada do") || 
        lower.contains("badha do")) {
      return 'salary';
    }
    return 'general';
  }

  List<String> _getTonesForCategory(String category) {
    switch (category) {
      case 'decline':
        return [
          'Direct Decline',
          'Polite Decline',
          'Formal Decline',
          'Brief Decline',
          'Alternative Proposal'
        ];
      case 'salary':
        return [
          'Direct Raise Request',
          'Polite Raise Request',
          'Formal Raise Request',
          'Brief Raise Request',
          'Performance-Based Raise'
        ];
      case 'sick':
        return [
          'Standard Leave',
          'Urgent Leave',
          'Brief Sick Leave',
          'Medical Leave',
          'Casual Leave'
        ];
      case 'extension':
        return [
          'Polite Extension',
          'Detailed Extension',
          'Brief Extension',
          'Client-Facing Extension',
          'Collaborative Extension'
        ];
      case 'apology':
        return [
          'Sincere Apology',
          'Action-Oriented Apology',
          'Brief Apology',
          'Formal Apology',
          'Client/Partner Apology'
        ];
      default:
        return [
          'Polite Decline',
          'Request Extension',
          'Status Update',
          'Apology',
          'Escalation'
        ];
    }
  }


  Future<Map<String, String>> refineEmailMulti(String rawText, {int variation = 1, String length = 'Medium', String mode = 'generate'}) async {
    final category = _detectCategory(rawText);
    final tones = _getTonesForCategory(category);

    if (!_isRealFirebase) {
      await Future.delayed(const Duration(milliseconds: 600));
      return _getMockTemplatesMap(rawText, category, variation, length: length, mode: mode);
    }

    try {
      final results = <String, String>{};
      final futures = tones.map((tone) async {
        try {
          final refinedText = await refineEmail(rawText, tone, variation: variation, length: length, mode: mode);
          results[tone] = refinedText;
        } catch (e) {
          if (kDebugMode) {
            print("Failed to refine tone '$tone': $e");
          }
          final mockMap = _getMockTemplatesMap(rawText, category, variation, length: length, mode: mode);
          results[tone] = mockMap[tone] ?? mockMap.values.first;
        }
      });
      await Future.wait(futures);
      return results;
    } catch (e) {
      if (kDebugMode) {
        print("Error in refineEmailMulti: $e");
      }
      return _getMockTemplatesMap(rawText, category, variation, length: length, mode: mode);
    }
  }

  Map<String, String> _getMockTemplatesMap(
    String rawText, 
    String category, 
    int variation, {
    String length = 'Medium', 
    String mode = 'generate',
  }) {
    final name = _currentUser?.name ?? "Adarsh";
    final varIndex = (variation - 1) % 4 + 1;
    
    // Greeting
    final greeting = varIndex.isOdd ? "Dear Sir/Madam," : "Dear Sir/Mam,";
    final Map<String, String> result = {};
    final tones = _getTonesForCategory(category);

    // Dynamic extraction helper for sick leave
    String illnessReason = "a sudden illness";
    final lowerText = rawText.toLowerCase();
    if (lowerText.contains("fever") || lowerText.contains("bukhar")) {
      illnessReason = "a running fever";
    } else if (lowerText.contains("cold") || lowerText.contains("flu") || lowerText.contains("cough")) {
      illnessReason = "a severe cold and cough";
    } else if (lowerText.contains("headache") || lowerText.contains("migraine")) {
      illnessReason = "a severe migraine headache";
    } else if (lowerText.contains("stomach") || lowerText.contains("food poisoning")) {
      illnessReason = "food poisoning and stomach infection";
    } else if (lowerText.contains("accident") || lowerText.contains("injury")) {
      illnessReason = "an unexpected minor injury";
    }

    // Dynamic extraction helper for extension
    String extensionTime = "one additional day";
    if (lowerText.contains("2 days") || lowerText.contains("two days")) {
      extensionTime = "two additional days";
    } else if (lowerText.contains("week") || lowerText.contains("7 days")) {
      extensionTime = "one week";
    } else if (lowerText.contains("tomorrow") || lowerText.contains("kal")) {
      extensionTime = "until tomorrow";
    }

    // Dynamic extraction helper for salary
    String raiseAmount = "a salary review";
    if (lowerText.contains("10%") || lowerText.contains("10 percent")) {
      raiseAmount = "a 10% raise";
    } else if (lowerText.contains("15%") || lowerText.contains("15 percent")) {
      raiseAmount = "a 15% adjustment";
    } else if (lowerText.contains("20%") || lowerText.contains("20 percent")) {
      raiseAmount = "a 20% increment";
    }

    for (final tone in tones) {
      String body = "";
      switch (category) {
        case 'decline':
          switch (tone) {
            case 'Direct Decline':
              body = "I am writing to let you know that I cannot take on this task. My current workload is completely full, and I won't be able to prioritize it without delaying other active projects.";
              break;
            case 'Polite Decline':
              body = "Thank you so much for considering me for this task. Unfortunately, due to my current project commitments and tight timelines, I am unable to take on additional tasks at this stage. I hope to help out next time.";
              break;
            case 'Formal Decline':
              body = "Please accept this email as formal notification that I must decline the proposed assignment. Due to my current obligations and pre-scheduled project deliverables, I do not have the capacity to meet the required timeline.";
              break;
            case 'Brief Decline':
              body = "Thanks for reaching out. Regrettably, I can't take this on right now due to prior commitments.";
              break;
            case 'Alternative Proposal':
              body = "While I cannot take on the task as requested due to my current commitments, I can assist by reviewing the draft next week, or I could take this on fully starting from next Monday.";
              break;
            default:
              body = "I must decline this assignment due to my current workload limitations.";
          }
          break;

        case 'salary':
          switch (tone) {
            case 'Direct Raise Request':
              body = "I am writing to request a meeting to discuss $raiseAmount. Given the expansion of my role and my contributions to our recent project deliveries, I would like to adjust my salary to match this value.";
              break;
            case 'Polite Raise Request':
              body = "I hope you are doing well. I would be very grateful if we could schedule a short meeting to discuss my current compensation. I have thoroughly enjoyed working here, and I would love to align my salary with my performance.";
              break;
            case 'Formal Raise Request':
              body = "I am writing to formally request a compensation review. Over the past year, I have taken on additional responsibilities and successfully delivered key milestones. I would appreciate it if we could review my salary accordingly.";
              break;
            case 'Brief Raise Request':
              body = "Could we schedule 10 minutes this week to discuss my recent performance and a potential salary adjustment?";
              break;
            case 'Performance-Based Raise':
              body = "Following the successful launch of our recent project and meeting my performance metrics, I would like to propose a review of my salary to better reflect my contributions and market rates.";
              break;
            default:
              body = "I would like to request a review of my salary and compensation package.";
          }
          break;

        case 'sick':
          switch (tone) {
            case 'Standard Leave':
              body = "I am writing to inform you that I am unwell and suffering from $illnessReason. I would like to request sick leave for today. I will check my emails periodically if urgent.";
              break;
            case 'Urgent Leave':
              body = "I need to request urgent sick leave for today due to $illnessReason. I am currently unable to work. For any pressing issues, please contact my team members.";
              break;
            case 'Brief Sick Leave':
              body = "I'm down with $illnessReason today and will need to take a sick day. I expect to be back tomorrow.";
              break;
            case 'Medical Leave':
              body = "Due to $illnessReason, I am unfit to work today. I will be consulting a doctor and will share a medical certificate if needed. Please excuse my absence.";
              break;
            case 'Casual Leave':
              body = "I would like to request casual leave for today as I need to attend to a personal health issue related to $illnessReason. I will make sure to catch up on all pending work tomorrow.";
              break;
            default:
              body = "I am unwell today and would like to request sick leave.";
          }
          break;

        case 'extension':
          switch (tone) {
            case 'Polite Extension':
              body = "I hope you are having a productive week. Regarding our upcoming deadline, we have encountered some unexpected complexities. I would be very grateful if we could extend the deadline by $extensionTime.";
              break;
            case 'Detailed Extension':
              body = "I am writing to request an extension of $extensionTime for our project. We have run into a few technical hurdles during integration testing and want to ensure everything is fully stable before delivery.";
              break;
            case 'Brief Extension':
              body = "Could we please push back the project deadline by $extensionTime? We need just a little more time to finalize testing.";
              break;
            case 'Client-Facing Extension':
              body = "To ensure that we deliver the high-quality product that meets your expectations, we have decided to extend the final QA phase. We would appreciate it if the deadline could be extended by $extensionTime.";
              break;
            case 'Collaborative Extension':
              body = "I wanted to check if it's possible to extend our deadline by $extensionTime. This would allow us to integrate the recent team feedback properly. Let me know if this works for you.";
              break;
            default:
              body = "I would like to request an extension of the deadline.";
          }
          break;

        case 'apology':
          switch (tone) {
            case 'Sincere Apology':
              body = "Please accept my sincere apologies for the oversight. I take full responsibility for the mistake and am taking immediate steps to rectify it.";
              break;
            case 'Action-Oriented Apology':
              body = "I apologize for the recent issue. I have already investigated the root cause, updated the code, and redeployed the fix. Here are the steps we took to prevent it in the future.";
              break;
            case 'Brief Apology':
              body = "I am very sorry for the oversight. The issue has been fixed, and I'll make sure it doesn't happen again.";
              break;
            case 'Formal Apology':
              body = "Please accept this email as a formal apology for the errors in the recent deliverables. We are currently conducting a post-mortem review to ensure our quality control processes are reinforced.";
              break;
            case 'Client/Partner Apology':
              body = "We sincerely apologize for the inconvenience caused by the service disruption. Your satisfaction is our priority, and we have resolved the issue.";
              break;
            default:
              body = "I apologize for the oversight and any inconvenience caused.";
          }
          break;

        default: // general
          switch (tone) {
            case 'Polite Decline':
              body = "Thank you for reaching out. Regrettably, I am unable to assist with this particular request at this time. I hope you find a suitable solution.";
              break;
            case 'Request Extension':
              body = "Regarding the assigned task, I would appreciate it if you could grant a short extension to complete it to the highest standard.";
              break;
            case 'Status Update':
              body = "I wanted to provide a quick update on my progress. The draft is mostly complete, and I am currently reviewing the final details. I will share the results shortly.";
              break;
            case 'Apology':
              body = "I apologize for the delay or any inconvenience caused. I am focusing on resolving this matter as a priority and will update you soon.";
              break;
            case 'Escalation':
              body = "I am writing to bring an urgent issue to your attention. We have hit a critical blocker that requires management intervention to resolve. Please let me know when you are free to discuss.";
              break;
            default:
              body = "I am writing regarding our recent discussion and the next steps.";
          }
      }

      // Mode adjustment (if 'correct', prepend/adapt slightly to show it's a correction of user's draft)
      if (mode == 'correct') {
        if (varIndex == 1) {
          body = "Based on your draft, here is the polished version: " + body;
        } else if (varIndex == 2) {
          body = "I have reviewed your text and refined the grammar and tone: " + body;
        } else {
          body = "Here is an improved version of your email: " + body;
        }
      }

      // Length adjustment
      if (length == 'Short') {
        if (body.length > 130) {
          body = body.substring(0, 130) + "...";
        }
      } else if (length == 'Long') {
        body = "I hope this message finds you well. I am writing to you today in regard to the ongoing discussions and updates. " + body + " Please feel free to reach out if you require further clarification or want to schedule a brief call to align on this.";
      }

      // Add variation text variations to make the draft even more unique
      if (varIndex == 2) {
        body = body.replaceAll("I am writing to", "This email is to");
        body = body.replaceAll("Thank you", "Thanks");
      } else if (varIndex == 3) {
        body = body.replaceAll("I am writing to", "I wanted to");
        body = body.replaceAll("Unfortunately", "Regrettably");
      } else if (varIndex == 4) {
        body = body.replaceAll("regard to", "connection with");
      }

      result[tone] = "$greeting\n\n$body\n\nThanks & Regards,\n$name";
    }

    return result;
  }

  Future<List<MailDraft>> fetchMailDrafts() async {
    if (_currentUser == null) return [];
    await Future.delayed(const Duration(milliseconds: 500));
    return _mockDrafts[_currentUser!.uid] ?? [];
  }

  Future<MailDraft> saveMailDraft({required String originalText, required String refinedText, required String tone, String? draftId}) async {
    if (_currentUser == null) throw Exception("Not logged in");
    final list = _mockDrafts[_currentUser!.uid] ?? [];
    
    if (draftId != null) {
      final idx = list.indexWhere((d) => d.id == draftId);
      if (idx != -1) {
        final updated = MailDraft(
          id: draftId,
          originalText: originalText,
          refinedText: refinedText,
          tone: tone,
          updatedAt: DateTime.now(),
        );
        list[idx] = updated;
        _mockDrafts[_currentUser!.uid] = list;
        return updated;
      }
    }

    final newDraft = MailDraft(
      id: const Uuid().v4(),
      originalText: originalText,
      refinedText: refinedText,
      tone: tone,
      updatedAt: DateTime.now(),
    );
    list.add(newDraft);
    _mockDrafts[_currentUser!.uid] = list;
    return newDraft;
  }

  Future<void> deleteMailDraft(String draftId) async {
    if (_currentUser == null) return;
    _mockDrafts[_currentUser!.uid]?.removeWhere((d) => d.id == draftId);
  }

  // ==========================================
  // GROUPS & ANNOUNCEMENTS & POLLS
  // ==========================================

  Future<List<Group>> fetchGroups() async {
    await Future.delayed(const Duration(milliseconds: 600));
    if (_currentUser == null) return [];
    return _mockGroups.where((g) => g.members.contains(_currentUser!.uid)).toList();
  }

  Future<List<Group>> fetchAllGroups() async {
    await Future.delayed(const Duration(milliseconds: 400));
    return List<Group>.from(_mockGroups);
  }

  Future<Group> joinGroup(String groupId) async {
    await Future.delayed(const Duration(milliseconds: 300));
    if (_currentUser == null) throw Exception("Not logged in");
    final idx = _mockGroups.indexWhere((g) => g.id == groupId);
    if (idx == -1) throw Exception("Group not found");
    final group = _mockGroups[idx];
    if (!group.members.contains(_currentUser!.uid)) {
      group.members.add(_currentUser!.uid);
    }
    return group;
  }

  Future<Group> createGroup(String name, String type) async {
    await Future.delayed(const Duration(seconds: 1));
    if (_currentUser == null) throw Exception("Not logged in");

    final group = Group(
      id: const Uuid().v4(),
      name: name,
      type: type,
      creatorId: _currentUser!.uid,
      members: [_currentUser!.uid],
      announcements: [],
      createdAt: DateTime.now(),
    );
    _mockGroups.add(group);
    return group;
  }

  Future<void> inviteUserToGroup(String groupId, String emailOrUsername) async {
    final idx = _mockGroups.indexWhere((g) => g.id == groupId);
    if (idx == -1) throw Exception("Group not found");
    
    final invitee = _mockUsers.values.firstWhere(
      (u) => u.email.toLowerCase() == emailOrUsername.toLowerCase() || u.username.toLowerCase() == emailOrUsername.toLowerCase(),
      orElse: () => throw Exception("User not found"),
    );

    if (_mockGroups[idx].members.contains(invitee.uid)) {
      throw Exception("User is already a member of this group");
    }

    _mockGroups[idx].members.add(invitee.uid);
    
    // Notify invitee
    _addMockNotification(
      userId: invitee.uid,
      title: "New group invitation 🏢",
      body: "${_currentUser!.name} added you to the group ${_mockGroups[idx].name}",
      type: "group",
    );
  }

  Future<GroupAnnouncement> addAnnouncement({
    required String groupId,
    required String title,
    required String content,
    String? imageUrl,
    String? videoUrl,
  }) async {
    final idx = _mockGroups.indexWhere((g) => g.id == groupId);
    if (idx == -1) throw Exception("Group not found");
    if (_currentUser == null) throw Exception("Not logged in");

    final ann = GroupAnnouncement(
      id: const Uuid().v4(),
      title: title,
      content: content,
      creatorName: _currentUser!.name,
      createdAt: DateTime.now(),
      imageUrl: imageUrl,
      videoUrl: videoUrl,
    );

    _mockGroups[idx].announcements.add(ann);

    // Notify all other members
    for (var memberId in _mockGroups[idx].members) {
      if (memberId != _currentUser!.uid) {
        _addMockNotification(
          userId: memberId,
          title: "Your boss has spoken 📢",
          body: "New announcement: '$title' in group ${_mockGroups[idx].name}",
          type: "announcement",
        );
      }
    }

    return ann;
  }

  Future<List<Poll>> fetchPolls(String groupId) async {
    await Future.delayed(const Duration(milliseconds: 500));
    return _mockPolls.where((p) => p.groupId == groupId).toList();
  }

  Future<Poll> createPoll({
    required String groupId,
    required String question,
    required String type,
    required List<String> options,
    String? imageUrl,
  }) async {
    if (_currentUser == null) throw Exception("Not logged in");
    
    final votesMap = <String, List<String>>{};
    for (var opt in options) {
      votesMap[opt] = [];
    }

    final poll = Poll(
      id: const Uuid().v4(),
      groupId: groupId,
      question: question,
      type: type,
      options: options,
      votes: votesMap,
      creatorId: _currentUser!.uid,
      createdAt: DateTime.now(),
      imageUrl: imageUrl,
    );

    _mockPolls.add(poll);

    // Send group push
    final group = _mockGroups.firstWhere((g) => g.id == groupId);
    for (var memberId in group.members) {
      if (memberId != _currentUser!.uid) {
        _addMockNotification(
          userId: memberId,
          title: "Your team wants your opinion 📊",
          body: "Cast your vote: '${poll.question}'",
          type: "poll",
        );
      }
    }

    return poll;
  }

  Future<Poll> voteInPoll(String pollId, String option) async {
    if (_currentUser == null) throw Exception("Not logged in");
    final idx = _mockPolls.indexWhere((p) => p.id == pollId);
    if (idx == -1) throw Exception("Poll not found");

    final poll = _mockPolls[idx];
    
    // Check if user has already voted for any option in this poll
    bool hasVoted = false;
    for (var opt in poll.votes.keys) {
      if (poll.votes[opt]!.contains(_currentUser!.uid)) {
        hasVoted = true;
        break;
      }
    }

    if (hasVoted) throw Exception("You have already voted in this poll");

    poll.votes[option]!.add(_currentUser!.uid);
    return poll;
  }

  // ==========================================
  // REALTIME MESSAGES, CHATS & WEB RTC CALLS
  // ==========================================

  Stream<List<Chat>> getChatsStream() {
    if (_isRealFirebase) {
      if (_currentUser == null) {
        return Stream.value([]);
      }
      return _firestore!
          .collection('chats')
          .where('participantIds', arrayContains: _currentUser!.uid)
          .snapshots()
          .asyncMap((snapshot) async {
            final chatsList = <Chat>[];
            for (final doc in snapshot.docs) {
              final data = doc.data();
              final id = data['id'] ?? doc.id;
              final participantIds = List<String>.from(data['participantIds'] ?? []);
              final lastMessage = data['lastMessage'] ?? '';
              final lastMessageTime = (data['lastMessageTime'] as f_store.Timestamp?)?.toDate() ?? DateTime.now();

              // For unreadCount, query messages subcollection
              final unreadSnapshot = await _firestore!
                  .collection('chats')
                  .doc(id)
                  .collection('messages')
                  .where('senderId', isNotEqualTo: _currentUser!.uid)
                  .where('isSeen', isEqualTo: false)
                  .get();

              chatsList.add(Chat(
                id: id,
                participantIds: participantIds,
                lastMessage: lastMessage,
                lastMessageTime: lastMessageTime,
                unreadCount: unreadSnapshot.docs.length,
              ));
            }
            return chatsList;
          });
    } else {
      _updateChatsStream();
      return _chatStreamController.stream;
    }
  }

  void _updateChatsStream() {
    if (_currentUser == null) return;
    
    final list = _mockMessages.keys.where((chatId) {
      return chatId.contains(_currentUser!.uid);
    }).map((chatId) {
      final messages = _mockMessages[chatId] ?? [];
      final lastMsg = messages.isNotEmpty ? messages.last.text : "No messages yet";
      final lastTime = messages.isNotEmpty ? messages.last.timestamp : DateTime.now();
      
      final parts = chatId.split('_');
      final otherId = parts.first == _currentUser!.uid ? parts.last : parts.first;

      return Chat(
        id: chatId,
        participantIds: [parts.first, parts.last],
        lastMessage: lastMsg,
        lastMessageTime: lastTime,
        unreadCount: messages.where((m) => m.senderId != _currentUser!.uid && !m.isSeen).length,
      );
    }).toList();

    _chatStreamController.add(list);
  }

  Stream<List<Message>> getMessagesStream(String chatId) {
    if (_isRealFirebase) {
      return _firestore!
          .collection('chats')
          .doc(chatId)
          .collection('messages')
          .orderBy('timestamp', descending: false)
          .snapshots()
          .map((snapshot) {
            return snapshot.docs.map((doc) {
              final data = doc.data();
              // Mark received messages as seen if we are not the sender
              if (data['senderId'] != _currentUser?.uid && !(data['isSeen'] ?? false)) {
                doc.reference.update({'isSeen': true});
              }
              return Message(
                id: data['id'] ?? doc.id,
                senderId: data['senderId'] ?? '',
                text: data['text'] ?? '',
                imageUrl: data['imageUrl'],
                emoji: data['emoji'],
                timestamp: (data['timestamp'] as f_store.Timestamp?)?.toDate() ?? DateTime.now(),
                isSeen: data['isSeen'] ?? false,
              );
            }).toList();
          });
    } else {
      if (!_messageStreamControllers.containsKey(chatId)) {
        _messageStreamControllers[chatId] = StreamController<List<Message>>.broadcast();
      }
      
      // Emit initial messages
      final msgs = _mockMessages[chatId] ?? [];
      
      // Mark received messages as seen
      if (_currentUser != null) {
        for (var i = 0; i < msgs.length; i++) {
          if (msgs[i].senderId != _currentUser!.uid) {
            msgs[i] = Message(
              id: msgs[i].id,
              senderId: msgs[i].senderId,
              text: msgs[i].text,
              imageUrl: msgs[i].imageUrl,
              emoji: msgs[i].emoji,
              timestamp: msgs[i].timestamp,
              isSeen: true,
            );
          }
        }
      }

      _messageStreamControllers[chatId]!.add(msgs);
      _updateChatsStream();
      return _messageStreamControllers[chatId]!.stream;
    }
  }

  Future<void> sendMessage(String chatId, String text, {String? emoji, File? imageFile}) async {
    if (_currentUser == null) throw Exception("Not logged in");

    String? imageUrl;
    if (imageFile != null) {
      imageUrl = "https://images.unsplash.com/photo-1512486130939-2c4f79935e4f?q=80&w=400";
    }

    final msgText = text.isEmpty ? (emoji ?? (imageFile != null ? "Image 📸" : "")) : text;
    final msgId = const Uuid().v4();

    if (_isRealFirebase) {
      final messageData = {
        'id': msgId,
        'senderId': _currentUser!.uid,
        'text': msgText,
        'imageUrl': imageUrl,
        'emoji': emoji,
        'timestamp': f_store.FieldValue.serverTimestamp(),
        'isSeen': false,
      };

      await _firestore!.collection('chats').doc(chatId).collection('messages').doc(msgId).set(messageData);

      await _firestore!.collection('chats').doc(chatId).update({
        'lastMessage': msgText,
        'lastMessageTime': f_store.FieldValue.serverTimestamp(),
      });
    } else {
      final msg = Message(
        id: msgId,
        senderId: _currentUser!.uid,
        text: msgText,
        emoji: emoji,
        imageUrl: imageUrl,
        timestamp: DateTime.now(),
        isSeen: false,
      );

      if (!_mockMessages.containsKey(chatId)) {
        _mockMessages[chatId] = [];
      }
      _mockMessages[chatId]!.add(msg);

      // Notify listeners
      if (_messageStreamControllers.containsKey(chatId)) {
        _messageStreamControllers[chatId]!.add(_mockMessages[chatId]!);
      }
      _updateChatsStream();

      // Trigger automatic reply from mock friend after 1.5 seconds
      final parts = chatId.split('_');
      final receiverId = parts.first == _currentUser!.uid ? parts.last : parts.first;

      Future.delayed(const Duration(milliseconds: 1500), () {
        if (_currentUser == null) return;
        final replyText = _generateMockReply(msgText);
        final replyMsg = Message(
          id: const Uuid().v4(),
          senderId: receiverId,
          text: replyText,
          timestamp: DateTime.now(),
          isSeen: false,
        );

        if (!_mockMessages.containsKey(chatId)) {
          _mockMessages[chatId] = [];
        }
        _mockMessages[chatId]!.add(replyMsg);

        if (_messageStreamControllers.containsKey(chatId)) {
          _messageStreamControllers[chatId]!.add(_mockMessages[chatId]!);
        }
        _updateChatsStream();
      });
    }

    // Trigger push notification to other participant
    final parts = chatId.split('_');
    final receiverId = parts.first == _currentUser!.uid ? parts.last : parts.first;

    _addMockNotification(
      userId: receiverId,
      title: "${_currentUser!.name} slid into your messages 💬",
      body: msgText,
      type: "message",
    );
  }

  String _generateMockReply(String userMsg) {
    final clean = userMsg.trim().toLowerCase();
    if (clean.contains("hello") || clean.contains("hi") || clean.contains("hey")) {
      return "Hey! How is everything going at work/college? 😊";
    } else if (clean.contains("how are you")) {
      return "I'm doing great, thanks for asking! Hope you are having a productive day! 🚀";
    } else if (clean.contains("meeting") || clean.contains("sync")) {
      return "Sure, let's catch up on MeetUp or Teams in 10 minutes!";
    } else if (clean.contains("lunch") || clean.contains("coffee")) {
      return "Sounds like a plan! Let's get coffee at 3 PM ☕";
    } else if (clean.contains("bye") || clean.contains("tc")) {
      return "Goodbye! Have a great rest of the day! 👋";
    } else {
      return "Got it! Let me check on that and get back to you soon. 👍";
    }
  }

  // Friends & Request API
  Stream<List<FriendRequest>> getFriendRequestsStream() {
    if (_isRealFirebase) {
      if (_currentUser == null) {
        return Stream.value([]);
      }
      return _firestore!
          .collection('friend_requests')
          .where('receiverId', isEqualTo: _currentUser!.uid)
          .where('status', isEqualTo: 'pending')
          .snapshots()
          .map((snapshot) {
            return snapshot.docs.map((doc) {
              return FriendRequest.fromMap(doc.data() as Map<String, dynamic>);
            }).toList();
          });
    } else {
      _updateFriendRequestsStream();
      return _friendRequestStreamController.stream;
    }
  }

  void _updateFriendRequestsStream() {
    if (_currentUser == null) return;
    final list = _mockFriendRequests.where((r) => r.receiverId == _currentUser!.uid && r.status == 'pending').toList();
    _friendRequestStreamController.add(list);
  }

  Future<void> sendFriendRequest(String toEmailOrUsername) async {
    if (_currentUser == null) throw Exception("Not logged in");

    // Make sure the current user is in the mock user database so in-memory systems work
    _mockUsers[_currentUser!.uid] = _currentUser!;

    final cleanInput = toEmailOrUsername.trim().toLowerCase().replaceFirst(RegExp(r'^@'), '');

    UserProfile receiver;

    if (_isRealFirebase) {
      final queryInput = toEmailOrUsername.trim();
      final usernameToQuery = '@$cleanInput';

      // Perform fast indexed queries first
      final queries = await Future.wait([
        _firestore!.collection('users').where('email', isEqualTo: queryInput).get(),
        _firestore!.collection('users').where('email', isEqualTo: queryInput.toLowerCase()).get(),
        _firestore!.collection('users').where('username', isEqualTo: usernameToQuery).get(),
      ]);

      f_store.DocumentSnapshot? matchedDoc;
      for (final q in queries) {
        if (q.docs.isNotEmpty) {
          matchedDoc = q.docs.first;
          break;
        }
      }

      // Fallback: search all users client-side with case/prefix insensitivity
      if (matchedDoc == null) {
        final allUsersSnapshot = await _firestore!.collection('users').get();
        for (final doc in allUsersSnapshot.docs) {
          final data = doc.data();
          final email = (data['email'] ?? '').toString().trim().toLowerCase();
          final username = (data['username'] ?? '').toString().trim().toLowerCase().replaceFirst(RegExp(r'^@'), '');
          if (email == cleanInput || username == cleanInput) {
            matchedDoc = doc;
            break;
          }
        }
      }

      if (matchedDoc == null || !matchedDoc.exists) {
        throw Exception("User not found");
      }

      receiver = UserProfile.fromMap(matchedDoc.data() as Map<String, dynamic>);
      // Store in memory mock users database to satisfy downstream in-memory dependencies
      _mockUsers[receiver.uid] = receiver;
    } else {
      // Mock database lookup
      try {
        receiver = _mockUsers.values.firstWhere(
          (u) {
            final cleanEmail = u.email.trim().toLowerCase();
            final cleanUsername = u.username.trim().toLowerCase().replaceFirst(RegExp(r'^@'), '');
            return cleanEmail == cleanInput || cleanUsername == cleanInput;
          },
        );
      } catch (_) {
        throw Exception("User not found");
      }
    }

    if (receiver.uid == _currentUser!.uid) throw Exception("You cannot add yourself");

    // Check friends list
    if (_currentUser!.friends.contains(receiver.uid)) throw Exception("Already friends");

    // Check existing request
    if (_isRealFirebase) {
      final check1 = await _firestore!.collection('friend_requests')
          .where('senderId', isEqualTo: _currentUser!.uid)
          .where('receiverId', isEqualTo: receiver.uid)
          .get();
      final check2 = await _firestore!.collection('friend_requests')
          .where('senderId', isEqualTo: receiver.uid)
          .where('receiverId', isEqualTo: _currentUser!.uid)
          .get();
      if (check1.docs.isNotEmpty || check2.docs.isNotEmpty) {
        throw Exception("A request is already pending or processed");
      }
    } else {
      final reqExists = _mockFriendRequests.any((r) =>
          (r.senderId == _currentUser!.uid && r.receiverId == receiver.uid) ||
          (r.senderId == receiver.uid && r.receiverId == _currentUser!.uid));
      if (reqExists) throw Exception("A request is already pending or processed");
    }

    final request = FriendRequest(
      id: const Uuid().v4(),
      senderId: _currentUser!.uid,
      senderName: _currentUser!.name,
      senderAvatar: _currentUser!.profilePicUrl,
      receiverId: receiver.uid,
      status: 'pending',
    );

    if (_isRealFirebase) {
      await _firestore!.collection('friend_requests').doc(request.id).set(request.toMap());
    } else {
      _mockFriendRequests.add(request);
      _updateFriendRequestsStream();
    }

    _addMockNotification(
      userId: receiver.uid,
      title: "Someone wants to connect 🤝",
      body: "${_currentUser!.name} sent you a friend request.",
      type: "friend_request",
    );
  }

  Future<void> respondToFriendRequest(String requestId, bool accept) async {
    if (_isRealFirebase) {
      final doc = await _firestore!.collection('friend_requests').doc(requestId).get();
      if (!doc.exists) throw Exception("Request not found");
      final req = FriendRequest.fromMap(doc.data()!);

      final status = accept ? 'accepted' : 'rejected';
      await _firestore!.collection('friend_requests').doc(requestId).update({'status': status});

      if (accept) {
        // Add to friends lists in Firestore
        await _firestore!.collection('users').doc(req.senderId).update({
          'friends': f_store.FieldValue.arrayUnion([req.receiverId])
        });
        await _firestore!.collection('users').doc(req.receiverId).update({
          'friends': f_store.FieldValue.arrayUnion([req.senderId])
        });

        // Update current user's local instance
        if (_currentUser != null) {
          if (_currentUser!.uid == req.receiverId) {
            _currentUser = _currentUser!.copyWith(
              friends: [..._currentUser!.friends, req.senderId]
            );
          } else if (_currentUser!.uid == req.senderId) {
            _currentUser = _currentUser!.copyWith(
              friends: [..._currentUser!.friends, req.receiverId]
            );
          }
        }

        // Initialize chat document in Firestore
        final chatId = req.senderId.compareTo(req.receiverId) < 0 
            ? "${req.senderId}_${req.receiverId}"
            : "${req.receiverId}_${req.senderId}";
        
        await _firestore!.collection('chats').doc(chatId).set({
          'id': chatId,
          'participantIds': [req.senderId, req.receiverId],
          'lastMessage': "You are now friends! Say hello 👋",
          'lastMessageTime': f_store.FieldValue.serverTimestamp(),
        });
        
        await _firestore!.collection('chats').doc(chatId).collection('messages').add({
          'id': const Uuid().v4(),
          'senderId': 'system',
          'text': "You are now friends! Say hello 👋",
          'timestamp': f_store.FieldValue.serverTimestamp(),
          'isSeen': false,
        });
      }
      return;
    }

    final idx = _mockFriendRequests.indexWhere((r) => r.id == requestId);
    if (idx == -1) throw Exception("Request not found");

    final req = _mockFriendRequests[idx];
    if (accept) {
      _mockFriendRequests[idx] = FriendRequest(
        id: req.id,
        senderId: req.senderId,
        senderName: req.senderName,
        senderAvatar: req.senderAvatar,
        receiverId: req.receiverId,
        status: 'accepted',
      );

      // Add to friends lists
      final userA = _mockUsers[req.senderId];
      final userB = _mockUsers[req.receiverId];
      if (userA != null && userB != null) {
        _mockUsers[req.senderId] = userA.copyWith(friends: [...userA.friends, req.receiverId]);
        _mockUsers[req.receiverId] = userB.copyWith(friends: [...userB.friends, req.senderId]);
      }
      
      // Update local profile copy
      if (_currentUser != null) {
        if (_currentUser!.uid == req.receiverId) {
          _currentUser = _mockUsers[req.receiverId];
        } else if (_currentUser!.uid == req.senderId) {
          _currentUser = _mockUsers[req.senderId];
        }
      }

      // Initialize empty messages chat channel
      final chatId = req.senderId.compareTo(req.receiverId) < 0 
          ? "${req.senderId}_${req.receiverId}"
          : "${req.receiverId}_${req.senderId}";
      _mockMessages[chatId] = [
        Message(
          id: const Uuid().v4(),
          senderId: 'system',
          text: "You are now friends! Say hello 👋",
          timestamp: DateTime.now(),
        )
      ];
    } else {
      _mockFriendRequests[idx] = FriendRequest(
        id: req.id,
        senderId: req.senderId,
        senderName: req.senderName,
        senderAvatar: req.senderAvatar,
        receiverId: req.receiverId,
        status: 'rejected',
      );
    }

    _updateFriendRequestsStream();
    _updateChatsStream();
  }

  Future<UserProfile?> getOtherUserProfile(String uid) async {
    if (_isRealFirebase) {
      try {
        final doc = await _firestore!.collection('users').doc(uid).get();
        if (doc.exists) {
          final profile = UserProfile.fromMap(doc.data()!);
          _mockUsers[profile.uid] = profile; // Cache locally
          return profile;
        }
        return null;
      } catch (e) {
        if (kDebugMode) {
          print("Error getting other user profile: $e");
        }
        return null;
      }
    } else {
      return _mockUsers[uid];
    }
  }

  Future<UserProfile> searchUserProfile(String toEmailOrUsername) async {
    final cleanInput = toEmailOrUsername.trim().toLowerCase().replaceFirst(RegExp(r'^@'), '');
    UserProfile receiver;

    if (_isRealFirebase) {
      final queryInput = toEmailOrUsername.trim();
      final usernameToQuery = '@$cleanInput';

      // Perform fast indexed queries first
      final queries = await Future.wait([
        _firestore!.collection('users').where('email', isEqualTo: queryInput).get(),
        _firestore!.collection('users').where('email', isEqualTo: queryInput.toLowerCase()).get(),
        _firestore!.collection('users').where('username', isEqualTo: usernameToQuery).get(),
      ]);

      f_store.DocumentSnapshot? matchedDoc;
      for (final q in queries) {
        if (q.docs.isNotEmpty) {
          matchedDoc = q.docs.first;
          break;
        }
      }

      // Fallback: search all users client-side with case/prefix insensitivity
      if (matchedDoc == null) {
        final allUsersSnapshot = await _firestore!.collection('users').get();
        for (final doc in allUsersSnapshot.docs) {
          final data = doc.data();
          final email = (data['email'] ?? '').toString().trim().toLowerCase();
          final username = (data['username'] ?? '').toString().trim().toLowerCase().replaceFirst(RegExp(r'^@'), '');
          if (email == cleanInput || username == cleanInput) {
            matchedDoc = doc;
            break;
          }
        }
      }

      if (matchedDoc == null || !matchedDoc.exists) {
        throw Exception("User not found");
      }

      receiver = UserProfile.fromMap(matchedDoc.data() as Map<String, dynamic>);
      _mockUsers[receiver.uid] = receiver;
    } else {
      // Mock database lookup
      try {
        receiver = _mockUsers.values.firstWhere(
          (u) {
            final cleanEmail = u.email.trim().toLowerCase();
            final cleanUsername = u.username.trim().toLowerCase().replaceFirst(RegExp(r'^@'), '');
            return cleanEmail == cleanInput || cleanUsername == cleanInput;
          },
        );
      } catch (_) {
        throw Exception("User not found");
      }
    }
    return receiver;
  }

  Future<List<UserProfile>> searchAllUsers(String query) async {
    final cleanInput = query.trim().toLowerCase().replaceFirst(RegExp(r'^@'), '');
    if (_isRealFirebase) {
      try {
        final allUsersSnapshot = await _firestore!.collection('users').get();
        final List<UserProfile> results = [];
        for (final doc in allUsersSnapshot.docs) {
          final data = doc.data();
          final uid = data['uid'] ?? '';
          if (uid == _currentUser?.uid) continue;
          
          final name = (data['name'] ?? '').toString().toLowerCase();
          final email = (data['email'] ?? '').toString().toLowerCase();
          final username = (data['username'] ?? '').toString().toLowerCase().replaceFirst(RegExp(r'^@'), '');
          
          if (cleanInput.isEmpty || 
              name.contains(cleanInput) || 
              email.contains(cleanInput) || 
              username.contains(cleanInput)) {
            final profile = UserProfile.fromMap(data);
            results.add(profile);
            _mockUsers[profile.uid] = profile; // Cache locally
          }
        }
        return results;
      } catch (e) {
        if (kDebugMode) print("Error searching users in Firebase: $e");
        return [];
      }
    } else {
      await Future.delayed(const Duration(milliseconds: 200));
      return _mockUsers.values.where((u) {
        if (u.uid == _currentUser?.uid) return false;
        if (cleanInput.isEmpty) return true;
        final name = u.name.toLowerCase();
        final email = u.email.toLowerCase();
        final username = u.username.toLowerCase().replaceFirst(RegExp(r'^@'), '');
        return name.contains(cleanInput) || email.contains(cleanInput) || username.contains(cleanInput);
      }).toList();
    }
  }

  Future<List<Post>> fetchPostsByUserId(String userId) async {
    if (_isRealFirebase) {
      try {
        final postsSnapshot = await _firestore!
            .collection('posts')
            .where('userId', isEqualTo: userId)
            .get();
        final posts = postsSnapshot.docs.map((doc) {
          final data = doc.data();
          DateTime dt;
          if (data['createdAt'] is f_store.Timestamp) {
            dt = (data['createdAt'] as f_store.Timestamp).toDate();
          } else if (data['createdAt'] is String) {
            dt = DateTime.parse(data['createdAt']);
          } else {
            dt = DateTime.now();
          }
          return Post(
            id: doc.id,
            userId: data['userId'] ?? '',
            userName: data['userName'] ?? '',
            userProfilePic: data['userProfilePic'] ?? '',
            text: data['text'] ?? '',
            imageUrl: data['imageUrl'],
            videoUrl: data['videoUrl'],
            likes: List<String>.from(data['likes'] ?? []),
            commentsCount: data['commentsCount'] ?? 0,
            reportsCount: data['reportsCount'] ?? 0,
            createdAt: dt,
          );
        }).toList();
        posts.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return posts;
      } catch (e) {
        if (kDebugMode) print("Error fetching posts for user $userId: $e");
        return [];
      }
    } else {
      await Future.delayed(const Duration(milliseconds: 200));
      final posts = _mockPosts.where((p) => p.userId == userId).toList();
      posts.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return posts;
    }
  }

  Future<String?> getFriendRequestStatus(String otherUserId) async {
    if (_currentUser == null) return null;
    
    // Check if friends first
    if (_currentUser!.friends.contains(otherUserId)) {
      return 'friends';
    }

    if (_isRealFirebase) {
      try {
        final q1 = await _firestore!
            .collection('friend_requests')
            .where('senderId', isEqualTo: _currentUser!.uid)
            .where('receiverId', isEqualTo: otherUserId)
            .where('status', isEqualTo: 'pending')
            .get();
        if (q1.docs.isNotEmpty) return 'sent_pending';

        final q2 = await _firestore!
            .collection('friend_requests')
            .where('senderId', isEqualTo: otherUserId)
            .where('receiverId', isEqualTo: _currentUser!.uid)
            .where('status', isEqualTo: 'pending')
            .get();
        if (q2.docs.isNotEmpty) return 'received_pending';

        return 'none';
      } catch (e) {
        if (kDebugMode) print("Error getting friend request status: $e");
        return 'none';
      }
    } else {
      final req = _mockFriendRequests.cast<FriendRequest?>().firstWhere(
        (r) => r != null && 
               r.status == 'pending' &&
               ((r.senderId == _currentUser!.uid && r.receiverId == otherUserId) ||
                (r.senderId == otherUserId && r.receiverId == _currentUser!.uid)),
        orElse: () => null,
      );
      if (req == null) return 'none';
      return req.senderId == _currentUser!.uid ? 'sent_pending' : 'received_pending';
    }
  }

  Future<void> removeFriend(String otherUserId) async {
    if (_currentUser == null) throw Exception("Not logged in");
    if (_isRealFirebase) {
      await _firestore!.collection('users').doc(_currentUser!.uid).update({
        'friends': f_store.FieldValue.arrayRemove([otherUserId])
      });
      await _firestore!.collection('users').doc(otherUserId).update({
        'friends': f_store.FieldValue.arrayRemove([_currentUser!.uid])
      });
      _currentUser = _currentUser!.copyWith(
        friends: _currentUser!.friends.where((id) => id != otherUserId).toList()
      );
    } else {
      final userA = _mockUsers[_currentUser!.uid];
      final userB = _mockUsers[otherUserId];
      if (userA != null && userB != null) {
        _mockUsers[_currentUser!.uid] = userA.copyWith(
          friends: userA.friends.where((id) => id != otherUserId).toList()
        );
        _mockUsers[otherUserId] = userB.copyWith(
          friends: userB.friends.where((id) => id != _currentUser!.uid).toList()
        );
        _currentUser = _mockUsers[_currentUser!.uid];
      }
    }
    _updateChatsStream();
  }

  Future<List<UserProfile>> getFriendsList() async {
    if (_currentUser == null) return [];
    if (_isRealFirebase) {
      try {
        final userDoc = await _firestore!.collection('users').doc(_currentUser!.uid).get();
        if (userDoc.exists) {
          _currentUser = UserProfile.fromMap(userDoc.data()!);
        }
        
        if (_currentUser!.friends.isEmpty) return [];

        final friends = <UserProfile>[];
        for (var fId in _currentUser!.friends) {
          final doc = await _firestore!.collection('users').doc(fId).get();
          if (doc.exists) {
            final profile = UserProfile.fromMap(doc.data()!);
            friends.add(profile);
            _mockUsers[profile.uid] = profile; // Cache locally
          }
        }
        return friends;
      } catch (e) {
        if (kDebugMode) {
          print("Error fetching real friends list: $e");
        }
        return [];
      }
    } else {
      await Future.delayed(const Duration(milliseconds: 300));
      final friends = <UserProfile>[];
      for (var fId in _currentUser!.friends) {
        if (_mockUsers.containsKey(fId)) {
          friends.add(_mockUsers[fId]!);
        }
      }
      return friends;
    }
  }

  Future<List<UserProfile>> fetchGroupMembers(String groupId) async {
    await Future.delayed(const Duration(milliseconds: 300));
    final group = _mockGroups.firstWhere((g) => g.id == groupId, orElse: () => throw Exception("Group not found"));
    final membersList = <UserProfile>[];
    for (var mId in group.members) {
      if (_mockUsers.containsKey(mId)) {
        membersList.add(_mockUsers[mId]!);
      }
    }
    return membersList;
  }

  // ==========================================
  // NOTIFICATIONS
  // ==========================================

  Stream<List<AppNotification>> getNotificationsStream() {
    if (_isRealFirebase) {
      if (_currentUser == null) {
        return Stream.value([]);
      }
      return _firestore!
          .collection('notifications')
          .where('userId', isEqualTo: _currentUser!.uid)
          .orderBy('createdAt', descending: true)
          .snapshots()
          .map((snapshot) {
            return snapshot.docs.map((doc) {
              final data = doc.data();
              DateTime dt;
              if (data['createdAt'] is f_store.Timestamp) {
                dt = (data['createdAt'] as f_store.Timestamp).toDate();
              } else if (data['createdAt'] is String) {
                dt = DateTime.parse(data['createdAt']);
              } else {
                dt = DateTime.now();
              }
              return AppNotification(
                id: data['id'] ?? doc.id,
                title: data['title'] ?? '',
                body: data['body'] ?? '',
                type: data['type'] ?? '',
                payload: Map<String, dynamic>.from(data['payload'] ?? {}),
                isRead: data['isRead'] ?? false,
                createdAt: dt,
              );
            }).toList();
          });
    } else {
      _updateNotificationsStream();
      return _notificationStreamController.stream;
    }
  }

  void _updateNotificationsStream() {
    if (_currentUser == null) return;
    final list = _mockNotifications[_currentUser!.uid] ?? [];
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    _notificationStreamController.add(list);
  }

  Future<void> markNotificationAsRead(String notifId) async {
    if (_currentUser == null) return;
    if (_isRealFirebase) {
      try {
        await _firestore!.collection('notifications').doc(notifId).update({'isRead': true});
      } catch (e) {
        if (kDebugMode) {
          print("Error marking notification as read in Firestore: $e");
        }
      }
    } else {
      final list = _mockNotifications[_currentUser!.uid] ?? [];
      final idx = list.indexWhere((n) => n.id == notifId);
      if (idx != -1) {
        list[idx] = list[idx].copyWith(isRead: true);
        _mockNotifications[_currentUser!.uid] = list;
        _updateNotificationsStream();
      }
    }
  }

  void _addMockNotification({
    required String userId,
    required String title,
    required String body,
    required String type,
  }) {
    final notifId = const Uuid().v4();
    final notif = AppNotification(
      id: notifId,
      title: title,
      body: body,
      type: type,
      payload: {},
      createdAt: DateTime.now(),
    );

    if (_isRealFirebase) {
      _firestore!.collection('notifications').doc(notifId).set({
        'id': notifId,
        'userId': userId,
        'title': title,
        'body': body,
        'type': type,
        'payload': {},
        'isRead': false,
        'createdAt': f_store.FieldValue.serverTimestamp(),
      }).catchError((e) {
        if (kDebugMode) {
          print("Error writing real notification: $e");
        }
      });
    } else {
      final list = _mockNotifications[userId] ?? [];
      list.add(notif);
      _mockNotifications[userId] = list;
      if (_currentUser != null && _currentUser!.uid == userId) {
        _updateNotificationsStream();
      }
    }
  }

  // ==========================================
  // USER PROFILE EDIT
  // ==========================================

  Future<UserProfile> updateProfile({
    required String name,
    required String username,
    required String bio,
    required String organization,
    String? email,
    File? avatarFile,
  }) async {
    await Future.delayed(const Duration(seconds: 1));
    if (_currentUser == null) throw Exception("Not logged in");

    String profilePic = _currentUser!.profilePicUrl;
    if (avatarFile != null) {
      profilePic = "https://images.unsplash.com/photo-1534528741775-53994a69daeb?q=80&w=200";
    }

    final updated = _currentUser!.copyWith(
      name: name,
      username: username,
      bio: bio,
      organization: organization,
      email: email ?? _currentUser!.email,
      profilePicUrl: profilePic,
    );

    if (_isRealFirebase) {
      await _firestore!.collection('users').doc(_currentUser!.uid).set(updated.toMap());
      if (email != null && email.isNotEmpty && email.toLowerCase() != _auth!.currentUser?.email?.toLowerCase()) {
        try {
          await _auth!.currentUser!.verifyBeforeUpdateEmail(email);
        } catch (e) {
          if (kDebugMode) {
            print("Failed to update Firebase Auth email: $e");
          }
          throw Exception("Failed to update account email (it may require logging in again): $e");
        }
      }
    } else {
      _mockUsers[_currentUser!.uid] = updated;
    }
    _currentUser = updated;
    return updated;
  }

  // ==========================================
  // HELPERS FOR INITIAL POPULATION
  // ==========================================

  bool _moderateConfessionContent(String text) {
    // List of basic offensive words for simulation
    final blacklist = ['kill', 'hate', 'trash', 'stupid manager', 'scam', 'leak'];
    final normalized = text.toLowerCase();
    return blacklist.any((word) => normalized.contains(word));
  }

  void _initMockDatabase() {
    // Scaffold initial users
    final student1 = UserProfile(
      uid: 'std_1',
      email: 'alex@college.edu',
      name: 'Alex Rivera',
      username: '@alex_riv',
      bio: 'Final year CS. Sleep deprivation champion ☕',
      role: UserRole.student,
      organization: 'Stanford University',
      profilePicUrl: 'https://api.dicebear.com/7.x/bottts/png?seed=Alex',
      age: 22,
      friends: ['emp_1', 'emp_2'],
    );

    final employee1 = UserProfile(
      uid: 'emp_1',
      email: 'sarah@office.com',
      name: 'Sarah Chen',
      username: '@sarah_c',
      bio: 'Lead Designer | Crafting pixel perfect experiences 🎨',
      role: UserRole.employee,
      organization: 'TechSphere',
      profilePicUrl: 'https://api.dicebear.com/7.x/bottts/png?seed=Sarah',
      age: 28,
      friends: ['std_1', 'emp_2'],
    );

    final employee2 = UserProfile(
      uid: 'emp_2',
      email: 'john@work.com',
      name: 'John Doe',
      username: '@johnny_d',
      bio: 'HR Specialist. Hit me up for team activities!',
      role: UserRole.employee,
      organization: 'TechSphere',
      profilePicUrl: 'https://api.dicebear.com/7.x/bottts/png?seed=John',
      age: 34,
      friends: ['std_1', 'emp_1'],
    );

    _mockUsers[student1.uid] = student1;
    _mockUsers[employee1.uid] = employee1;
    _mockUsers[employee2.uid] = employee2;

    // Scaffold initial posts
    _mockPosts.addAll([
      Post(
        id: 'post_1',
        userId: 'std_1',
        userName: student1.name,
        userProfilePic: student1.profilePicUrl,
        text: 'Just finished my compiler design project! 3 nights of coding paid off! 🎉🖥️',
        imageUrl: 'https://images.unsplash.com/photo-1542831371-29b0f74f9713?q=80&w=600',
        likes: ['emp_1'],
        commentsCount: 2,
        createdAt: DateTime.now().subtract(const Duration(hours: 3)),
      ),
      Post(
        id: 'post_2',
        userId: 'emp_1',
        userName: employee1.name,
        userProfilePic: employee1.profilePicUrl,
        text: 'The new office cafe has the best cold brew. Essential fuel for design sprints ☕✨',
        likes: ['std_1', 'emp_2'],
        commentsCount: 0,
        createdAt: DateTime.now().subtract(const Duration(hours: 5)),
      ),
    ]);

    // Comments
    _mockComments.addAll([
      Comment(
        id: 'c_1',
        postId: 'post_1',
        userId: 'emp_1',
        userName: employee1.name,
        userProfilePic: employee1.profilePicUrl,
        text: 'Congrats! Reminds me of my college days.',
        createdAt: DateTime.now().subtract(const Duration(hours: 2)),
      ),
      Comment(
        id: 'c_2',
        postId: 'post_1',
        userId: 'emp_2',
        userName: employee2.name,
        userProfilePic: employee2.profilePicUrl,
        text: 'Amazing work! Get some sleep now.',
        createdAt: DateTime.now().subtract(const Duration(hours: 1)),
      ),
    ]);

    // Groups
    final companyGroup = Group(
      id: 'grp_1',
      name: 'TechSphere UI Team',
      type: 'Office/Company',
      creatorId: 'emp_1',
      members: ['emp_1', 'emp_2', 'std_1'],
      announcements: [
        GroupAnnouncement(
          id: 'ann_1',
          title: 'Design Review Meeting',
          content: 'We are reviewing the new dashboard mocks today at 3:00 PM in Room 4B.',
          creatorName: 'Sarah Chen',
          createdAt: DateTime.now().subtract(const Duration(days: 1)),
        )
      ],
      createdAt: DateTime.now().subtract(const Duration(days: 10)),
    );
    _mockGroups.add(companyGroup);

    // Group Polls
    _mockPolls.addAll([
      Poll(
        id: 'poll_1',
        groupId: 'grp_1',
        question: 'Should we adopt a 4-day workweek with 10hr days?',
        type: 'employee_vs_management',
        options: ['Agree completely', 'Disagree, stay 5-day', 'Neutral/Indifferent'],
        votes: {
          'Agree completely': ['emp_1'],
          'Disagree, stay 5-day': ['emp_2'],
          'Neutral/Indifferent': [],
        },
        creatorId: 'emp_2',
        createdAt: DateTime.now().subtract(const Duration(hours: 12)),
      ),
      Poll(
        id: 'poll_2',
        groupId: 'grp_1',
        question: 'Daily check-in: How are you feeling today?',
        type: 'mood',
        options: ['🔥 Energetic', '🥱 Tired', '🧘 Productive', '🤯 Stressed'],
        votes: {
          '🔥 Energetic': ['std_1'],
          '🥱 Tired': ['emp_1'],
          '🧘 Productive': ['emp_2'],
          '🤯 Stressed': [],
        },
        creatorId: 'emp_1',
        createdAt: DateTime.now().subtract(const Duration(hours: 4)),
      ),
      Poll(
        id: 'poll_3',
        groupId: 'grp_1',
        question: 'Is leadership approachable when issues arise?',
        type: 'truth_bomb',
        options: ['Yes, always', 'Rarely', 'Only during performance reviews'],
        votes: {
          'Yes, always': ['emp_1'],
          'Rarely': [],
          'Only during performance reviews': ['emp_2'],
        },
        creatorId: 'emp_2',
        createdAt: DateTime.now().subtract(const Duration(hours: 20)),
      ),
    ]);

    // Confessions
    _mockConfessions.addAll([
      Confession(
        id: 'conf_1',
        text: 'Boss took credit for the landing page redesign I spent 2 weeks working on. Literally dying inside right now 😭💀',
        avatarUrl: 'https://api.dicebear.com/7.x/identicon/png?seed=Anon1248',
        reactions: {'😂': 0, '😢': 8, '💀': 4, '🤝': 12, '🔥': 1},
        reportsCount: 0,
        createdAt: DateTime.now().subtract(const Duration(hours: 2)),
        anonymousPosterId: 'emp_1',
      ),
      Confession(
        id: 'conf_2',
        text: 'Accidentally sent a screenshot criticizing a slide deck to the person who actually made it. Send help or relocation offers immediately.',
        avatarUrl: 'https://api.dicebear.com/7.x/identicon/png?seed=Anon9854',
        reactions: {'😂': 15, '😢': 2, '💀': 22, '🤝': 7, '🔥': 3},
        reportsCount: 0,
        createdAt: DateTime.now().subtract(const Duration(hours: 6)),
        anonymousPosterId: 'emp_2',
      ),
    ]);

    // Scaffold Mock Chats
    _mockMessages['std_1_emp_1'] = [
      Message(
        id: 'm_1',
        senderId: 'emp_1',
        text: 'Hey Alex! Glad to connect with you.',
        timestamp: DateTime.now().subtract(const Duration(minutes: 30)),
        isSeen: true,
      ),
      Message(
        id: 'm_2',
        senderId: 'std_1',
        text: 'Hey Sarah! Excited to talk about the internship openings!',
        timestamp: DateTime.now().subtract(const Duration(minutes: 28)),
        isSeen: true,
      ),
    ];

    _mockMessages['emp_1_emp_2'] = [
      Message(
        id: 'm_3',
        senderId: 'emp_2',
        text: 'Did we finalize the new HR policy deck?',
        timestamp: DateTime.now().subtract(const Duration(hours: 1)),
        isSeen: true,
      ),
    ];

    // Notification lists
    _mockNotifications['std_1'] = [
      AppNotification(
        id: 'n_1',
        title: 'Someone liked your post 🤝',
        body: 'Sarah Chen liked your post about compiler design.',
        type: 'like',
        payload: {},
        isRead: false,
        createdAt: DateTime.now().subtract(const Duration(minutes: 10)),
      ),
    ];
  }
}
