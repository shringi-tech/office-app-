import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../core/l10n/l10n.dart';
import '../core/theme/app_theme.dart';
import '../data/models/models.dart';
import 'notification_nav.dart';
import 'repos.dart';
import 'router.dart';
import 'session/badges_cubit.dart';
import 'session/session_cubit.dart';

class OfficeLafadaApp extends StatelessWidget {
  final Repos repos;
  const OfficeLafadaApp({super.key, required this.repos});

  @override
  Widget build(BuildContext context) {
    return RepositoryProvider.value(
      value: repos,
      child: BlocProvider(
        create: (_) => SessionCubit(repos),
        child: const _AppView(),
      ),
    );
  }
}

class _AppView extends StatelessWidget {
  const _AppView();

  @override
  Widget build(BuildContext context) {
    final session = context.read<SessionCubit>();
    return ValueListenableBuilder<String>(
      valueListenable: L10n.language,
      builder: (context, lang, _) => ValueListenableBuilder<String>(
        valueListenable: session.themeMode,
        builder: (context, mode, _) => MaterialApp(
          title: 'Office Lafada',
          debugShowCheckedModeBanner: false,
          navigatorKey: rootNavigator,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: switch (mode) {
            'dark' => ThemeMode.dark,
            'system' => ThemeMode.system,
            _ => ThemeMode.light,
          },
          locale: L10n.localeFor(lang),
          supportedLocales: L10n.supportedLocales,
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          initialRoute: Routes.splash,
          onGenerateRoute: AppRouter.onGenerateRoute,
          builder: (context, child) => _SessionScope(child: child ?? const SizedBox()),
        ),
      ),
    );
  }
}

/// Provides [BadgesCubit] while signed in, routes on sign-out, and listens
/// for incoming calls and push-message taps.
class _SessionScope extends StatefulWidget {
  final Widget child;
  const _SessionScope({required this.child});
  @override
  State<_SessionScope> createState() => _SessionScopeState();
}

class _SessionScopeState extends State<_SessionScope> {
  BadgesCubit? _badges;
  String? _badgeUid;
  StreamSubscription<List<CallSession>>? _callSub;
  StreamSubscription<Map<String, String>>? _pushSub;
  final Set<String> _shownCalls = {};
  SessionStatus? _lastStatus;

  @override
  void initState() {
    super.initState();
    final repos = context.read<Repos>();
    _pushSub = repos.push.taps.listen((data) {
      final type = data['type'] ?? '';
      openNotificationTarget(null, type, data);
    });
  }

  void _onSession(SessionState s) {
    final repos = context.read<Repos>();
    if (s.isReady && s.uid != null && s.uid != _badgeUid) {
      _badges?.close();
      _badgeUid = s.uid;
      _badges = BadgesCubit(repos, s.uid!);
      _callSub?.cancel();
      _callSub = repos.calls.incoming(s.uid!).listen((calls) {
        for (final call in calls) {
          if (call.status == CallStatus.ringing && _shownCalls.add(call.id)) {
            AppNav.toIncomingCall(null, call.id);
          }
        }
      }, onError: (_) {});
      setState(() {});
    }
    if (s.status == SessionStatus.signedOut) {
      _callSub?.cancel();
      _badges?.close();
      _badges = null;
      _badgeUid = null;
      if (_lastStatus != null && _lastStatus != SessionStatus.signedOut && _lastStatus != SessionStatus.unknown) {
        rootNavigator.currentState?.pushNamedAndRemoveUntil(Routes.login, (_) => false);
      }
      setState(() {});
    }
    _lastStatus = s.status;
  }

  @override
  void dispose() {
    _callSub?.cancel();
    _pushSub?.cancel();
    _badges?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final child = BlocListener<SessionCubit, SessionState>(listener: (_, s) => _onSession(s), child: widget.child);
    final badges = _badges;
    if (badges == null) {
      // Screens shown before sign-in never read badges; provide an empty one
      // so the type is always available.
      return BlocProvider<BadgesCubit>.value(value: _EmptyBadges.instance(context.read<Repos>()), child: child);
    }
    return BlocProvider<BadgesCubit>.value(value: badges, child: child);
  }
}

/// A badges cubit with no subscriptions, used before sign-in.
class _EmptyBadges extends BadgesCubit {
  static _EmptyBadges? _i;
  _EmptyBadges(super.r) : super.empty();
  static _EmptyBadges instance(Repos r) => _i ??= _EmptyBadges(r);
}
