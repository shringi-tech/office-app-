import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/router.dart';
import '../../../app/session/session_cubit.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/ol_widgets.dart';
import '../../../data/models/models.dart';
import '../cubit/activity_cubit.dart';
import 'profile_post_widgets.dart';

/// My activity: Posts, Confessions, Liked and Comments (PF-04).
class ActivityTab extends StatelessWidget {
  const ActivityTab({super.key});

  static String _label(ActivityFilter f) => switch (f) {
        ActivityFilter.posts => tr('Posts'),
        ActivityFilter.confessions => tr('Confessions'),
        ActivityFilter.liked => tr('Liked'),
        ActivityFilter.comments => tr('Comments'),
      };

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ActivityCubit, ActivityState>(
      builder: (context, s) {
        final cubit = context.read<ActivityCubit>();
        final chips = Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final f in ActivityFilter.values)
                OLChip(label: _label(f), selected: s.filter == f, onTap: () => cubit.select(f)),
            ],
          ),
        );
        return CustomScrollView(
          key: const PageStorageKey('activity'),
          slivers: [
            SliverToBoxAdapter(child: chips),
            ..._body(context, s, cubit),
          ],
        );
      },
    );
  }

  List<Widget> _body(BuildContext context, ActivityState s, ActivityCubit cubit) {
    if (s.loading) {
      return const [SliverFillRemaining(child: OLLoadingList(count: 3, itemHeight: 112))];
    }
    if (s.error != null) {
      return [SliverFillRemaining(hasScrollBody: false, child: OLErrorView(message: s.error!, onRetry: cubit.load))];
    }
    if (s.filter == ActivityFilter.confessions) return _confessions(context, s, cubit);

    if (s.posts.isEmpty) {
      final (title, message, action, onAction) = switch (s.filter) {
        ActivityFilter.liked => (
            tr('No liked posts'),
            tr('Posts you like appear here.'),
            tr('Go to the feed'),
            () => AppNav.toHomeReplace(context),
          ),
        ActivityFilter.comments => (
            tr('No comments yet'),
            tr('Posts you comment on appear here.'),
            tr('Go to the feed'),
            () => AppNav.toHomeReplace(context),
          ),
        _ => (
            tr('No posts yet'),
            tr('Share something with your friends and it will appear here.'),
            tr('Create a post'),
            () => AppNav.toCreatePost(context),
          ),
      };
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: OLEmptyState(icon: OLIcons.home, title: title, message: message, actionLabel: action, onAction: onAction),
        ),
      ];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.all(16),
        sliver: SliverList.separated(
          itemCount: s.posts.length,
          separatorBuilder: (_, _) => const SizedBox(height: 16),
          itemBuilder: (_, i) => CompactPostCard(post: s.posts[i], showAuthor: s.filter != ActivityFilter.posts),
        ),
      ),
      if (s.hasMore)
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          sliver: SliverToBoxAdapter(
            child: OLButton.outline(
              tr('Load more'),
              loading: s.loadingMore,
              onPressed: () async {
                try {
                  await cubit.loadMore();
                } catch (e) {
                  if (context.mounted) showOLSnack(context, errorText(e));
                }
              },
            ),
          ),
        ),
    ];
  }

  List<Widget> _confessions(BuildContext context, ActivityState s, ActivityCubit cubit) {
    final note = OLNote(
      title: tr('Private'),
      text: tr('Only you can see this list. Anonymous confessions appear here only if you chose to save them.'),
    );
    if (s.saved.isEmpty) {
      return [
        SliverPadding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 0), sliver: SliverToBoxAdapter(child: note)),
        SliverFillRemaining(
          hasScrollBody: false,
          child: OLEmptyState(
            icon: OLIcons.confess,
            title: tr('No saved confessions'),
            message: tr('When you post a confession, choose to save it to your activity to keep a private copy here.'),
            actionLabel: tr('Write a confession'),
            onAction: () => AppNav.toCreateConfession(context),
          ),
        ),
      ];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.all(16),
        sliver: SliverList.separated(
          itemCount: s.saved.length + 1,
          separatorBuilder: (_, _) => const SizedBox(height: 16),
          itemBuilder: (context, i) {
            if (i == s.saved.length) return note;
            final item = s.saved[i];
            return _SavedConfessionCard(item: item, deleting: s.deleting.contains(item.id));
          },
        ),
      ),
    ];
  }
}

class _SavedConfessionCard extends StatelessWidget {
  final SavedConfession item;
  final bool deleting;
  const _SavedConfessionCard({required this.item, required this.deleting});

  Future<void> _delete(BuildContext context) async {
    final ok = await confirmOL(
      context,
      title: tr('Delete saved confession?'),
      message: tr('This removes your private copy. It cannot be undone.'),
      confirmLabel: tr('Delete'),
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    final err = await context.read<ActivityCubit>().deleteSaved(item.id);
    if (!context.mounted) return;
    showOLSnack(context, err ?? tr('Saved confession deleted'));
  }

  @override
  Widget build(BuildContext context) {
    return OLCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(timeAgo(item.createdAt), style: profileText(context, muted: true)),
          const SizedBox(height: 4),
          Text(item.text, style: profileText(context)),
          const SizedBox(height: 4),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: OLButton.quiet(
              tr('Delete'),
              icon: OLIcons.delete,
              loading: deleting,
              onPressed: deleting ? null : () => _delete(context),
            ),
          ),
        ],
      ),
    );
  }
}
