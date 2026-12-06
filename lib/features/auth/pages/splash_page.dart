import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/session/session_cubit.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/tokens.dart';
import '../widgets/auth_widgets.dart';

/// Brand screen shown on cold start. It waits until the session knows both
/// the auth state and the profile before routing, and routes once (AU-08).
class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> {
  bool _routed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _route(context.session.state);
    });
  }

  void _route(SessionState s) {
    if (_routed || !mounted) return;
    if (routeForSession(context, s)) _routed = true;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    // Light theme: white on brand green, as on the canvas. Dark theme keeps
    // the dark surface with the light green heading colour.
    final bg = context.isDark ? c.surface : c.brand;
    final fg = context.isDark ? c.head : c.onAction;
    final body = context.isDark ? c.text : c.onAction;
    return BlocListener<SessionCubit, SessionState>(
      listener: (_, s) => _route(s),
      child: Scaffold(
        backgroundColor: bg,
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 96,
                          height: 96,
                          decoration: BoxDecoration(border: Border.all(color: fg, width: 2)),
                          alignment: Alignment.center,
                          child: ExcludeSemantics(child: Icon(brandIcon, size: 48, color: fg)),
                        ),
                        const SizedBox(height: 24),
                        Semantics(
                          header: true,
                          child: Text(
                            tr('Office Lafada'),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontFamily: OLType.serif,
                                fontWeight: FontWeight.w600,
                                fontSize: OLType.display,
                                height: 1.1,
                                letterSpacing: -0.4,
                                color: fg),
                          ),
                        ),
                        const SizedBox(height: 24),
                        AuthBodyText(tr('Work & Student Venting Hub'), align: TextAlign.center, color: body),
                        const SizedBox(height: 24),
                        Container(width: 64, height: 6, color: c.accent),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(32, 0, 32, 32),
                child: Semantics(
                  liveRegion: true,
                  label: tr('Loading your workspace'),
                  child: ExcludeSemantics(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2, color: body)),
                        const SizedBox(height: 12),
                        AuthBodyText(tr('Loading your workspace'), align: TextAlign.center, color: body),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
