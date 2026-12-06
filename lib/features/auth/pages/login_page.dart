import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/repos.dart';
import '../../../app/router.dart';
import '../../../app/session/session_cubit.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/ol_widgets.dart';
import '../cubit/login_cubit.dart';
import '../widgets/auth_widgets.dart';

/// Sign in with email and password or with Google (AU-05 to AU-07).
class LoginPage extends StatelessWidget {
  const LoginPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(create: (ctx) => LoginCubit(ctx.repos.auth), child: const _LoginView());
  }
}

class _LoginView extends StatefulWidget {
  const _LoginView();
  @override
  State<_LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<_LoginView> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _showPassword = false;
  bool _routed = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _onSession(BuildContext context, SessionState s) {
    // Only the visible sign-in screen routes; another screen on top (such as
    // Create account) handles its own navigation.
    if (_routed || !(ModalRoute.of(context)?.isCurrent ?? false)) return;
    if (s.status == SessionStatus.ready) {
      _routed = true;
      AppNav.toHomeReplace(context);
    } else if (s.status == SessionStatus.needsVerification) {
      _routed = true;
      AppNav.toVerifyReplace(context);
    }
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    if (!(_form.currentState?.validate() ?? false)) return;
    context.read<LoginCubit>().signIn(_email.text, _password.text);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    return MultiBlocListener(
      listeners: [
        BlocListener<SessionCubit, SessionState>(listener: _onSession),
        BlocListener<LoginCubit, LoginState>(
          listenWhen: (a, b) => a.tick != b.tick,
          listener: (ctx, s) => showOLSnack(ctx, s.message ?? ''),
        ),
      ],
      child: BlocBuilder<LoginCubit, LoginState>(
        builder: (context, st) {
          return Scaffold(
            body: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
                child: Form(
                  key: _form,
                  child: AutofillGroup(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Align(alignment: AlignmentDirectional.centerStart, child: AuthBrandMark()),
                        const SizedBox(height: 20),
                        OLHeading(tr('Welcome back')),
                        const SizedBox(height: 8),
                        AuthBodyText(tr('Sign in to Office Lafada.')),
                        const SizedBox(height: 24),
                        OLTextField(
                          label: tr('Email'),
                          controller: _email,
                          hint: tr('you@company.com'),
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          autofillHints: const [AutofillHints.email],
                          validator: validateEmail,
                          enabled: !st.busy,
                        ),
                        const SizedBox(height: 24),
                        OLTextField(
                          label: tr('Password'),
                          controller: _password,
                          hint: tr('Your password'),
                          obscure: !_showPassword,
                          textInputAction: TextInputAction.done,
                          autofillHints: const [AutofillHints.password],
                          onSubmitted: (_) => _submit(),
                          enabled: !st.busy,
                          validator: (v) => (v ?? '').isEmpty ? tr('Enter your password') : null,
                          suffix: IconButton(
                            tooltip: _showPassword ? tr('Hide password') : tr('Show password'),
                            icon: Icon(_showPassword ? OLIcons.visibilityOff : OLIcons.visibility),
                            onPressed: () => setState(() => _showPassword = !_showPassword),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: OLButton.quiet(tr('Forgot password?'), onPressed: st.busy ? null : () => AppNav.toForgot(context)),
                        ),
                        const SizedBox(height: 16),
                        OLButton(
                          tr('Sign in'),
                          loading: st.running == LoginAction.password,
                          onPressed: st.busy ? null : _submit,
                        ),
                        const SizedBox(height: 24),
                        Row(
                          children: [
                            Expanded(child: Divider(color: c.line, height: 1)),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              child: AuthBodyText(tr('or'), color: c.muted),
                            ),
                            Expanded(child: Divider(color: c.line, height: 1)),
                          ],
                        ),
                        const SizedBox(height: 24),
                        OLButton.outline(
                          tr('Continue with Google'),
                          icon: OLIcons.google,
                          loading: st.running == LoginAction.google,
                          onPressed: st.busy ? null : () => context.read<LoginCubit>().signInWithGoogle(),
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            AuthBodyText(tr('New here?')),
                            OLButton.quiet(tr('Create an account'), onPressed: st.busy ? null : () => AppNav.toRegister(context)),
                          ],
                        ),
                        if (context.repos.isDemo) ...[
                          const SizedBox(height: 16),
                          OLNote(
                            title: tr('Demo build'),
                            text: tr('Sign in with {email} and the password {password}.',
                                {'email': 'alex@college.edu', 'password': 'demo1234'}),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
