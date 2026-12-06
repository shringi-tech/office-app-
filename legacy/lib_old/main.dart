import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'core/theme/app_theme.dart';
import 'core/routes/app_routes.dart';
import 'core/services/firebase_service.dart';

// Blocs imports
import 'features/auth/presentation/bloc/auth_bloc.dart';
import 'features/home/presentation/bloc/feed_bloc.dart';
import 'features/groups/presentation/bloc/group_bloc.dart';
import 'features/smart_mail/presentation/bloc/smart_mail_bloc.dart';
import 'features/confessions/presentation/bloc/confession_bloc.dart';
import 'features/messages/presentation/bloc/message_bloc.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Initialize Firebase (and fallback to Demo Mock Mode automatically if config files are not in place)
  await FirebaseService.instance.initialize();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  static final ValueNotifier<ThemeMode> themeNotifier = ValueNotifier(ThemeMode.light);
  static final ValueNotifier<String> languageNotifier = ValueNotifier('English');

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (context, currentThemeMode, _) {
        return ValueListenableBuilder<String>(
          valueListenable: languageNotifier,
          builder: (context, currentLanguage, _) {
            return MultiBlocProvider(
              providers: [
                BlocProvider<AuthBloc>(
                  create: (context) => AuthBloc(),
                ),
                BlocProvider<FeedBloc>(
                  create: (context) => FeedBloc(),
                ),
                BlocProvider<GroupBloc>(
                  create: (context) => GroupBloc(),
                ),
                BlocProvider<SmartMailBloc>(
                  create: (context) => SmartMailBloc(),
                ),
                BlocProvider<ConfessionBloc>(
                  create: (context) => ConfessionBloc(),
                ),
                BlocProvider<MessageBloc>(
                  create: (context) => MessageBloc(),
                ),
              ],
              child: MaterialApp(
                title: 'Office Lafada',
                debugShowCheckedModeBanner: false,
                theme: AppTheme.lightTheme,
                darkTheme: AppTheme.darkTheme,
                themeMode: currentThemeMode,
                initialRoute: AppRoutes.splash,
                onGenerateRoute: AppRoutes.generateRoute,
              ),
            );
          },
        );
      },
    );
  }
}
