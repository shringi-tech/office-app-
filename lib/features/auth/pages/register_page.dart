import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '../../../app/repos.dart';
import '../../../app/router.dart';
import '../../../core/config/app_config.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/ol_widgets.dart';
import '../../../data/models/models.dart';
import '../../../data/repositories/repositories.dart';
import '../cubit/register_cubit.dart';
import '../widgets/auth_widgets.dart';

/// Preset avatar styles. Index 0 is the initials tile (no URL).
const List<String?> _presetStyles = [null, 'initials', 'shapes', 'identicon'];

String _presetUrl(int index, String name) {
  final style = _presetStyles[index];
  if (style == null) return '';
  final seed = Uri.encodeComponent(name.trim().isEmpty ? 'Office Lafada' : name.trim());
  final colour = style == 'initials' ? '&backgroundColor=0b7743' : '';
  return 'https://api.dicebear.com/7.x/$style/png?seed=$seed$colour';
}

/// Create account, step 1 of 2 (AU-01, AU-02, NF-04).
class RegisterPage extends StatelessWidget {
  const RegisterPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (ctx) => RegisterCubit(ctx.repos.auth, ctx.repos.media),
      child: const _RegisterView(),
    );
  }
}

class _RegisterView extends StatefulWidget {
  const _RegisterView();
  @override
  State<_RegisterView> createState() => _RegisterViewState();
}

