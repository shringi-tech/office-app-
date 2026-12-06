// Demo mode: every repository backed by one seeded in-memory store, so the
// whole app runs offline without Firebase (PRD: demo mode is selected by a
// build flag). Demo login: any seeded account with password "demo1234".

import '../../app/repos.dart';
import '../repositories/repositories.dart';
import 'demo_auth.dart';
import 'demo_chat.dart';
import 'demo_confessions.dart';
import 'demo_groups.dart';
import 'demo_misc.dart';
import 'demo_seed.dart';
import 'demo_social.dart';
import 'demo_store.dart';

Repos createDemoRepos(LocalPrefs prefs) {
  final store = DemoStore();
  seedDemoStore(store);
  final media = DemoMediaRepository(store);
  return Repos(
    auth: DemoAuthRepository(store, prefs, media),
    profiles: DemoProfileRepository(store, media),
    social: DemoSocialRepository(store),
    feed: DemoFeedRepository(store, media),
    groups: DemoGroupRepository(store, media),
    mail: DemoMailRepository(store),
    confessions: DemoConfessionRepository(store),
    chat: DemoChatRepository(store, media),
    notifications: DemoNotificationRepository(store),
    calls: DemoCallRepository(store),
    media: media,
    push: DemoPushService(),
    prefs: prefs,
    isDemo: true,
  );
}
