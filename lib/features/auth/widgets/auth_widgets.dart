import 'package:flutter/material.dart';

import '../../../app/repos.dart';
import '../../../app/router.dart';
import '../../../app/session/session_cubit.dart';
import '../../../core/theme/tokens.dart';

/// Device preference key for the first-run onboarding slides (DB-01).
const String onboardingSeenKey = 'onboarding_seen';

/// Icon used for the Office Lafada brand mark on the canvas.
const IconData brandIcon = Icons.grid_view_outlined;

/// Sends the user to the right place for a known session status. Returns
/// false when the status is not yet known and nothing was done (AU-08).
bool routeForSession(BuildContext context, SessionState s, {bool showOnboardingFirst = false}) {
  final seen = context.repos.prefs.getBool(onboardingSeenKey);
  switch (s.status) {
    case SessionStatus.unknown:
    case SessionStatus.loadingProfile:
      return false;
    case SessionStatus.signedOut:
      seen ? AppNav.toLoginReplace(context) : AppNav.toOnboardingReplace(context);
    case SessionStatus.needsVerification:
      AppNav.toVerifyReplace(context);
    case SessionStatus.ready:
      (showOnboardingFirst && !seen) ? AppNav.toOnboardingReplace(context) : AppNav.toHomeReplace(context);
  }
  return true;
}

/// Small square brand mark used at the top of the sign-in screen.
class AuthBrandMark extends StatelessWidget {
  final double size;
  const AuthBrandMark({super.key, this.size = 48});

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        color: c.action,
        alignment: Alignment.center,
        child: Icon(brandIcon, size: size * 0.58, color: c.onAction),
      ),
    );
  }
}

/// Body paragraph in the canvas body style.
class AuthBodyText extends StatelessWidget {
  final String text;
  final TextAlign? align;
  final Color? color;
  const AuthBodyText(this.text, {super.key, this.align, this.color});

  @override
  Widget build(BuildContext context) {
    return Text(text,
        textAlign: align,
        style: TextStyle(fontFamily: OLType.sans, fontSize: OLType.body, height: 1.5, color: color ?? context.ol.body));
  }
}

/// Error line in the form error style, used for checkbox fields.
class AuthErrorText extends StatelessWidget {
  final String text;
  const AuthErrorText(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Text(text, style: TextStyle(fontFamily: OLType.sans, fontSize: OLType.body, height: 1.3, color: context.ol.danger)),
    );
  }
}
