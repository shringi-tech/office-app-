import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/repos.dart';
import '../../../app/router.dart';
import '../../../app/session/session_cubit.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/ol_widgets.dart';
import '../../../data/models/models.dart';
import '../cubit/confessions_cubit.dart';
import '../widgets/comments_sheet.dart';
import '../widgets/confession_card.dart';

/// Confession Zone tab body (PRD 6.6). No AppBar: the shell provides it.
class ConfessionsTab extends StatelessWidget {
  const ConfessionsTab({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ConfessionsCubit(context.repos.confessions),
      child: const _ConfessionsView(),
    );
  }
}

const _reportReasons = [
  'Names a real person or company',
  'Harassment or bullying',
  'Hate or abusive language',
  'Spam or misleading',
  'Something else',
];

class _ConfessionsView extends StatelessWidget {
  const _ConfessionsView();

  Future<void> _create(BuildContext context) async {
    final cubit = context.read<ConfessionsCubit>();
    await AppNav.toCreateConfession(context);
    try {
      await cubit.refresh();
    } catch (_) {
      // The list keeps its current items; pull to refresh retries.
    }
  }

  Future<void> _refresh(BuildContext context) async {
    try {
      await context.read<ConfessionsCubit>().refresh();
    } catch (e) {
      if (!context.mounted) return;
      showOLSnack(context, errorText(e));
    }
  }

  Future<void> _loadMore(BuildContext context) async {
    try {
      await context.read<ConfessionsCubit>().loadMore();
    } catch (e) {
      if (!context.mounted) return;
      showOLSnack(context, errorText(e));
    }
  }

  Future<void> _react(BuildContext context, String id, String type) async {
    try {
      await context.read<ConfessionsCubit>().react(id, type);
    } catch (e) {
      if (!context.mounted) return;
      showOLSnack(context, errorText(e));
    }
  }

  void _reply(BuildContext context, Confession c) {
    final cubit = context.read<ConfessionsCubit>();
    showConfessionComments(context, repo: context.repos.confessions, confessionId: c.id, onAdded: () => cubit.commentAdded(c.id));
  }

  Future<void> _action(BuildContext context, Confession c, ConfessionAction a) async {
    final cubit = context.read<ConfessionsCubit>();
    switch (a) {
      case ConfessionAction.delete:
        final ok = await confirmOL(
          context,
          title: tr('Delete your post?'),
          message: tr('Your confession and its replies will be removed for everyone. This cannot be undone.'),
          confirmLabel: tr('Delete'),
          destructive: true,
        );
        if (!ok || !context.mounted) return;
        try {
          await cubit.delete(c.id);
          if (!context.mounted) return;
          showOLSnack(context, tr('Your post was deleted'));
        } catch (e) {
          if (!context.mounted) return;
          showOLSnack(context, errorText(e));
        }
      case ConfessionAction.report:
        final reason = await _pickReason(context);
        if (reason == null || !context.mounted) return;
        try {
          await cubit.report(c.id, reason);
          if (!context.mounted) return;
          showOLSnack(context, tr('Thank you. This confession has been reported for review.'));
        } catch (e) {
          if (!context.mounted) return;
          showOLSnack(context, errorText(e));
        }
      case ConfessionAction.block:
        final ok = await confirmOL(
          context,
          title: tr('Block this poster?'),
          message: tr('You will no longer see confessions from this poster. '
              'Their identity is never revealed, to you or to anyone else, and they are not told that you blocked them.'),
          confirmLabel: tr('Block'),
          destructive: true,
        );
        if (!ok || !context.mounted) return;
        try {
          await cubit.blockPoster(c.id);
          if (!context.mounted) return;
          showOLSnack(context, tr('Poster blocked. Their confessions are hidden.'));
        } catch (e) {
          if (!context.mounted) return;
          showOLSnack(context, errorText(e));
        }
    }
  }

  Future<String?> _pickReason(BuildContext context) {
    return showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(tr('Report this confession')),
        children: [
          for (final r in _reportReasons)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, r),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: OLGeometry.touch),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(tr(r), style: TextStyle(fontFamily: OLType.sans, fontSize: 16, color: ctx.ol.text)),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: OLButton.quiet(tr('Cancel'), onPressed: () => Navigator.pop(ctx)),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: OLFab(
        label: tr('New confession'),
        icon: OLIcons.add,
        heroTag: 'new-confession',
        onPressed: () => _create(context),
      ),
      body: BlocBuilder<ConfessionsCubit, ConfessionsState>(
        builder: (context, s) {
          if (s.status == ConfessionsStatus.loading && s.items.isEmpty) return const OLLoadingList(itemHeight: 200);
          if (s.status == ConfessionsStatus.error && s.items.isEmpty) {
            return OLErrorView(message: s.error ?? tr('Something went wrong. Please try again.'), onRetry: () => _refresh(context));
          }
          final note = OLNote(title: tr('Anonymous'), text: tr('Your name is never shown to other users.'));
          if (s.items.isEmpty) {
            return RefreshIndicator(
              onRefresh: () => _refresh(context),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                children: [
                  note,
                  OLEmptyState(
                    icon: OLIcons.confess,
                    title: tr('No confessions yet'),
                    message: tr('Say what you cannot say at work. Your name is never shown.'),
                    actionLabel: tr('New confession'),
                    onAction: () => _create(context),
                  ),
                ],
              ),
            );
          }
          return NotificationListener<ScrollNotification>(
            onNotification: (n) {
              if (n.metrics.pixels >= n.metrics.maxScrollExtent - 400 && s.hasMore && !s.loadingMore) {
                _loadMore(context);
              }
              return false;
            },
            child: RefreshIndicator(
              onRefresh: () => _refresh(context),
              child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                itemCount: s.items.length + 2,
                separatorBuilder: (_, _) => const SizedBox(height: 16),
                itemBuilder: (context, i) {
                  if (i == 0) return note;
                  if (i == s.items.length + 1) {
                    if (s.loadingMore) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: SizedBox(
                              width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2, color: context.ol.head)),
                        ),
                      );
                    }
                    if (s.hasMore) {
                      return OLButton.outline(tr('Load more'), onPressed: () => _loadMore(context));
                    }
                    return const SizedBox.shrink();
                  }
                  final c = s.items[i - 1];
                  return ConfessionCard(
                    key: ValueKey(c.id),
                    confession: c,
                    mine: s.isMine(c),
                    reported: s.reported.contains(c.id),
                    onReact: (type) => _react(context, c.id, type),
                    onReply: () => _reply(context, c),
                    onAction: (a) => _action(context, c, a),
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }
}
