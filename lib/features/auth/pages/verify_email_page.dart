import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/repos.dart';
import '../../../app/router.dart';
import '../../../app/session/session_cubit.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/ol_widgets.dart';
import '../cubit/verify_email_cubit.dart';
import '../widgets/auth_widgets.dart';
import '../widgets/code_input.dart';

/// Create account, step 2 of 2: enter the emailed code (AU-03 to AU-05).
class VerifyEmailPage extends StatelessWidget {
  const VerifyEmailPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(create: (ctx) => VerifyEmailCubit(ctx.repos.auth), child: const _VerifyView());
  }
}

class _VerifyView extends StatefulWidget {
  const _VerifyView();
  @override
  State<_VerifyView> createState() => _VerifyViewState();
}

class _VerifyViewState extends State<_VerifyView> {
  final _codeKey = GlobalKey<CodeInputState>();
  String _code = '';
  bool _routed = false;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _onSession(context.session.state);
    });
  }

  void _onSession(SessionState s) {
    if (_routed || _leaving || !mounted) return;
    if (s.status == SessionStatus.ready) {
      _routed = true;
      // First-run slides come before the dashboard (DB-01).
      routeForSession(context, s, showOnboardingFirst: true);
    }
  }

  void _verify() {
    FocusScope.of(context).unfocus();
    if (_code.length != 6) return;
    context.read<VerifyEmailCubit>().verify(_code);
  }

  /// Signs out, then shows sign-in, and Create account on top of it when
  /// [toRegister] is set.
  Future<void> _leave({required bool toRegister}) async {
    if (_leaving) return;
    setState(() => _leaving = true);
    final session = context.session;
    try {
      if (session.state.status != SessionStatus.signedOut) {
        final signedOut = session.stream.firstWhere((s) => s.status == SessionStatus.signedOut);
        await session.signOut();
        await signedOut.timeout(const Duration(seconds: 10));
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _leaving = false);
      showOLSnack(context, errorText(e));
      return;
    }
    // Let the app-level session scope route to sign-in first.
    await Future<void>.delayed(Duration.zero);
    if (mounted && (ModalRoute.of(context)?.isCurrent ?? false)) AppNav.toLoginReplace(context);
    if (toRegister) unawaited(rootNavigator.currentState?.pushNamed(Routes.register));
  }

  String _countdown(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    return MultiBlocListener(
      listeners: [
        BlocListener<SessionCubit, SessionState>(listener: (_, s) => _onSession(s)),
        BlocListener<VerifyEmailCubit, VerifyEmailState>(
          listenWhen: (a, b) => a.tick != b.tick,
          listener: (ctx, s) => showOLSnack(ctx, s.message ?? ''),
        ),
      ],
      child: BlocBuilder<VerifyEmailCubit, VerifyEmailState>(
        builder: (context, st) {
          final busy = st.verifying || _leaving;
          return Scaffold(
            appBar: OLTopBar(
              title: tr('Verify your email'),
              onBack: busy ? null : () => _leave(toRegister: false),
              actions: [
                Center(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Text(tr('Step 2 of 2'), style: TextStyle(fontFamily: OLType.sans, fontSize: 16, color: c.muted)),
                  ),
                ),
              ],
            ),
            body: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OLHeading(tr('Enter the code')),
                  const SizedBox(height: 8),
                  BlocBuilder<SessionCubit, SessionState>(
                    buildWhen: (a, b) => a.user?.email != b.user?.email,
                    builder: (context, s) => _SentTo(email: s.user?.email ?? ''),
                  ),
                  const SizedBox(height: 24),
                  CodeInput(
                    key: _codeKey,
                    enabled: !busy,
                    onChanged: (v) => setState(() => _code = v),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: st.secondsLeft > 0
                            ? Semantics(
                                label: tr('You can request a new code in {n} seconds', {'n': '${st.secondsLeft}'}),
                                child: ExcludeSemantics(
                                  child: AuthBodyText(tr('Resend code in {t}', {'t': _countdown(st.secondsLeft)}), color: c.muted),
                                ),
                              )
                            : Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: OLButton.quiet(
                                  tr('Resend code'),
                                  loading: st.resending,
                                  onPressed: busy || !st.canResend ? null : () => context.read<VerifyEmailCubit>().resend(),
                                ),
                              ),
                      ),
                      OLButton.quiet(tr('Edit details'), onPressed: busy ? null : () => _leave(toRegister: true)),
                    ],
                  ),
                  const SizedBox(height: 24),
                  OLButton(
                    tr('Verify and continue'),
                    loading: st.verifying,
                    onPressed: busy || _code.length != 6 ? null : _verify,
                  ),
                  const SizedBox(height: 24),
                  OLNote(
                    title: tr('Note'),
                    text: tr('Codes are issued by our server. Check your spam folder if you cannot see it.'),
                  ),
                  if (context.repos.isDemo) ...[
                    const SizedBox(height: 16),
                    OLNote(
                      title: tr('Demo build'),
                      text: tr('The code {code} works in demo builds only.', {'code': '123456'}),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SentTo extends StatelessWidget {
  final String email;
  const _SentTo({required this.email});

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    final base = TextStyle(fontFamily: OLType.sans, fontSize: 16, height: 1.5, color: c.body);
    if (email.isEmpty) {
      return Text(tr('We sent a 6-digit code to your email address. It expires in 10 minutes.'), style: base);
    }
    final parts = tr('We sent a 6-digit code to {email}. It expires in 10 minutes.').split('{email}');
    return Text.rich(
      TextSpan(
        style: base,
        children: [
          TextSpan(text: parts.first),
          TextSpan(text: email, style: TextStyle(fontWeight: FontWeight.w600, color: c.text)),
          if (parts.length > 1) TextSpan(text: parts.sublist(1).join(email)),
        ],
      ),
    );
  }
}