class _RegisterViewState extends State<_RegisterView> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _username = TextEditingController();
  final _age = TextEditingController();
  final _org = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _showPassword = false;
  bool _attempted = false;

  @override
  void initState() {
    super.initState();
    _name.addListener(_refresh);
    _age.addListener(_refresh);
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    _name.dispose();
    _username.dispose();
    _age.dispose();
    _org.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _back() {
    final nav = Navigator.of(context);
    if (nav.canPop()) {
      nav.pop();
    } else {
      AppNav.toLoginReplace(context);
    }
  }

  int? get _ageValue => int.tryParse(_age.text.trim());
  bool get _underAge => _ageValue != null && _ageValue! < AppConfig.minAge;

  String? _validateAge(String? v) {
    final n = int.tryParse((v ?? '').trim());
    if (n == null) return tr('Enter your age');
    if (n < AppConfig.minAge) return tr('Must be 13 or over');
    if (n > AppConfig.maxAge) return tr('Enter an age up to 100');
    return null;
  }

  void _submit(RegisterState st) {
    FocusScope.of(context).unfocus();
    setState(() => _attempted = true);
    final valid = _form.currentState?.validate() ?? false;
    if (!valid || !st.acceptedTerms) return;
    if (st.usernameCheck == UsernameCheck.taken) {
      showOLSnack(context, tr('That username is taken. Choose another.'));
      return;
    }
    context.read<RegisterCubit>().submit(RegistrationData(
          name: _name.text.trim(),
          username: canonicalUsername(_username.text),
          email: _email.text.trim(),
          password: _password.text,
          age: _ageValue!,
          role: st.role,
          // Saved as entered (AU-01).
          organization: _org.text,
          presetAvatarUrl: st.avatarFile == null ? _presetUrl(st.avatarIndex, _name.text) : '',
          avatarFile: st.avatarFile,
          acceptedTerms: st.acceptedTerms,
        ));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    return BlocConsumer<RegisterCubit, RegisterState>(
      listenWhen: (a, b) => a.tick != b.tick || (!a.done && b.done),
      listener: (ctx, s) {
        if (s.done) {
          AppNav.toVerifyReplace(ctx);
        } else {
          showOLSnack(ctx, s.message ?? '');
        }
      },
      builder: (context, st) {
        final busy = st.submitting;
        return Scaffold(
          appBar: OLTopBar(
            title: tr('Create account'),
            onBack: busy ? null : _back,
            actions: [
              Center(
                child: Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text(tr('Step 1 of 2'), style: TextStyle(fontFamily: OLType.sans, fontSize: 16, color: c.muted)),
                ),
              ),
            ],
          ),
          body: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: Form(
                    key: _form,
                    child: AutofillGroup(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _Label(tr('I am')),
                          const SizedBox(height: 6),
                          OLSegmented<UserRole>(
                            options: [(UserRole.employee, tr('Employee')), (UserRole.student, tr('Student'))],
                            value: st.role,
                            onChanged: busy ? (_) {} : context.read<RegisterCubit>().setRole,
                          ),
                          const SizedBox(height: 14),
                          OLTextField(
                            label: tr('Full name'),
                            controller: _name,
                            hint: tr('Your full name'),
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.name],
                            enabled: !busy,
                            validator: (v) => (v ?? '').trim().isEmpty ? tr('Enter your full name') : null,
                          ),
                          const SizedBox(height: 14),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    OLTextField(
                                      label: tr('Username'),
                                      controller: _username,
                                      hint: tr('@username'),
                                      textInputAction: TextInputAction.next,
                                      autofillHints: const [AutofillHints.newUsername],
                                      enabled: !busy,
                                      validator: validateUsername,
                                      onChanged: context.read<RegisterCubit>().usernameChanged,
                                    ),
                                    _UsernameStatus(st.usernameCheck),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              SizedBox(
                                width: 104,
                                child: OLTextField(
                                  label: tr('Age'),
                                  controller: _age,
                                  keyboardType: TextInputType.number,
                                  textInputAction: TextInputAction.next,
                                  maxLength: 3,
                                  enabled: !busy,
                                  validator: _validateAge,
                                ),
                              ),
                            ],
                          ),
                          if (_underAge) ...[
                            const SizedBox(height: 12),
                            OLCaution(
                              title: tr('Age requirement'),
                              text: tr('You must be at least 13 years old to create an Office Lafada account.'),
                            ),
                          ],
                          const SizedBox(height: 14),
                          _Label(tr('Avatar')),
                          const SizedBox(height: 6),
                          _AvatarPicker(name: _name.text, state: st, enabled: !busy),
                          const SizedBox(height: 14),
                          OLTextField(
                            label: tr('Organisation'),
                            controller: _org,
                            hint: st.role == UserRole.student ? tr('Your college or school') : tr('Your company'),
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.organizationName],
                            enabled: !busy,
                            validator: (v) => (v ?? '').trim().isEmpty ? tr('Enter your organisation') : null,
                          ),
                          const SizedBox(height: 14),
                          OLTextField(
                            label: tr('Email'),
                            controller: _email,
                            hint: tr('you@company.com'),
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.email],
                            enabled: !busy,
                            validator: validateEmail,
                          ),
                          const SizedBox(height: 14),
                          OLTextField(
                            label: tr('Password'),
                            controller: _password,
                            hint: tr('At least 8 characters'),
                            obscure: !_showPassword,
                            textInputAction: TextInputAction.done,
                            autofillHints: const [AutofillHints.newPassword],
                            enabled: !busy,
                            validator: validatePassword,
                            suffix: IconButton(
                              tooltip: _showPassword ? tr('Hide password') : tr('Show password'),
                              icon: Icon(_showPassword ? OLIcons.visibilityOff : OLIcons.visibility),
                              onPressed: () => setState(() => _showPassword = !_showPassword),
                            ),
                          ),
                          const SizedBox(height: 14),
                          _TermsBox(
                            value: st.acceptedTerms,
                            enabled: !busy,
                            onChanged: context.read<RegisterCubit>().setAcceptedTerms,
                          ),
                          if (_attempted && !st.acceptedTerms)
                            AuthErrorText(tr('Accept the Terms of Use and Privacy Notice to continue.')),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Container(
                decoration: BoxDecoration(border: Border(top: BorderSide(color: c.line))),
                padding: const EdgeInsets.all(16),
                child: SafeArea(
                  top: false,
                  child: OLButton(tr('Continue'), loading: busy, onPressed: busy ? null : () => _submit(st)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);
  @override
  Widget build(BuildContext context) => Text(text,
      style: TextStyle(fontFamily: OLType.sans, fontWeight: FontWeight.w600, fontSize: 16, height: 1.3, color: context.ol.text));
}

class _UsernameStatus extends StatelessWidget {
  final UsernameCheck check;
  const _UsernameStatus(this.check);

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    final (String? text, Color colour, IconData? icon) = switch (check) {
      UsernameCheck.idle => (null, c.muted, null),
      UsernameCheck.checking => (tr('Checking'), c.muted, null),
      UsernameCheck.available => (tr('Available'), c.head, OLIcons.check),
      UsernameCheck.taken => (tr('Taken'), c.danger, OLIcons.block),
    };
    if (text == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Semantics(
        liveRegion: true,
        label: tr('Username {status}', {'status': text}),
        child: ExcludeSemantics(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, size: 18, color: colour), const SizedBox(width: 4)],
              Flexible(
                child: Text(text,
                    style: TextStyle(fontFamily: OLType.sans, fontWeight: FontWeight.w600, fontSize: 16, color: colour)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AvatarPicker extends StatefulWidget {
  final String name;
  final RegisterState state;
  final bool enabled;
  const _AvatarPicker({required this.name, required this.state, required this.enabled});

  @override
  State<_AvatarPicker> createState() => _AvatarPickerState();
}

class _AvatarPickerState extends State<_AvatarPicker> {
  XFile? _file;
  Future<Uint8List>? _bytes;

  Future<Uint8List>? _bytesFor(XFile? f) {
    if (f != _file) {
      _file = f;
      _bytes = f?.readAsBytes();
    }
    return _bytes;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    final st = widget.state;
    final cubit = context.read<RegisterCubit>();
    final name = widget.name.trim().isEmpty ? tr('New user') : widget.name;
    final picked = st.avatarFile;
    final bytes = _bytesFor(picked);

    Widget tile({required bool selected, required String label, required Widget child, required VoidCallback onTap}) {
      return Semantics(
        button: true,
        selected: selected,
        label: label,
        child: ExcludeSemantics(
          child: InkWell(
            onTap: widget.enabled ? onTap : null,
            borderRadius: BorderRadius.circular(4),
            child: Container(
              width: 52,
              height: 52,
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                border: Border.all(color: selected ? c.strong : Colors.transparent, width: 2),
                borderRadius: BorderRadius.circular(4),
              ),
              child: child,
            ),
          ),
        ),
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (var i = 0; i < _presetStyles.length; i++)
          tile(
            selected: picked == null && st.avatarIndex == i,
            label: i == 0 ? tr('Initials avatar') : tr('Avatar style {n}', {'n': '$i'}),
            onTap: () => cubit.choosePreset(i),
            child: OLAvatar(name: name, url: i == 0 ? null : _presetUrl(i, widget.name)),
          ),
        if (picked != null && bytes != null)
          tile(
            selected: true,
            label: tr('Your photo'),
            onTap: () {},
            child: Container(
              decoration: BoxDecoration(border: Border.all(color: c.line), borderRadius: BorderRadius.circular(4)),
              clipBehavior: Clip.antiAlias,
              child: FutureBuilder<Uint8List>(
                future: bytes,
                builder: (_, snap) => snap.hasData
                    ? Image.memory(snap.data!, fit: BoxFit.cover)
                    : ColoredBox(color: c.tint),
              ),
            ),
          ),
        tile(
          selected: false,
          label: tr('Choose a photo from the gallery'),
          onTap: cubit.pickFromGallery,
          child: Container(
            decoration: BoxDecoration(color: c.tint, border: Border.all(color: c.line), borderRadius: BorderRadius.circular(4)),
            child: Icon(Icons.photo_camera_outlined, color: c.head, size: 22),
          ),
        ),
      ],
    );
  }
}

class _TermsBox extends StatelessWidget {
  final bool value;
  final bool enabled;
  final ValueChanged<bool> onChanged;
  const _TermsBox({required this.value, required this.enabled, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MergeSemantics(
          child: InkWell(
            onTap: enabled ? () => onChanged(!value) : null,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: OLGeometry.touch),
              child: Row(
                children: [
                  Checkbox(value: value, onChanged: enabled ? (v) => onChanged(v ?? false) : null),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(tr('I accept the Terms of Use and Privacy Notice'),
                        style: TextStyle(fontFamily: OLType.sans, fontSize: 16, height: 1.4, color: c.text)),
                  ),
                ],
              ),
            ),
          ),
        ),
        OLButton.quiet(tr('Read the Terms of Use and Privacy Notice'), onPressed: () => AppNav.toTerms(context)),
      ],
    );
  }
}
