import '../../app/repos.dart';
import '../repositories/repositories.dart';
import 'firebase_auth_repository.dart';
import 'firebase_call_repository.dart';
import 'firebase_chat_repository.dart';
import 'firebase_confession_repository.dart';
import 'firebase_feed_repository.dart';
import 'firebase_group_repository.dart';
import 'firebase_mail_repository.dart';
import 'firebase_media_repository.dart';
import 'firebase_notification_repository.dart';
import 'firebase_profile_repository.dart';
import 'firebase_push_service.dart';
import 'firebase_social_repository.dart';

/// Builds the Firebase-backed repositories. Firebase.initializeApp and App
/// Check activation must already have run.
Future<Repos> createFirebaseRepos(LocalPrefs prefs) async {
  final media = FirebaseMediaRepository();
  final profiles = FirebaseProfileRepository(media);
  final push = FirebasePushService(profiles);
  return Repos(
    auth: FirebaseAuthRepository(profiles: profiles, media: media, push: push),
    profiles: profiles,
    social: FirebaseSocialRepository(),
    feed: FirebaseFeedRepository(profiles: profiles, media: media),
    groups: FirebaseGroupRepository(profiles: profiles, media: media),
    mail: FirebaseMailRepository(),
    confessions: FirebaseConfessionRepository(),
    chat: FirebaseChatRepository(media: media),
    notifications: FirebaseNotificationRepository(),
    calls: FirebaseCallRepository(),
    media: media,
    push: push,
    prefs: prefs,
    isDemo: false,
  );
}
