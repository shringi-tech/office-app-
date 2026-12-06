import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/repos.dart';
import '../../../app/session/session_cubit.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/ol_widgets.dart';
import '../../../data/models/models.dart';
import '../cubit/account_cubit.dart';
import '../cubit/activity_cubit.dart';
import '../cubit/edit_profile_cubit.dart';
import '../widgets/activity_tab.dart';
import '../widgets/edit_info_tab.dart';
import '../widgets/profile_post_widgets.dart';
import '../widgets/settings_tab.dart';

/// My profile with Edit info, My activity and Settings tabs (PF-01 to PF-05).
class MyProfilePage extends StatelessWidget {
  final int initialTab;
  const MyProfilePage({super.key, this.initialTab = 0});

  @override
  Widget build(BuildContext context) {
    final repos = context.repos;
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => EditProfileCubit(repos)),
        BlocProvider(create: (_) => ActivityCubit(repos, context.uid)),
        BlocProvider(create: (_) => AccountCubit(repos, context.session)),
      ],
      child: _MyProfileView(initialTab: initialTab.clamp(0, 2)),
    );
  }
}

class _MyProfileView extends StatefulWidget {
  final int initialTab;
  const _MyProfileView({required this.initialTab});
  @override
  State<_MyProfileView> createState() => _MyProfileViewState();
}

class _MyProfileViewState extends State<_MyProfileView> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 3, vsync: this, initialIndex: widget.initialTab);
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _username = TextEditingController();
  final _bio = TextEditingController();
  final _org = TextEditingController();

  @override
  void initState() {
    super.initState();
    final p = context.me;
    if (p != null) _fill(p);
    _tabs.addListener(() {
      if (!_tabs.indexIsChanging && mounted) setState(() {});
    });
  }

  void _fill(PublicProfile p) {
    _name.text = p.name;
    _username.text = p.username.startsWith('@') ? p.username : '@${p.username}';
    _bio.text = p.bio;
    _org.text = p.organization;
  }

  @override
  void dispose() {
    _tabs.dispose();
    _name.dispose();
    _username.dispose();
    _bio.dispose();
    _org.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final err = await context.read<EditProfileCubit>().pickAvatar();
    if (!mounted) return;
    if (err != null) {
      showOLSnack(context, err);
    } else if (_tabs.index != 0 && context.read<EditProfileCubit>().state.avatar != null) {
      _tabs.animateTo(0);
    }
  }

  Future<void> _save() async {
    final base = context.me;
    if (base == null) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final session = context.session;
    try {
      final result = await context.read<EditProfileCubit>().save(
            base,
            name: _name.text,
            username: _username.text,
            bio: _bio.text,
            organization: _org.text,
          );
      session.updateLocalProfile(result);
      if (!mounted) return;
      _fill(result);
      showOLSnack(context, tr('Profile saved'));
    } catch (e) {
      if (mounted) showOLSnack(context, errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = context.select<SessionCubit, String>((s) => s.state.user?.email ?? '');
    final edit = context.watch<EditProfileCubit>().state;
    return Scaffold(
      appBar: OLTopBar(title: tr('My profile'), onBack: () => Navigator.pop(context)),
      body: Column(
        children: [
          _Header(onPick: edit.saving ? null : _pickPhoto),
          TabBar(
            controller: _tabs,
            tabs: [
              Tab(text: tr('Edit info')),
              Tab(text: tr('My activity')),
              Tab(text: tr('Settings')),
            ],
          ),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: [
                EditInfoTab(
                  formKey: _formKey,
                  name: _name,
                  username: _username,
                  bio: _bio,
                  organisation: _org,
                  email: email,
                ),
                const ActivityTab(),
                const SettingsTab(),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: _tabs.index == 0 ? _SaveBar(onSave: _save) : null,
    );
  }
}

class _Header extends StatelessWidget {
  final VoidCallback? onPick;
  const _Header({required this.onPick});

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    final p = context.select<SessionCubit, PublicProfile?>((s) => s.state.profile);
    final edit = context.watch<EditProfileCubit>().state;
    final name = p?.name ?? '';
    final Widget avatar = edit.avatarBytes != null
        ? Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(border: Border.all(color: c.line), borderRadius: BorderRadius.circular(OLGeometry.cardRadius)),
            clipBehavior: Clip.antiAlias,
            child: Image.memory(edit.avatarBytes!, fit: BoxFit.cover, width: 88, height: 88),
          )
        : OLAvatar.large(name: name, url: p?.profilePicUrl);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Semantics(
            button: true,
            label: tr('Change photo'),
            child: InkWell(
              onTap: onPick,
              borderRadius: BorderRadius.circular(OLGeometry.cardRadius),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  ExcludeSemantics(child: avatar),
                  Positioned(
                    right: -4,
                    bottom: -4,
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: c.action,
                        border: Border.all(color: c.surface, width: 2),
                        borderRadius: BorderRadius.circular(OLGeometry.controlRadius),
                      ),
                      child: Icon(OLIcons.photo, size: 18, color: c.onAction),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: profileText(context, strong: true, size: OLType.h3)),
                Text(p?.username ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: profileText(context, muted: true)),
                if (p != null) ...[
                  const SizedBox(height: 4),
                  OLTag(tr(p.roleLabel)),
                ],
                if (edit.avatar != null) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Flexible(child: Text(tr('New photo, not saved yet'), style: profileText(context, muted: true))),
                      IconButton(
                        tooltip: tr('Remove new photo'),
                        icon: const Icon(OLIcons.close),
                        onPressed: edit.saving ? null : context.read<EditProfileCubit>().clearAvatar,
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SaveBar extends StatelessWidget {
  final VoidCallback onSave;
  const _SaveBar({required this.onSave});

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    final s = context.watch<EditProfileCubit>().state;
    final pct = s.progress == null ? null : (s.progress!.clamp(0, 1) * 100).round();
    return SafeArea(
      top: false,
      child: Container(
        decoration: BoxDecoration(color: c.surface, border: Border(top: BorderSide(color: c.line))),
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (s.saving && s.avatar != null && pct != null) ...[
              OLBar(value: s.progress!),
              const SizedBox(height: 4),
              Semantics(
                liveRegion: true,
                child: Text(tr('Uploading photo, {n} per cent', {'n': countFormat(pct)}), style: profileText(context, muted: true)),
              ),
              const SizedBox(height: 8),
            ],
            OLButton(tr('Save changes'), loading: s.saving, onPressed: onSave),
          ],
        ),
      ),
    );
  }
}
