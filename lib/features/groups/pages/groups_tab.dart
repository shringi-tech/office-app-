import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/repos.dart';
import '../../../app/router.dart';
import '../../../app/session/session_cubit.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/ol_widgets.dart';
import '../../../data/models/models.dart';
import '../cubit/groups_cubit.dart';
import '../widgets/group_widgets.dart';

/// Groups tab body (PRD 6.4). Shown under the shell's top bar, so no AppBar.
class GroupsTab extends StatelessWidget {
  const GroupsTab({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (ctx) => GroupsCubit(ctx.repos.groups, ctx.uid),
      child: const _GroupsView(),
    );
  }
}

class _GroupsView extends StatefulWidget {
  const _GroupsView();
  @override
  State<_GroupsView> createState() => _GroupsViewState();
}

class _GroupsViewState extends State<_GroupsView> {
  int _segment = 0;
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final cubit = context.read<GroupsCubit>();
    final id = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _CreateGroupSheet(onCreate: cubit.createGroup),
    );
    if (id == null || !mounted) return;
    showOLSnack(context, tr('Group created'));
    AppNav.toGroup(context, id);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: OLSegmented<int>(
              options: [(0, tr('My groups')), (1, tr('Explore'))],
              value: _segment,
              onChanged: (v) => setState(() => _segment = v),
            ),
          ),
          Expanded(
            child: IndexedStack(
              index: _segment,
              children: [
                _MyGroups(onExplore: () => setState(() => _segment = 1)),
                _Explore(search: _search),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: OLFab(label: tr('New group'), icon: OLIcons.add, onPressed: _create, heroTag: 'groups-new'),
    );
  }
}

// ---------------------------------------------------------------- My groups

class _MyGroups extends StatelessWidget {
  final VoidCallback onExplore;
  const _MyGroups({required this.onExplore});

  Future<void> _respond(BuildContext context, GroupInvite inv, bool accept) async {
    try {
      await context.read<GroupsCubit>().respondInvite(inv.groupId, accept);
      if (!context.mounted) return;
      showOLSnack(
          context, accept ? tr('You joined {group}', {'group': inv.groupName}) : tr('Invitation declined'));
    } catch (e) {
      if (context.mounted) showOLSnack(context, errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<GroupsCubit>().state;
    if (s.membershipsError != null && s.memberships == null) {
      return OLErrorView(message: s.membershipsError!, onRetry: context.read<GroupsCubit>().retryMemberships);
    }
    if (s.memberships == null) return const OLLoadingList();
    final groups = s.memberships!;
    if (groups.isEmpty && s.invites.isEmpty) {
      return OLEmptyState(
        icon: OLIcons.groups,
        title: tr('No groups yet'),
        message: tr('Create a group for your class or team, or explore groups to join.'),
        actionLabel: tr('Explore groups'),
        onAction: onExplore,
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        for (final inv in s.invites) ...[
          _InviteCard(
            invite: inv,
            busy: s.busy.contains('invite:${inv.groupId}'),
            onRespond: (accept) => _respond(context, inv, accept),
          ),
          const SizedBox(height: 16),
        ],
        if (groups.isEmpty)
          Text(tr('You are not in any group yet.'), style: mutedStyle(context))
        else
          for (final m in groups) ...[
            _MembershipCard(m: m),
            const SizedBox(height: 16),
          ],
      ],
    );
  }
}

class _InviteCard extends StatelessWidget {
  final GroupInvite invite;
  final bool busy;
  final ValueChanged<bool> onRespond;
  const _InviteCard({required this.invite, required this.busy, required this.onRespond});

  @override
  Widget build(BuildContext context) {
    return OLCard(
      tint: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OLSectionTitle(tr('Invitation')),
          const SizedBox(height: 8),
          Text(invite.groupName, style: strongStyle(context)),
          Text(
            invite.invitedByName.isEmpty
                ? tr('You have been invited to join.')
                : tr('{name} invited you to join.', {'name': invite.invitedByName}),
            style: mutedStyle(context),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: OLButton.outline(tr('Decline'), onPressed: busy ? null : () => onRespond(false))),
              const SizedBox(width: 8),
              Expanded(child: OLButton(tr('Accept'), loading: busy, onPressed: busy ? null : () => onRespond(true))),
            ],
          ),
        ],
      ),
    );
  }
}

class _MembershipCard extends StatelessWidget {
  final Membership m;
  const _MembershipCard({required this.m});

