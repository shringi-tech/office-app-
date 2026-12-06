import 'package:flutter/material.dart';

import '../features/auth/pages/forgot_password_page.dart';
import '../features/auth/pages/login_page.dart';
import '../features/auth/pages/onboarding_page.dart';
import '../features/auth/pages/register_page.dart';
import '../features/auth/pages/splash_page.dart';
import '../features/auth/pages/terms_page.dart';
import '../features/auth/pages/verify_email_page.dart';
import '../features/chats/pages/call_page.dart';
import '../features/chats/pages/chat_room_page.dart';
import '../features/chats/pages/incoming_call_page.dart';
import '../features/confessions/pages/create_confession_page.dart';
import '../features/groups/pages/create_announcement_page.dart';
import '../features/groups/pages/create_poll_page.dart';
import '../features/groups/pages/group_detail_page.dart';
import '../features/home/pages/create_post_page.dart';
import '../features/home/pages/post_detail_page.dart';
import '../features/notifications/pages/notifications_page.dart';
import '../features/profile/pages/my_profile_page.dart';
import '../features/profile/pages/search_people_page.dart';
import '../features/profile/pages/user_profile_page.dart';
import 'shell/dashboard_shell.dart';

class Routes {
  Routes._();
  static const splash = '/';
  static const onboarding = '/onboarding';
  static const login = '/login';
  static const register = '/register';
  static const verify = '/verify';
  static const forgot = '/forgot';
  static const terms = '/terms';
  static const home = '/home';
  static const createPost = '/create-post';
  static const post = '/post';
  static const group = '/group';
  static const createPoll = '/create-poll';
  static const createAnnouncement = '/create-announcement';
  static const createConfession = '/create-confession';
  static const chat = '/chat';
  static const call = '/call';
  static const incomingCall = '/incoming-call';
  static const notifications = '/notifications';
  static const myProfile = '/me';
  static const user = '/user';
  static const search = '/search';
}

/// Global navigator, used for push-tap and incoming-call navigation.
final GlobalKey<NavigatorState> rootNavigator = GlobalKey<NavigatorState>();

class AppRouter {
  AppRouter._();

  static Route<dynamic> onGenerateRoute(RouteSettings s) {
    final a = s.arguments;
    Widget page;
    switch (s.name) {
      case Routes.splash:
        page = const SplashPage();
      case Routes.onboarding:
        page = OnboardingPage(fromSettings: a == true);
      case Routes.login:
        page = const LoginPage();
      case Routes.register:
        page = const RegisterPage();
      case Routes.verify:
        page = const VerifyEmailPage();
      case Routes.forgot:
        page = const ForgotPasswordPage();
      case Routes.terms:
        page = const TermsPage();
      case Routes.home:
        page = DashboardShell(initialTab: a is int ? a : 0);
      case Routes.createPost:
        page = CreatePostPage(startWithMedia: a is String ? a : null);
      case Routes.post:
        page = PostDetailPage(postId: a as String);
      case Routes.group:
        final m = a as GroupArgs;
        page = GroupDetailPage(groupId: m.groupId, initialTab: m.tab);
      case Routes.createPoll:
        page = CreatePollPage(groupId: a as String);
      case Routes.createAnnouncement:
        page = CreateAnnouncementPage(groupId: a as String);
      case Routes.createConfession:
        page = const CreateConfessionPage();
      case Routes.chat:
        final m = a as ChatArgs;
        page = ChatRoomPage(chatId: m.chatId, otherUid: m.otherUid);
      case Routes.call:
        page = CallPage(callId: a as String);
      case Routes.incomingCall:
        page = IncomingCallPage(callId: a as String);
      case Routes.notifications:
        page = const NotificationsPage();
      case Routes.myProfile:
        page = MyProfilePage(initialTab: a is int ? a : 0);
      case Routes.user:
        page = UserProfilePage(uid: a as String);
      case Routes.search:
        page = const SearchPeoplePage();
      default:
        page = const SplashPage();
    }
    return MaterialPageRoute(builder: (_) => page, settings: s);
  }
}

class GroupArgs {
  final String groupId;
  final int tab;
  const GroupArgs(this.groupId, {this.tab = 0});
}

class ChatArgs {
  final String chatId;
  final String otherUid;
  const ChatArgs(this.chatId, this.otherUid);
}

/// Typed navigation helpers. Screens use these instead of raw route names.
class AppNav {
  AppNav._();

  static NavigatorState _nav(BuildContext? c) => c == null ? rootNavigator.currentState! : Navigator.of(c);

  static void toLoginReplace(BuildContext c) => _nav(c).pushNamedAndRemoveUntil(Routes.login, (_) => false);
  static void toHomeReplace(BuildContext c, {int tab = 0}) =>
      _nav(c).pushNamedAndRemoveUntil(Routes.home, (_) => false, arguments: tab);
  static void toVerifyReplace(BuildContext c) => _nav(c).pushNamedAndRemoveUntil(Routes.verify, (_) => false);
  static void toOnboardingReplace(BuildContext c) => _nav(c).pushNamedAndRemoveUntil(Routes.onboarding, (_) => false);
  static Future<void> toOnboarding(BuildContext c) => _nav(c).pushNamed(Routes.onboarding, arguments: true);
  static Future<void> toRegister(BuildContext c) => _nav(c).pushNamed(Routes.register);
  static Future<void> toForgot(BuildContext c) => _nav(c).pushNamed(Routes.forgot);
  static Future<void> toTerms(BuildContext c) => _nav(c).pushNamed(Routes.terms);
  static Future<void> toCreatePost(BuildContext c, {String? media}) => _nav(c).pushNamed(Routes.createPost, arguments: media);
  static Future<void> toPost(BuildContext? c, String postId) => _nav(c).pushNamed(Routes.post, arguments: postId);
  static Future<void> toGroup(BuildContext? c, String groupId, {int tab = 0}) =>
      _nav(c).pushNamed(Routes.group, arguments: GroupArgs(groupId, tab: tab));
  static Future<void> toCreatePoll(BuildContext c, String groupId) => _nav(c).pushNamed(Routes.createPoll, arguments: groupId);
  static Future<void> toCreateAnnouncement(BuildContext c, String groupId) =>
      _nav(c).pushNamed(Routes.createAnnouncement, arguments: groupId);
  static Future<void> toCreateConfession(BuildContext c) => _nav(c).pushNamed(Routes.createConfession);
  static Future<void> toChat(BuildContext? c, String chatId, String otherUid) =>
      _nav(c).pushNamed(Routes.chat, arguments: ChatArgs(chatId, otherUid));
  static Future<void> toCall(BuildContext? c, String callId) => _nav(c).pushNamed(Routes.call, arguments: callId);
  static Future<void> toIncomingCall(BuildContext? c, String callId) => _nav(c).pushNamed(Routes.incomingCall, arguments: callId);
  static Future<void> toNotifications(BuildContext c) => _nav(c).pushNamed(Routes.notifications);
  static Future<void> toMyProfile(BuildContext c, {int tab = 0}) => _nav(c).pushNamed(Routes.myProfile, arguments: tab);
  static Future<void> toUser(BuildContext? c, String uid) => _nav(c).pushNamed(Routes.user, arguments: uid);
  static Future<void> toSearch(BuildContext c) => _nav(c).pushNamed(Routes.search);
}
