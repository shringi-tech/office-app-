import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/repos.dart';
import '../../../app/router.dart';
import '../../../app/session/badges_cubit.dart';
import '../../../app/session/session_cubit.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/ol_widgets.dart';
import '../../../data/models/models.dart';
import '../cubit/user_profile_cubit.dart';
import '../widgets/profile_post_widgets.dart';

/// Another person's profile (PF-05, PF-07, PR-01, MS-10).
class UserProfilePage extends StatelessWidget {
  final String uid;
  const UserProfilePage({super.key, required this.uid});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => UserProfileCubit(context.repos, context.uid, uid),
      child: _UserProfileView(uid: uid),
    );
  }
}

class _UserProfileView extends StatelessWidget {
  final String uid;
  const _UserProfileView({required this.uid});

  Future<void> _block(BuildContext context, PublicProfile p) async {
    final ok = await confirmOL(
      context,
      title: tr('Block {name}?', {'name': p.name}),
      message: tr('They will no longer be able to message you, call you or send you requests, and you will no longer be friends. They are not told that you blocked them.'),
      confirmLabel: tr('Block'),
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    final err = await context.read<UserProfileCubit>().block();
    if (!context.mounted) return;
    if (err != null) {
      showOLSnack(context, err);
    } else {
      showOLSnack(context, tr('{name} is blocked', {'name': p.name}));
      Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<UserProfileCubit>().state;
    final p = s.profile;
    final showMenu = p != null && !s.isSelf && s.relation != null && s.relation != Relation.blocked;
    return Scaffold(
      appBar: OLTopBar(
        title: p?.username ?? '',
        onBack: () => Navigator.pop(context),
        actions: [
          if (showMenu)
            PopupMenuButton<String>(
              tooltip: tr('More'),
              icon: const Icon(OLIcons.more),
              enabled: !s.busy,
              onSelected: (v) {
                if (v == 'block') _block(context, p);
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'block',
                  child: Row(
                    children: [
                      const Icon(OLIcons.block),
                      const SizedBox(width: 12),
                      Text(tr('Block')),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
      body: switch (s.status) {
        ProfileLoad.loading => const OLLoadingList(count: 3, itemHeight: 120),
        ProfileLoad.error => OLErrorView(message: s.error ?? tr('Something went wrong. Please try again.'), onRetry: context.read<UserProfileCubit>().retry),
        ProfileLoad.missing => OLEmptyState(
            icon: OLIcons.info,
            title: tr('Profile not available'),
            message: tr('This account may have been deleted.'),
            actionLabel: tr('Go back'),
            onAction: () => Navigator.pop(context),
          ),
        ProfileLoad.ready => _Body(state: s),
      },
    );
  }
}

class _Body extends StatelessWidget {
  final UserProfileState state;
  const _Body({required this.state});

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    final p = state.profile!;
    final cubit = context.read<UserProfileCubit>();
    final online = isOnline(p.lastSeen);
    final roleLine = [tr(p.roleLabel), if (p.organization.isNotEmpty) p.organization].join(' · ');
    final blocked = state.relation == Relation.blocked;

    return RefreshIndicator(
      onRefresh: cubit.refresh,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverToBoxAdapter(
              child: Column(
                children: [
                  OLAvatar.large(name: p.name, url: p.profilePicUrl, online: online),
                  const SizedBox(height: 12),
                  Semantics(
                    header: true,
                    child: Text(p.name, textAlign: TextAlign.center, style: profileText(context, strong: true, size: OLType.h3)),
                  ),
                  if (!state.isSelf)
                    Text(
                      presenceText(p.lastSeen),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: OLType.sans,
                        fontSize: 16,
                        fontWeight: online ? FontWeight.w600 : FontWeight.w400,
                        color: online ? c.head : c.muted,
                      ),
                    ),
                  Text(roleLine, textAlign: TextAlign.center, style: profileText(context, muted: true)),
                  if (state.canSeeDetails && !blocked && p.bio.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(p.bio, textAlign: TextAlign.center, style: profileText(context)),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _Count(value: p.postCount, label: tr('Posts')),
                      const SizedBox(width: 32),
                      _Count(value: p.friendCount, label: tr('Friends')),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _Actions(state: state),
                ],
              ),
            ),
          ),
          ..._posts(context, state),
        ],
      ),
    );
  }

  List<Widget> _posts(BuildContext context, UserProfileState s) {
    final c = context.ol;
    if (s.relation == null) {
      return const [SliverToBoxAdapter(child: SizedBox.shrink())];
    }
    if (s.relation == Relation.blocked) {
      return [
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverToBoxAdapter(
            child: OLNote(title: tr('Blocked'), text: tr('You cannot see posts from or interact with this account.')),
          ),
        ),
      ];
    }
    if (!s.canSeeDetails) {
      return [
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverToBoxAdapter(
            child: OLNote(
              title: tr('This profile is private'),
              text: tr('Become friends to see their bio and posts.'),
            ),
          ),
        ),
      ];
    }
    if (s.postsLoading) {
      return const [SliverFillRemaining(child: OLLoadingList(count: 2, itemHeight: 120))];
    }
    if (s.postsError != null) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: OLErrorView(message: s.postsError!, onRetry: context.read<UserProfileCubit>().loadPosts),
        ),
      ];
    }
    if (s.posts.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: s.isSelf
              ? OLEmptyState(
                  icon: OLIcons.home,
                  title: tr('No posts yet'),
                  message: tr('Share something with your friends and it will appear here.'),
                  actionLabel: tr('Create a post'),
                  onAction: () => AppNav.toCreatePost(context),
                )
              : OLEmptyState(
                  icon: OLIcons.home,
                  title: tr('No posts yet'),
                  message: tr('Posts they share will appear here.'),
                  actionLabel: tr('Refresh'),
                  onAction: context.read<UserProfileCubit>().loadPosts,
                ),
        ),
      ];
    }
    return [
      SliverToBoxAdapter(child: Container(height: 1, color: c.line)),
      SliverPadding(
        padding: const EdgeInsets.only(top: 2, bottom: 16),
        sliver: SliverGrid.builder(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 2, crossAxisSpacing: 2),
          itemCount: s.posts.length,
          itemBuilder: (_, i) => PostGridTile(post: s.posts[i]),
        ),
      ),
    ];
  }
}

