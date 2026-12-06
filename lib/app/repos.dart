import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/repositories/repositories.dart';

/// All repositories, created once at start-up and provided to the widget tree
/// with [RepositoryProvider]. Read them with `context.repos`.
class Repos {
  final AuthRepository auth;
  final ProfileRepository profiles;
  final SocialRepository social;
  final FeedRepository feed;
  final GroupRepository groups;
  final MailRepository mail;
  final ConfessionRepository confessions;
  final ChatRepository chat;
  final NotificationRepository notifications;
  final CallRepository calls;
  final MediaRepository media;
  final PushService push;
  final LocalPrefs prefs;
  final bool isDemo;

  const Repos({
    required this.auth,
    required this.profiles,
    required this.social,
    required this.feed,
    required this.groups,
    required this.mail,
    required this.confessions,
    required this.chat,
    required this.notifications,
    required this.calls,
    required this.media,
    required this.push,
    required this.prefs,
    required this.isDemo,
  });
}

extension ReposX on BuildContext {
  Repos get repos => RepositoryProvider.of<Repos>(this);
}
