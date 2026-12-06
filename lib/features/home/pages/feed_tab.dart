import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/repos.dart';
import '../../../app/router.dart';
import '../../../app/session/session_cubit.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/ol_widgets.dart';
import '../cubit/feed_cubit.dart';
import '../widgets/post_card.dart';

/// Home tab body: composer card, paginated feed and the New post action
/// (FD-01, FD-02). Shown under the shell's top bar, so it has no AppBar.
class FeedTab extends StatelessWidget {
  const FeedTab({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(create: (ctx) => FeedCubit(ctx.repos.feed), child: const _FeedView());
  }
}

class _FeedView extends StatefulWidget {
  const _FeedView();

  @override
  State<_FeedView> createState() => _FeedViewState();
}

class _FeedViewState extends State<_FeedView> {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.extentAfter < 600) _loadMore();
  }

  Future<void> _loadMore() async {
    try {
      await context.read<FeedCubit>().loadMore();
    } catch (e) {
      if (mounted) showOLSnack(context, errorText(e));
    }
  }

  Future<void> _refresh() async {
    try {
      await context.read<FeedCubit>().refresh();
    } catch (e) {
      if (mounted) showOLSnack(context, errorText(e));
    }
  }

  /// AppNav returns no value, so the feed reloads on return to show the new post.
  Future<void> _create({String? media}) async {
    await AppNav.toCreatePost(context, media: media);
    if (!mounted) return;
    await _refresh();
    if (mounted && _scroll.hasClients) {
      _scroll.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<FeedCubit>().state;
    final cubit = context.read<FeedCubit>();

    Widget body;
    if (s.status == FeedStatus.loading && s.posts.isEmpty) {
      body = ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        children: [
          _ComposerCard(
            onOpen: () => _create(),
            onPhoto: () => _create(media: 'image'),
          ),
          const SizedBox(height: 300, child: OLLoadingList(count: 2, itemHeight: 120)),
        ],
      );
    } else if (s.status == FeedStatus.error && s.posts.isEmpty) {
      body = RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [OLErrorView(message: errorText(s.error ?? ''), onRetry: cubit.load)],
        ),
      );
    } else {
      final count = s.posts.length;
      body = RefreshIndicator(
        onRefresh: _refresh,
        child: ListView.separated(
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          itemCount: count + 2,
          separatorBuilder: (_, _) => const SizedBox(height: 16),
          itemBuilder: (ctx, i) {
            if (i == 0) {
              return _ComposerCard(
                onOpen: () => _create(),
                onPhoto: () => _create(media: 'image'),
              );
            }
            if (i == count + 1) {
              if (count == 0) {
                return OLEmptyState(
                  icon: OLIcons.home,
                  title: tr('No posts yet'),
                  message: tr('Posts from people on Office Lafada appear here. Share the first one.'),
                  actionLabel: tr('Create a post'),
                  onAction: () => _create(),
                );
              }
              if (s.loadingMore) {
                return const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (s.hasMore) {
                return Center(child: OLButton.quiet(tr('Load more posts'), onPressed: _loadMore));
              }
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  tr('You are all caught up.'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: OLType.sans, fontSize: 16, color: context.ol.muted),
                ),
              );
            }
            final p = s.posts[i - 1];
            return PostCard(key: ValueKey(p.id), post: p, onChanged: cubit.replace, onDeleted: () => cubit.remove(p.id));
          },
        ),
      );
    }

    return Scaffold(
      body: body,
      floatingActionButton: OLFab(label: tr('New post'), icon: OLIcons.add, heroTag: 'feed-new-post', onPressed: () => _create()),
    );
  }
}

/// "What is on your mind?" card that opens the composer.
class _ComposerCard extends StatelessWidget {
  final VoidCallback onOpen;
  final VoidCallback onPhoto;
  const _ComposerCard({required this.onOpen, required this.onPhoto});

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    final me = context.watch<SessionCubit>().state.profile;
    return OLCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      child: Row(
        children: [
          OLAvatar(name: me?.name ?? '', url: me?.profilePicUrl),
          const SizedBox(width: 12),
          Expanded(
            child: Semantics(
              button: true,
              label: tr('Create a post'),
              excludeSemantics: true,
              child: InkWell(
                onTap: onOpen,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: OLGeometry.touch),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      tr('What is on your mind?'),
                      style: TextStyle(fontFamily: OLType.sans, fontSize: 16, color: c.muted),
                    ),
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            icon: Icon(OLIcons.photo, color: c.head),
            tooltip: tr('Add photo'),
            onPressed: onPhoto,
          ),
        ],
      ),
    );
  }
}
