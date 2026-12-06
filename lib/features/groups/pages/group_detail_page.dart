import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/repos.dart';
import '../../../app/router.dart';
import '../../../app/session/session_cubit.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/ol_widgets.dart';
import '../../../data/models/models.dart';
import '../cubit/group_detail_cubit.dart';
import '../cubit/invite_cubit.dart';
import '../widgets/group_widgets.dart';

/// One group with Announcements, Polls and Members tabs (PRD 6.4).
class GroupDetailPage extends StatelessWidget {
  final String groupId;
  final int initialTab;
  const GroupDetailPage({super.key, required this.groupId, this.initialTab = 0});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (ctx) => GroupDetailCubit(ctx.repos.groups, groupId, ctx.uid),
      child: _GroupDetailView(groupId: groupId, initialTab: initialTab),
    );
  }
}

enum _MenuAction { leave, settings, delete }

class _GroupDetailView extends StatefulWidget {
  final String groupId;
  final int initialTab;
  const _GroupDetailView({required this.groupId, required this.initialTab});

  @override
  State<_GroupDetailView> createState() => _GroupDetailViewState();
}

class _GroupDetailViewState extends State<_GroupDetailView> with SingleTickerProviderStateMixin {
  late final TabController _tabs =
      TabController(length: 3, vsync: this, initialIndex: widget.initialTab.clamp(0, 2).toInt());

  @override
  void initState() {
    super.initState();
    _tabs.addListener(_onTab);
  }

  void _onTab() {
    if (!_tabs.indexIsChanging && mounted) setState(() {});
  }

  @override
  void dispose() {
    _tabs.removeListener(_onTab);
    _tabs.dispose();
    super.dispose();
  }

  GroupDetailCubit get _cubit => context.read<GroupDetailCubit>();

  Future<void> _onMenu(_MenuAction a) async {
    final g = _cubit.state.group;
    if (g == null) return;
    switch (a) {
      case _MenuAction.leave:
        final ok = await confirmOL(context,
            title: tr('Leave group?'),
            message: tr('You will stop seeing announcements and polls from {group}.', {'group': g.name}),
            confirmLabel: tr('Leave'),
            destructive: true);
        if (!ok || !mounted) return;
        await _finish(_cubit.leave, tr('You left {group}', {'group': g.name}));
      case _MenuAction.delete:
        final ok = await confirmOL(context,
            title: tr('Delete group?'),
            message: tr('This removes {group}, its announcements and polls for everyone. This cannot be undone.',
                {'group': g.name}),
            confirmLabel: tr('Delete'),
            destructive: true);
        if (!ok || !mounted) return;
        await _finish(_cubit.deleteGroup, tr('Group deleted'));
      case _MenuAction.settings:
        await showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          builder: (_) => BlocProvider.value(value: _cubit, child: const _SettingsSheet()),
        );
    }
  }

  /// Runs a leave or delete action, then closes the page.
  Future<void> _finish(Future<void> Function() action, String done) async {
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    try {
      await action();
      if (!mounted) return;
      nav.pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(done)));
    } catch (e) {
      if (mounted) showOLSnack(context, errorText(e));
    }
  }

  Widget? _fab(GroupDetailState s) {
    if (!s.isMember || s.group == null) return null;
    return switch (_tabs.index) {
      0 when s.canPost => OLFab(
          label: tr('Announce'),
          icon: OLIcons.megaphone,
          heroTag: 'group-announce',
          onPressed: () => AppNav.toCreateAnnouncement(context, widget.groupId),
        ),
      1 => OLFab(
          label: tr('New poll'),
          icon: OLIcons.poll,
          heroTag: 'group-poll',
          onPressed: () => AppNav.toCreatePoll(context, widget.groupId),
        ),
      _ => null,
    };
  }

  List<PopupMenuEntry<_MenuAction>> _menuItems(GroupDetailState s) => [
        if (s.isMember && !s.isOwner) PopupMenuItem(value: _MenuAction.leave, child: Text(tr('Leave group'))),
        if (s.isOwner) PopupMenuItem(value: _MenuAction.settings, child: Text(tr('Group settings'))),
        if (s.isOwner) PopupMenuItem(value: _MenuAction.delete, child: Text(tr('Delete group'))),
      ];

  @override
  Widget build(BuildContext context) {
    final s = context.watch<GroupDetailCubit>().state;
    final g = s.group;
    final items = _menuItems(s);
    final busy = s.busy.contains('leave') || s.busy.contains('delete');

    Widget body;
    if (!s.groupLoaded) {
      body = const OLLoadingList();
    } else if (s.groupError != null && g == null) {
      body = OLErrorView(message: s.groupError!, onRetry: _cubit.retryGroup);
    } else if (g == null) {
      body = OLEmptyState(
        icon: OLIcons.groups,
        title: tr('Group not found'),
        message: tr('This group no longer exists.'),
        actionLabel: tr('Back to groups'),
        onAction: () => Navigator.pop(context),
      );
    } else {
      body = Column(
        children: [
          _Header(group: g, state: s),
          if (busy) const LinearProgressIndicator(minHeight: 2),
          if (!s.roleLoaded)
            const Expanded(child: OLLoadingList())
          else if (!s.isMember)
            Expanded(child: _NotMember(group: g))
          else ...[
            TabBar(
              controller: _tabs,
              tabs: [Tab(text: tr('Announcements')), Tab(text: tr('Polls')), Tab(text: tr('Members'))],
            ),
            Expanded(
              child: TabBarView(
                controller: _tabs,
                children: [
                  _AnnouncementsTab(groupId: widget.groupId),
                  _PollsTab(groupId: widget.groupId),
                  const _MembersTab(),
                ],
              ),
            ),
          ],
        ],
      );
    }

    return Scaffold(
      appBar: OLTopBar(
        title: g?.name ?? tr('Group'),
        onBack: () => Navigator.pop(context),
        actions: [
          if (items.isNotEmpty)
            PopupMenuButton<_MenuAction>(
              icon: const Icon(OLIcons.more),
              tooltip: tr('Group options'),
              enabled: !busy,
              onSelected: _onMenu,
              itemBuilder: (_) => items,
            ),
        ],
      ),
      body: body,
      floatingActionButton: _fab(s),
    );
  }
}

