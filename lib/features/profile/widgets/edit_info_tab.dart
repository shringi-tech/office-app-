import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/session/session_cubit.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/ol_widgets.dart';
import '../cubit/edit_profile_cubit.dart';
import 'profile_post_widgets.dart';

/// Edit info: name, username, bio, organisation and email (PF-01 to PF-03).
class EditInfoTab extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final TextEditingController name;
  final TextEditingController username;
  final TextEditingController bio;
  final TextEditingController organisation;
  final String email;

  const EditInfoTab({
    super.key,
    required this.formKey,
    required this.name,
    required this.username,
    required this.bio,
    required this.organisation,
    required this.email,
  });

  Future<void> _changeEmail(BuildContext context) async {
    final cubit = context.read<EditProfileCubit>();
    await showDialog<void>(
      context: context,
      builder: (_) => BlocProvider.value(value: cubit, child: _ChangeEmailDialog(current: email)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    final s = context.watch<EditProfileCubit>().state;
    return Form(
      key: formKey,
      child: ListView(
        key: const PageStorageKey('edit-info'),
        padding: const EdgeInsets.all(16),
        children: [
          OLTextField(
            label: tr('Name'),
            controller: name,
            enabled: !s.saving,
            maxLength: 60,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.name],
            validator: (v) => (v ?? '').trim().isEmpty ? tr('Enter your name') : null,
          ),
          const SizedBox(height: 16),
          OLTextField(
            label: tr('Username'),
            controller: username,
            enabled: !s.saving,
            hint: tr('@username'),
            helper: tr('3 to 20 letters, numbers, dots or underscores'),
            textInputAction: TextInputAction.next,
            validator: validateUsername,
          ),
          const SizedBox(height: 16),
          OLTextField(
            label: tr('Bio'),
            controller: bio,
            enabled: !s.saving,
            minLines: 2,
            maxLines: 5,
            maxLength: 300,
            keyboardType: TextInputType.multiline,
            textInputAction: TextInputAction.newline,
            hint: tr('A line or two about you'),
          ),
          const SizedBox(height: 16),
          OLTextField(
            label: tr('Organisation'),
            controller: organisation,
            enabled: !s.saving,
            maxLength: 80,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.organizationName],
          ),
          const SizedBox(height: 16),
          Text(tr('Email'), style: profileText(context, strong: true)),
          const SizedBox(height: 6),
          Container(
            constraints: const BoxConstraints(minHeight: OLGeometry.buttonHeight),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(border: Border.all(color: c.line), borderRadius: BorderRadius.circular(OLGeometry.controlRadius)),
            alignment: AlignmentDirectional.centerStart,
            child: Text(email, style: profileText(context)),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OLButton.outline(
              tr('Change email'),
              icon: OLIcons.email,
              expand: false,
              onPressed: s.saving ? null : () => _changeEmail(context),
            ),
          ),
          if (s.emailSentTo != null) ...[
            const SizedBox(height: 12),
            OLNote(
              title: tr('Check your inbox'),
              text: tr('We sent a confirmation link to {email}. Your email changes after you open the link and sign in again.',
                  {'email': s.emailSentTo!}),
            ),
          ],
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

class _ChangeEmailDialog extends StatefulWidget {
  final String current;
  const _ChangeEmailDialog({required this.current});
  @override
  State<_ChangeEmailDialog> createState() => _ChangeEmailDialogState();
}

class _ChangeEmailDialogState extends State<_ChangeEmailDialog> {
  final _email = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_busy || !(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<EditProfileCubit>().requestEmailChange(_email.text);
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = errorText(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    return AlertDialog(
      title: Text(tr('Change email')),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr('We will send a confirmation link to the new address. The change applies after you confirm it.'),
                style: profileText(context),
              ),
              const SizedBox(height: 16),
              OLTextField(
                label: tr('New email'),
                controller: _email,
                enabled: !_busy,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                onSubmitted: (_) => _send(),
                validator: (v) {
                  final err = validateEmail(v);
                  if (err != null) return err;
                  if ((v ?? '').trim().toLowerCase() == widget.current.toLowerCase()) {
                    return tr('This is already your email address');
                  }
                  return null;
                },
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Semantics(
                  liveRegion: true,
                  child: Text(_error!, style: TextStyle(fontFamily: OLType.sans, fontSize: 16, color: c.danger)),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        OLButton.quiet(tr('Cancel'), onPressed: _busy ? null : () => Navigator.of(context).pop()),
        OLButton(tr('Send link'), expand: false, loading: _busy, onPressed: _send),
      ],
    );
  }
}
