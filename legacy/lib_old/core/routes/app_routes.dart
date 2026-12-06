import 'package:flutter/material.dart';

// Splash / Auth imports
import '../../features/auth/presentation/pages/splash_page.dart';
import '../../features/auth/presentation/pages/onboarding_page.dart';
import '../../features/auth/presentation/pages/login_page.dart';
import '../../features/auth/presentation/pages/register_page.dart';
import '../../features/auth/presentation/pages/forgot_password_page.dart';

// Main dashboard and features
import '../../features/dashboard/presentation/pages/dashboard_page.dart';
import '../../features/home/presentation/pages/create_post_page.dart';
import '../../features/groups/presentation/pages/group_detail_page.dart';
import '../../features/confessions/presentation/pages/create_confession_page.dart';
import '../../features/messages/presentation/pages/chat_room_page.dart';
import '../../features/messages/presentation/pages/call_page.dart';
import '../../features/profile/presentation/pages/edit_profile_page.dart';
import '../../features/profile/presentation/pages/search_users_page.dart';
import '../../features/profile/presentation/pages/user_profile_page.dart';

class AppRoutes {
  static const String splash = '/';
  static const String onboarding = '/onboarding';
  static const String login = '/login';
  static const String register = '/register';
  static const String forgotPassword = '/forgot-password';
  
  static const String dashboard = '/dashboard';
  static const String createPost = '/create-post';
  static const String groupDetail = '/group-detail';
  static const String createConfession = '/create-confession';
  static const String chatRoom = '/chat';
  static const String call = '/call';
  static const String editProfile = '/edit-profile';
  static const String searchUsers = '/search-users';
  static const String userProfile = '/user-profile';

  static Route<dynamic> generateRoute(RouteSettings settings) {
    switch (settings.name) {
      case splash:
        return _slideRoute(const SplashPage());
      case onboarding:
        return _slideRoute(const OnboardingPage());
      case login:
        return _slideRoute(const LoginPage());
      case register:
        return _slideRoute(const RegisterPage());
      case forgotPassword:
        return _slideRoute(const ForgotPasswordPage());
      case dashboard:
        return _slideRoute(const DashboardPage());
      case createPost:
        return _slideRoute(const CreatePostPage());
      case groupDetail:
        final args = settings.arguments as Map<String, dynamic>;
        return _slideRoute(GroupDetailPage(
          groupId: args['groupId'] as String,
          groupName: args['groupName'] as String,
        ));
      case createConfession:
        return _slideRoute(const CreateConfessionPage());
      case chatRoom:
        final args = settings.arguments as Map<String, dynamic>;
        return _slideRoute(ChatRoomPage(
          chatId: args['chatId'] as String,
          otherName: args['otherName'] as String,
          otherId: args['otherId'] as String,
          otherAvatar: args['otherAvatar'] as String,
        ));
      case call:
        final args = settings.arguments as Map<String, dynamic>;
        return _slideRoute(CallPage(
          channelId: args['channelId'] as String,
          callerName: args['callerName'] as String,
          isVideo: args['isVideo'] as bool,
        ));
      case editProfile:
        return _slideRoute(const EditProfilePage());
      case searchUsers:
        return _slideRoute(const SearchUsersPage());
      case userProfile:
        final args = settings.arguments as Map<String, dynamic>;
        return _slideRoute(UserProfilePage(
          userId: args['userId'] as String,
        ));
      default:
        return MaterialPageRoute(
          builder: (_) => Scaffold(
            body: Center(
              child: Text('No route defined for ${settings.name}'),
            ),
          ),
        );
    }
  }

  static PageRouteBuilder _slideRoute(Widget page) {
    return PageRouteBuilder(
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        const begin = Offset(1.0, 0.0);
        const end = Offset.zero;
        const curve = Curves.easeInOutCubic;
        var tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
        return SlideTransition(
          position: animation.drive(tween),
          child: child,
        );
      },
      transitionDuration: const Duration(milliseconds: 400),
    );
  }
}
