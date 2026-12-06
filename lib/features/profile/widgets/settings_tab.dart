import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/router.dart';
import '../../../app/session/session_cubit.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/ol_widgets.dart';
import '../../../data/models/models.dart';
import '../cubit/account_cubit.dart';
import 'profile_post_widgets.dart';

/// Settings: notifications, appearance, privacy, language and account
/// (NT-05, PF-05, LC-01 to LC-03, DB-01, AU-10, AU-12).
class SettingsTab extends StatelessWidget {
  const SettingsTab({super.key});

  static const _categories = [
    ('likes', 'Likes and comments'),
    ('groups', 'Groups'),
    ('messages', 'Messages'),
    ('friends', 'Friend requests'),
    ('calls', 'Calls'),
  ];

  Future<void> _save(BuildContext context, Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      if (context.mounted) showOLSnack(context, errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.select<SessionCubit, AppUser?>((s) => s.state.user);
    final session = context.session;
    if (user == null) return const OLLoadingList(count: 4, itemHeight: 56);
    final st = user.settings;
    final platformDark = MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    final useSystem = st.themeMode == 'system';
    final isDarkNow = st.themeMode == 'dark' || (useSystem && platformDark);

    return ListView(
      key: const PageStorageKey('settings'),
      padding: const EdgeInsets.all(16),
      children: [
        OLSectionTitle(tr('Notifications')),
        _IconSwitchRow(
          icon: OLIcons.bell,
          title: tr('Push notifications'),
          subtitle: tr('Likes, messages and requests'),
          value: st.pushEnabled,
          onChanged: (v) => _save(context, () => session.updateSettings(st.copyWith(pushEnabled: v))),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 34),
          child: Column(
            children: [
              for (final (key, label) in _categories)
                OLSwitchRow(
                  title: tr(label),
                  value: st.pushEnabled && (st.pushCategories[key] ?? true),
                  onChanged: st.pushEnabled
                      ? (v) => _save(
                          context,
                          () => session.updateSettings(st.copyWith(pushCategories: {...st.pushCategories, key: v})),
                        )
                      : null,
                ),
            ],
          ),
        ),
        const _Divider(),
        OLSectionTitle(tr('Appearance')),
        _IconSwitchRow(
          icon: OLIcons.darkMode,
          title: tr('Dark mode'),
          subtitle: useSystem ? tr('Following your device setting') : null,
          value: isDarkNow,
          onChanged: useSystem ? null : (v) => _save(context, () => session.setTheme(v ? 'dark' : 'light')),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 34),
          child: OLSwitchRow(
            title: tr('Use device setting'),
            subtitle: tr('Switch between light and dark with your device'),
            value: useSystem,
            onChanged: (v) => _save(context, () => session.setTheme(v ? 'system' : (platformDark ? 'dark' : 'light'))),
          ),
        ),
        const _Divider(),
        OLSectionTitle(tr('Privacy')),
        _IconSwitchRow(
          icon: OLIcons.lock,
          title: tr('Private profile'),
          subtitle: tr('Only friends see your posts and bio'),
          value: st.privateProfile,
          onChanged: (v) => _save(context, () => session.updateSettings(st.copyWith(privateProfile: v))),
        ),
        const _Divider(),
        _LanguageRow(onChanged: (lang) => _save(context, () => session.setLanguage(lang))),
        const _Divider(),
        OLButton.outline(tr('View introduction again'), icon: OLIcons.info, onPressed: () => AppNav.toOnboarding(context)),
        const SizedBox(height: 12),
        OLButton.outline(tr('Terms and privacy'), icon: OLIcons.lock, onPressed: () => AppNav.toTerms(context)),
        const SizedBox(height: 12),
        const _AccountActions(),
      ],
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Container(height: 1, color: context.ol.line),
      );
}

