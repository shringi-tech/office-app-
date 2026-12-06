import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/repos.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/ol_widgets.dart';
import '../cubit/forgot_password_cubit.dart';
import '../widgets/auth_widgets.dart';

/// Password reset request with a neutral confirmation (AU-09).
class ForgotPasswordPage extends StatelessWidget {
  const ForgotPasswordPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(create: (ctx) => ForgotPasswordCubit(ctx.repos.auth), child: const _ForgotView());
  }
}

class _ForgotView extends StatefulWidget {
  const _ForgotView();
  @override
  State<_ForgotView> createState() => _ForgotViewState();
}

class _ForgotViewState extends State<_ForgotView> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    if (!(_form.currentState?.validate() ?? false)) return;
    context.read<ForgotPasswordCubit>().send(_email.text);
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ForgotPasswordCubit, ForgotPasswordState>(
      listenWhen: (a, b) => a.tick != b.tick,
      listener: (ctx, s) => showOLSnack(ctx, s.message ?? ''),
      builder: (context, st) {
        return Scaffold(
          appBar: OLTopBar(title: tr('Reset password'), onBack: () => Navigator.pop(context)),
          body: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OLHeading(tr('Forgot your password?')),
                  const SizedBox(height: 8),
                  AuthBodyText(tr('Enter your email and we will send you a link to choose a new one.')),
                  const SizedBox(height: 24),
                  OLTextField(
                    label: tr('Email'),
                    controller: _email,
                    hint: tr('you@company.com'),
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.send,
                    autofillHints: const [AutofillHints.email],
                    validator: validateEmail,
                    enabled: !st.busy,
                    onSubmitted: (_) => _submit(),
                  ),
                  const SizedBox(height: 24),
                  OLButton(
                    st.sent ? tr('Send again') : tr('Send reset link'),
                    loading: st.busy,
                    onPressed: st.busy ? null : _submit,
                  ),
                  if (st.sent) ...[
                    const SizedBox(height: 24),
                    Semantics(
                      liveRegion: true,
                      child: OLNote(
                        title: tr('Check your email'),
                        text: tr('If an account exists for that address, we have sent a reset link.'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