  @override
  Widget build(BuildContext context) {
    return OLCard(
      onTap: () => AppNav.toGroup(context, m.groupId),
      child: Row(
        children: [
          GroupIconBox(type: m.type),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(m.name, style: strongStyle(context)),
                Text(tr('You are {role}', {'role': roleWord(m.role)}), style: mutedStyle(context)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          OLTag(tr(m.type)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- Explore

class _Explore extends StatelessWidget {
  final TextEditingController search;
  const _Explore({required this.search});

  static const _filters = <String?>[null, ...groupTypes];

  Future<void> _join(BuildContext context, Group g) async {
    try {
      final status = await context.read<GroupsCubit>().requestJoin(g.id);
      if (!context.mounted || status.isEmpty) return;
      if (status == 'joined') {
        showOLSnack(context, tr('You joined {group}', {'group': g.name}));
        AppNav.toGroup(context, g.id);
      } else {
        showOLSnack(context, tr('Request sent. An admin will review it.'));
      }
    } catch (e) {
      if (context.mounted) showOLSnack(context, errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<GroupsCubit>();
    final s = context.watch<GroupsCubit>().state;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: TextField(
            controller: search,
            onChanged: cubit.setQuery,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => cubit.loadExplore(),
            decoration: InputDecoration(
              hintText: tr('Search groups'),
              prefixIcon: const Icon(OLIcons.search),
              suffixIcon: s.query.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(OLIcons.close),
                      tooltip: tr('Clear search'),
                      onPressed: () {
                        search.clear();
                        cubit.setQuery('');
                      },
                    ),
            ),
          ),
        ),
        SizedBox(
          height: 44 + 24,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            itemCount: _filters.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              final t = _filters[i];
              return OLChip(
                label: t == null ? tr('All') : tr(t),
                selected: s.type == t,
                onTap: () => cubit.setType(t),
              );
            },
          ),
        ),
        Expanded(child: _results(context, s)),
      ],
    );
  }

  Widget _results(BuildContext context, GroupsState s) {
    final cubit = context.read<GroupsCubit>();
    if (s.results == null) {
      if (s.exploreError != null) return OLErrorView(message: s.exploreError!, onRetry: cubit.loadExplore);
      return const OLLoadingList();
    }
    if (s.exploreError != null) return OLErrorView(message: s.exploreError!, onRetry: cubit.loadExplore);
    final list = s.results!;
    if (list.isEmpty) {
      return OLEmptyState(
        icon: OLIcons.search,
        title: tr('No groups found'),
        message: tr('Try another name or type, or create a new group.'),
        actionLabel: tr('Show all groups'),
        onAction: () {
          search.clear();
          cubit.setQuery('');
          cubit.setType(null);
          cubit.loadExplore();
        },
      );
    }
    final members = s.memberIds;
    return Column(
      children: [
        if (s.exploreLoading) const LinearProgressIndicator(minHeight: 2),
        Expanded(
          child: RefreshIndicator(
            onRefresh: cubit.loadExplore,
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: 16),
              itemBuilder: (_, i) {
                final g = list[i];
                return _ExploreCard(
                  group: g,
                  member: members.contains(g.id),
                  requested: s.pending.contains(g.id),
                  busy: s.busy.contains('join:${g.id}'),
                  onJoin: () => _join(context, g),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _ExploreCard extends StatelessWidget {
  final Group group;
  final bool member;
  final bool requested;
  final bool busy;
  final VoidCallback onJoin;
  const _ExploreCard(
      {required this.group, required this.member, required this.requested, required this.busy, required this.onJoin});

  @override
  Widget build(BuildContext context) {
    final Widget action;
    if (member) {
      action = OLTag(tr('Joined'));
    } else if (requested) {
      action = OLTag(tr('Requested'));
    } else {
      action = OLButton(
        group.isOpen ? tr('Join') : tr('Request to join'),
        expand: false,
        loading: busy,
        onPressed: onJoin,
      );
    }
    final note = member
        ? tr('You are a member')
        : group.isOpen
            ? tr('Anyone can join')
            : tr('Admins approve requests');
    return OLCard(
      onTap: () => AppNav.toGroup(context, group.id),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GroupIconBox(type: group.type),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(group.name, style: strongStyle(context)),
                    Text('${memberCountText(group.memberCount)} · ${openWord(group.isOpen)}', style: mutedStyle(context)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OLTag(tr(group.type)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: Text(note, style: mutedStyle(context))),
              const SizedBox(width: 8),
              action,
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- Create

class _CreateGroupSheet extends StatefulWidget {
  final Future<String> Function({required String name, required String type, required bool isOpen}) onCreate;
  const _CreateGroupSheet({required this.onCreate});

  @override
  State<_CreateGroupSheet> createState() => _CreateGroupSheetState();
}

class _CreateGroupSheetState extends State<_CreateGroupSheet> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  String _type = groupTypes.first;
  bool _isOpen = false;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving || !(_form.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    try {
      final id = await widget.onCreate(name: _name.text, type: _type, isOpen: _isOpen);
      if (!mounted) return;
      Navigator.pop(context, id);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showOLSnack(context, errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: OLHeading(tr('New group'), size: OLType.title)),
                  IconButton(
                    icon: const Icon(OLIcons.close),
                    tooltip: tr('Close'),
                    onPressed: _saving ? null : () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              OLTextField(
                label: tr('Group name'),
                controller: _name,
                hint: tr('For example, Class of 2027'),
                maxLength: 60,
                enabled: !_saving,
                textInputAction: TextInputAction.done,
                validator: (v) {
                  final n = (v ?? '').trim().length;
                  if (n < 3 || n > 60) return tr('Group names use 3 to 60 characters.');
                  return null;
                },
              ),
              const SizedBox(height: 16),
              Text(tr('Type'), style: strongStyle(context)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final t in groupTypes)
                    OLChip(
                      label: tr(t),
                      icon: groupTypeIcon(t),
                      selected: _type == t,
                      onTap: _saving ? null : () => setState(() => _type = t),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Text(tr('Who can join'), style: strongStyle(context)),
              const SizedBox(height: 6),
              OLSegmented<bool>(
                options: [(false, tr('Closed')), (true, tr('Open'))],
                value: _isOpen,
                onChanged: (v) {
                  if (!_saving) setState(() => _isOpen = v);
                },
              ),
              const SizedBox(height: 8),
              Text(
                _isOpen
                    ? tr('Open: anyone can join straight away.')
                    : tr('Closed: people ask to join and an owner or admin approves.'),
                style: mutedStyle(context),
              ),
              const SizedBox(height: 24),
              OLButton(tr('Create group'), loading: _saving, onPressed: _submit),
            ],
          ),
        ),
      ),
    );
  }
}