/// Switch row with a leading line icon, as on the Settings canvas.
class _IconSwitchRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  const _IconSwitchRow({required this.icon, required this.title, this.subtitle, required this.value, this.onChanged});

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    return MergeSemantics(
      child: InkWell(
        onTap: onChanged == null ? null : () => onChanged!(!value),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                ExcludeSemantics(child: Icon(icon, size: 22, color: c.head)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: profileText(context, strong: true)),
                      if (subtitle != null) Text(subtitle!, style: profileText(context, muted: true)),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Switch(value: value, onChanged: onChanged),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LanguageRow extends StatelessWidget {
  final ValueChanged<String> onChanged;
  const _LanguageRow({required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    final langs = L10n.availableLanguages;
    return ValueListenableBuilder<String>(
      valueListenable: L10n.language,
      builder: (context, current, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ExcludeSemantics(child: Icon(OLIcons.language, size: 22, color: c.head)),
              const SizedBox(width: 12),
              Expanded(child: Text(tr('App language'), style: profileText(context, strong: true))),
            ],
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            key: ValueKey(current),
            initialValue: langs.contains(current) ? current : 'English',
            isExpanded: true,
            decoration: InputDecoration(hintText: tr('App language')),
            style: profileText(context),
            dropdownColor: c.surface,
            items: [
              for (final l in langs) DropdownMenuItem(value: l, child: Text(tr(l))),
            ],
            onChanged: (v) {
              if (v != null && v != current) onChanged(v);
            },
          ),
          const SizedBox(height: 8),
          Text(tr('More languages appear here once they are fully translated.'), style: profileText(context, muted: true)),
        ],
      ),
    );
  }
}

class _AccountActions extends StatelessWidget {
  const _AccountActions();

  Future<void> _logout(BuildContext context) async {
    final err = await context.read<AccountCubit>().signOut();
    if (err != null && context.mounted) showOLSnack(context, err);
  }

  Future<void> _delete(BuildContext context) async {
    final cubit = context.read<AccountCubit>();
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => BlocProvider.value(value: cubit, child: const _DeleteAccountDialog()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final busy = context.select<AccountCubit, AccountBusy>((c) => c.state.busy);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OLButton.outline(
          tr('Log out'),
          icon: OLIcons.logout,
          loading: busy == AccountBusy.signingOut,
          onPressed: busy == AccountBusy.none ? () => _logout(context) : null,
        ),
        const SizedBox(height: 12),
        OLButton(
          tr('Delete account'),
          icon: OLIcons.delete,
          kind: OLButtonKind.danger,
          onPressed: busy == AccountBusy.none ? () => _delete(context) : null,
        ),
        const SizedBox(height: 8),
        Text(tr('Deleting your account removes your posts, comments and friend links.'), style: profileText(context, muted: true)),
        const SizedBox(height: 16),
      ],
    );
  }
}

/// Confirmation for account deletion (AU-10). Password users re-enter their
/// password; Google users confirm with their Google account.
class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog();
  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _password = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  String? _error;
  bool _obscure = true;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    final cubit = context.read<AccountCubit>();
    if (!cubit.isGoogleUser && !(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _error = null);
    final err = await cubit.deleteAccount(password: cubit.isGoogleUser ? null : _password.text);
    if (!mounted) return;
    if (err == null) {
      Navigator.of(context).pop();
    } else {
      setState(() => _error = err);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    final cubit = context.read<AccountCubit>();
    final deleting = context.select<AccountCubit, bool>((x) => x.state.busy == AccountBusy.deleting);
    return AlertDialog(
      title: Text(tr('Delete your account?')),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr('This permanently deletes your profile, posts, comments, likes, friend links, chats, saved confessions, mail drafts and group memberships. It cannot be undone.'),
                style: profileText(context),
              ),
              const SizedBox(height: 16),
              if (cubit.isGoogleUser)
                Text(tr('You will be asked to confirm with your Google account.'), style: profileText(context, muted: true))
              else
                OLTextField(
                  label: tr('Password'),
                  controller: _password,
                  obscure: _obscure,
                  enabled: !deleting,
                  autofillHints: const [AutofillHints.password],
                  validator: (v) => (v ?? '').isEmpty ? tr('Enter your password') : null,
                  onSubmitted: (_) => _confirm(),
                  suffix: IconButton(
                    tooltip: _obscure ? tr('Show password') : tr('Hide password'),
                    icon: Icon(_obscure ? OLIcons.visibility : OLIcons.visibilityOff),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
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
        OLButton.quiet(tr('Cancel'), onPressed: deleting ? null : () => Navigator.of(context).pop()),
        OLButton(
          tr('Delete account'),
          expand: false,
          kind: OLButtonKind.danger,
          loading: deleting,
          onPressed: _confirm,
        ),
      ],
    );
  }
}