// ---------------------------------------------------------------- header

class _Header extends StatelessWidget {
  final Group group;
  final GroupDetailState state;
  const _Header({required this.group, required this.state});

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    final role = state.myRole;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: c.tint, border: Border(bottom: BorderSide(color: c.line))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OLTag(tr(group.type)),
              Text(memberCountText(group.memberCount), style: mutedStyle(context)),
              Text(group.isOpen ? tr('Open group') : tr('Closed group'), style: mutedStyle(context)),
            ],
          ),
          if (role != null) ...[
            const SizedBox(height: 8),
            Text(tr('Your role: {role}', {'role': roleWord(role)}),
                style: TextStyle(fontFamily: OLType.sans, fontSize: 16, color: c.text)),
          ],
        ],
      ),
    );
  }
}

class _NotMember extends StatelessWidget {
  final Group group;
  const _NotMember({required this.group});

  Future<void> _join(BuildContext context) async {
    try {
      final status = await context.read<GroupDetailCubit>().requestJoin();
      if (!context.mounted) return;
      showOLSnack(context,
          status == 'joined' ? tr('You joined {group}', {'group': group.name}) : tr('Request sent. An admin will review it.'));
    } catch (e) {
      if (context.mounted) showOLSnack(context, errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<GroupDetailCubit>().state;
    if (s.pendingRequest) {
      return OLEmptyState(
        icon: OLIcons.lock,
        title: tr('Request sent'),
        message: tr('An owner or admin will review your request. You will see the group once they approve it.'),
        actionLabel: tr('Back to groups'),
        onAction: () => Navigator.pop(context),
      );
    }
    final busy = s.busy.contains('join');
    return Column(
      children: [
        Expanded(
          child: OLEmptyState(
            icon: group.isOpen ? OLIcons.groups : OLIcons.lock,
            title: tr('Join to see this group'),
            message: group.isOpen
                ? tr('Anyone can join this group. Members see announcements, polls and the member list.')
                : tr('Admins approve requests. Members see announcements, polls and the member list.'),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: OLButton(
            group.isOpen ? tr('Join') : tr('Request to join'),
            loading: busy,
            onPressed: () => _join(context),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- announcements

class _AnnouncementsTab extends StatelessWidget {
  final String groupId;
  const _AnnouncementsTab({required this.groupId});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<GroupDetailCubit>().state;
    final list = s.announcements;
    if (list == null) {
      if (s.announcementsError != null) {
        return OLErrorView(message: s.announcementsError!, onRetry: context.read<GroupDetailCubit>().retryAnnouncements);
      }
      return const OLLoadingList();
    }
    if (list.isEmpty) {
      return OLEmptyState(
        icon: OLIcons.megaphone,
        title: tr('No announcements yet'),
        message: s.canPost
            ? tr('Share news, reminders and updates with everyone in the group.')
            : tr('Announcements from the group owner and admins will appear here.'),
        actionLabel: s.canPost ? tr('Announce') : null,
        onAction: s.canPost ? () => AppNav.toCreateAnnouncement(context, groupId) : null,
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      itemCount: list.length,
      separatorBuilder: (_, _) => const SizedBox(height: 16),
      itemBuilder: (_, i) => AnnouncementCard(key: ValueKey(list[i].id), item: list[i]),
    );
  }
}

// ---------------------------------------------------------------- polls

class _PollsTab extends StatelessWidget {
  final String groupId;
  const _PollsTab({required this.groupId});

  Future<void> _vote(BuildContext context, Poll p, int option) async {
    try {
      await context.read<GroupDetailCubit>().vote(p.id, option);
    } catch (e) {
      if (context.mounted) showOLSnack(context, errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<GroupDetailCubit>().state;
    final list = s.polls;
    if (list == null) {
      if (s.pollsError != null) {
        return OLErrorView(message: s.pollsError!, onRetry: context.read<GroupDetailCubit>().retryPolls);
      }
      return const OLLoadingList();
    }
    if (list.isEmpty) {
      return OLEmptyState(
        icon: OLIcons.poll,
        title: tr('No polls yet'),
        message: tr('Ask the group a question and see what everyone thinks.'),
        actionLabel: tr('New poll'),
        onAction: () => AppNav.toCreatePoll(context, groupId),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      itemCount: list.length,
      separatorBuilder: (_, _) => const SizedBox(height: 16),
      itemBuilder: (_, i) {
        final p = s.pollView(list[i]);
        return PollCard(
          key: ValueKey(p.id),
          poll: p,
          busy: s.busy.contains('vote:${p.id}'),
          onVote: (o) => _vote(context, p, o),
        );
      },
    );
  }
}

// ---------------------------------------------------------------- members

enum _MemberAction { makeAdmin, makeMember, makeOwner, remove }

class _MembersTab extends StatelessWidget {
  const _MembersTab();

  Future<void> _respond(BuildContext context, JoinRequest r, bool approve) async {
    try {
      await context.read<GroupDetailCubit>().respondJoin(r.uid, approve);
      if (!context.mounted) return;
      showOLSnack(context,
          approve ? tr('{name} is now a member', {'name': r.name}) : tr('Request from {name} declined', {'name': r.name}));
    } catch (e) {
      if (context.mounted) showOLSnack(context, errorText(e));
    }
  }

  Future<void> _memberAction(BuildContext context, GroupMember m, _MemberAction a) async {
    final cubit = context.read<GroupDetailCubit>();
    try {
      switch (a) {
        case _MemberAction.makeAdmin:
          await cubit.setRole(m.uid, GroupRole.admin);
          if (context.mounted) showOLSnack(context, tr('{name} is now an admin', {'name': m.name}));
        case _MemberAction.makeMember:
          await cubit.setRole(m.uid, GroupRole.member);
          if (context.mounted) showOLSnack(context, tr('{name} is now a member', {'name': m.name}));
        case _MemberAction.makeOwner:
          final ok = await confirmOL(context,
              title: tr('Transfer ownership?'),
              message: tr('{name} will become the owner. You will stay in the group as an admin.', {'name': m.name}),
              confirmLabel: tr('Transfer'));
          if (!ok || !context.mounted) return;
          await cubit.transferOwnership(m.uid);
          if (context.mounted) showOLSnack(context, tr('{name} is now the owner', {'name': m.name}));
        case _MemberAction.remove:
          final ok = await confirmOL(context,
              title: tr('Remove member?'),
              message: tr('{name} will be removed from the group.', {'name': m.name}),
              confirmLabel: tr('Remove'),
              destructive: true);
          if (!ok || !context.mounted) return;
          await cubit.removeMember(m.uid);
          if (context.mounted) showOLSnack(context, tr('{name} was removed', {'name': m.name}));
      }
    } catch (e) {
      if (context.mounted) showOLSnack(context, errorText(e));
    }
  }

  Future<void> _invite(BuildContext context, GroupDetailState s) {
    final repos = context.repos;
    final exclude = {context.uid, for (final m in s.members ?? const <GroupMember>[]) m.uid};
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => BlocProvider(
        create: (_) =>
            InviteCubit(profiles: repos.profiles, groups: repos.groups, groupId: s.group!.id, exclude: exclude),
        child: const _InviteSheet(),
      ),
    );
  }

  /// Owners manage everyone but themselves; admins manage plain members.
  List<PopupMenuEntry<_MemberAction>> _actionsFor(GroupDetailState s, GroupMember m, String me) {
    if (m.uid == me || m.role == GroupRole.owner || !s.isAdmin) return const [];
    if (!s.isOwner && m.role != GroupRole.member) return const [];
    return [
      if (m.role == GroupRole.member) PopupMenuItem(value: _MemberAction.makeAdmin, child: Text(tr('Make admin'))),
      if (m.role == GroupRole.admin) PopupMenuItem(value: _MemberAction.makeMember, child: Text(tr('Make member'))),
      if (s.isOwner) PopupMenuItem(value: _MemberAction.makeOwner, child: Text(tr('Make owner'))),
      PopupMenuItem(value: _MemberAction.remove, child: Text(tr('Remove'))),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<GroupDetailCubit>().state;
    final me = context.uid;
    final list = s.members;
    if (list == null) {
      if (s.membersError != null) {
        return OLErrorView(message: s.membersError!, onRetry: context.read<GroupDetailCubit>().retryMembers);
      }
      return const OLLoadingList(itemHeight: 64);
    }
    return ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        if (s.isAdmin && s.requests.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                OLSectionTitle(tr('Join requests')),
                const SizedBox(height: 12),
                for (final r in s.requests) ...[
                  _RequestCard(
                    request: r,
                    busy: s.busy.contains('request:${r.uid}'),
                    onRespond: (approve) => _respond(context, r, approve),
                  ),
                  const SizedBox(height: 12),
                ],
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: OLSectionTitle(tr('Members')),
        ),
        if (list.isEmpty)
          OLEmptyState(
            icon: OLIcons.groups,
            title: tr('No members yet'),
            message: tr('Invite people to join this group.'),
            actionLabel: s.isAdmin ? tr('Invite people') : null,
            onAction: s.isAdmin ? () => _invite(context, s) : null,
          )
        else
          for (final m in list)
            _MemberRow(
              key: ValueKey(m.uid),
              member: m,
              isMe: m.uid == me,
              busy: s.busy.contains('member:${m.uid}'),
              actions: _actionsFor(s, m, me),
              onAction: (a) => _memberAction(context, m, a),
            ),
        if (s.isAdmin)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                OLButton.outline(tr('Invite people'), icon: OLIcons.addPerson, onPressed: () => _invite(context, s)),
                const SizedBox(height: 8),
                Text(tr('Invited people join only after they accept.'),
                    textAlign: TextAlign.center, style: mutedStyle(context)),
              ],
            ),
          ),
      ],
    );
  }
}

class _RequestCard extends StatelessWidget {
  final JoinRequest request;
  final bool busy;
  final ValueChanged<bool> onRespond;
  const _RequestCard({required this.request, required this.busy, required this.onRespond});

  @override
  Widget build(BuildContext context) {
    return OLCard(
      tint: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              OLAvatar(name: request.name, url: request.avatar),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(request.name, style: strongStyle(context)),
                    Text(tr('Wants to join'), style: mutedStyle(context)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: OLButton.outline(tr('Decline'), onPressed: busy ? null : () => onRespond(false))),
              const SizedBox(width: 8),
              Expanded(child: OLButton(tr('Approve'), loading: busy, onPressed: busy ? null : () => onRespond(true))),
            ],
          ),
        ],
      ),
    );
  }
}

class _MemberRow extends StatelessWidget {
  final GroupMember member;
  final bool isMe;
  final bool busy;
  final List<PopupMenuEntry<_MemberAction>> actions;
  final ValueChanged<_MemberAction> onAction;
  const _MemberRow(
      {super.key,
      required this.member,
      required this.isMe,
      required this.busy,
      required this.actions,
      required this.onAction});

  @override
  Widget build(BuildContext context) {
    Widget? trailing;
    if (busy) {
      trailing = const SizedBox(
        width: OLGeometry.touch,
        height: OLGeometry.touch,
        child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
      );
    } else if (actions.isNotEmpty) {
      trailing = PopupMenuButton<_MemberAction>(
        icon: const Icon(OLIcons.more),
        tooltip: tr('Options for {name}', {'name': member.name}),
        onSelected: onAction,
        itemBuilder: (_) => actions,
      );
    }
    return OLListItem(
      leading: OLAvatar(name: member.name, url: member.avatar),
      title: isMe ? tr('{name} (you)', {'name': member.name}) : member.name,
      subtitle: roleWord(member.role),
      trailing: trailing,
      onTap: isMe ? null : () => AppNav.toUser(context, member.uid),
    );
  }
}

// ---------------------------------------------------------------- settings

class _SettingsSheet extends StatelessWidget {
  const _SettingsSheet();

  Future<void> _update(BuildContext context, {bool? isOpen, bool? membersCanPost}) async {
    try {
      await context.read<GroupDetailCubit>().updateSettings(isOpen: isOpen, membersCanPost: membersCanPost);
    } catch (e) {
      if (context.mounted) showOLSnack(context, errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<GroupDetailCubit>().state;
    final g = s.group;
    final busy = s.busy.contains('settings');
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: OLHeading(tr('Group settings'), size: OLType.title)),
              IconButton(icon: const Icon(OLIcons.close), tooltip: tr('Close'), onPressed: () => Navigator.pop(context)),
            ],
          ),
          if (busy) const LinearProgressIndicator(minHeight: 2),
          const SizedBox(height: 8),
          if (g == null)
            Text(tr('This group no longer exists.'), style: mutedStyle(context))
          else ...[
            OLSwitchRow(
              title: tr('Open group'),
              subtitle: tr('Anyone can join without approval.'),
              value: g.isOpen,
              onChanged: busy ? null : (v) => _update(context, isOpen: v),
            ),
            OLSwitchRow(
              title: tr('Members can post'),
              subtitle: tr('Members can publish announcements, not only the owner and admins.'),
              value: g.membersCanPost,
              onChanged: busy ? null : (v) => _update(context, membersCanPost: v),
            ),
          ],
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- invite

class _InviteSheet extends StatefulWidget {
  const _InviteSheet();
  @override
  State<_InviteSheet> createState() => _InviteSheetState();
}

class _InviteSheetState extends State<_InviteSheet> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _invite(PublicProfile p) async {
    try {
      await context.read<InviteCubit>().invite(p.uid);
      if (!mounted) return;
      showOLSnack(context, tr('Invitation sent to {name}. They will be added when they accept.', {'name': p.name}));
    } catch (e) {
      if (mounted) showOLSnack(context, errorText(e));
    }
  }

  void _clear() {
    _query.clear();
    context.read<InviteCubit>().setQuery('');
  }

  Widget _results(InviteState s) {
    if (s.query.trim().isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Text(tr('Search by name or username.'), style: mutedStyle(context)),
      );
    }
    if (s.error != null) return OLErrorView(message: s.error!, onRetry: context.read<InviteCubit>().search);
    final list = s.results;
    if (list == null || (s.loading && list.isEmpty)) return const OLLoadingList(count: 3, itemHeight: 64);
    if (list.isEmpty) {
      return OLEmptyState(
        icon: OLIcons.search,
        title: tr('No people found'),
        message: tr('Try another name or username.'),
        actionLabel: tr('Clear search'),
        onAction: _clear,
      );
    }
    return ListView.builder(
      itemCount: list.length,
      itemBuilder: (_, i) {
        final p = list[i];
        final invited = s.invited.contains(p.uid);
        final busy = s.busy.contains(p.uid);
        return OLListItem(
          key: ValueKey(p.uid),
          leading: OLAvatar(name: p.name, url: p.profilePicUrl),
          title: p.name,
          subtitle: p.username,
          trailing: invited
              ? OLTag(tr('Invited'))
              : OLButton(tr('Invite'), expand: false, loading: busy, onPressed: () => _invite(p)),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<InviteCubit>().state;
    final cubit = context.read<InviteCubit>();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.85,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 8, 0),
              child: Row(
                children: [
                  Expanded(child: OLHeading(tr('Invite people'), size: OLType.title)),
                  IconButton(icon: const Icon(OLIcons.close), tooltip: tr('Close'), onPressed: () => Navigator.pop(context)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: OLTextField(
                label: tr('Search people'),
                controller: _query,
                hint: tr('Name or username'),
                prefixIcon: OLIcons.search,
                onChanged: cubit.setQuery,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => cubit.search(),
                helper: tr('They will be added when they accept.'),
              ),
            ),
            if (s.loading && (s.results?.isNotEmpty ?? false)) const LinearProgressIndicator(minHeight: 2),
            Expanded(child: _results(s)),
          ],
        ),
      ),
    );
  }
}