class _Count extends StatelessWidget {
  final int value;
  final String label;
  const _Count({required this.value, required this.label});
  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    return MergeSemantics(
      child: Column(
        children: [
          Text(countFormat(value), style: TextStyle(fontFamily: OLType.mono, fontWeight: FontWeight.w600, fontSize: 16, color: c.text)),
          Text(label, style: profileText(context, muted: true)),
        ],
      ),
    );
  }
}

/// Relationship actions for the viewed profile.
class _Actions extends StatelessWidget {
  final UserProfileState state;
  const _Actions({required this.state});

  Future<void> _run(BuildContext context, Future<String?> Function() action, String success) async {
    final err = await action();
    if (!context.mounted) return;
    showOLSnack(context, err ?? success);
  }

  Future<void> _unfriend(BuildContext context, PublicProfile p) async {
    final ok = await confirmOL(
      context,
      title: tr('Unfriend {name}?', {'name': p.name}),
      message: tr('You will no longer be friends. You can send a new request later.'),
      confirmLabel: tr('Unfriend'),
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    final cubit = context.read<UserProfileCubit>();
    await _run(context, cubit.unfriend, tr('You are no longer friends with {name}', {'name': p.name}));
  }

  @override
  Widget build(BuildContext context) {
    final p = state.profile!;
    final cubit = context.read<UserProfileCubit>();
    final busy = state.busy;
    final me = context.uid;

    Widget row(List<Widget> children) => Row(
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(child: children[i]),
            ],
          ],
        );

    switch (state.relation) {
      case null:
        return const SizedBox(height: OLGeometry.buttonHeight);
      case Relation.self:
        return OLButton.outline(tr('Edit profile'), icon: OLIcons.edit, onPressed: () => AppNav.toMyProfile(context));
      case Relation.blocked:
        return const SizedBox.shrink();
      case Relation.none:
        return OLButton(
          tr('Add friend'),
          icon: OLIcons.addPerson,
          loading: busy,
          onPressed: () => _run(context, cubit.sendRequest, tr('Friend request sent')),
        );
      case Relation.requestSent:
        return OLButton.outline(tr('Requested'), icon: OLIcons.check, onPressed: null);
      case Relation.requestReceived:
        final requests = context.watch<BadgesCubit>().state.requestList;
        final match = requests.where((r) => r.from == p.uid);
        final requestId = match.isNotEmpty ? match.first.id : '${p.uid}_$me';
        return Column(
          children: [
            Text(tr('{name} sent you a friend request', {'name': p.name}),
                textAlign: TextAlign.center, style: profileText(context, muted: true)),
            const SizedBox(height: 8),
            row([
              OLButton(
                tr('Accept'),
                loading: busy,
                onPressed: () => _run(context, () => cubit.respond(requestId, true), tr('You are now friends')),
              ),
              OLButton.outline(
                tr('Decline'),
                onPressed: busy ? null : () => _run(context, () => cubit.respond(requestId, false), tr('Request declined')),
              ),
            ]),
          ],
        );
      case Relation.friends:
        return row([
          OLButton(
            tr('Message'),
            icon: OLIcons.chats,
            onPressed: busy ? null : () => AppNav.toChat(context, chatIdFor(me, p.uid), p.uid),
          ),
          OLButton.outline(tr('Unfriend'), loading: busy, onPressed: () => _unfriend(context, p)),
        ]);
    }
  }
}
