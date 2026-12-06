import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/repos.dart';
import '../../../app/router.dart';
import '../../../app/session/session_cubit.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/ol_widgets.dart';
import '../../../data/models/models.dart';
import '../cubit/comments_cubit.dart';

/// Opens the comments sheet for [post] (FD-05). Completes with the number of
/// comments seen when the sheet closes, so the caller can update its count.
Future<int?> showCommentsSheet(BuildContext context, Post post) async {
  final cubit = CommentsCubit(context.repos.feed, post.id);
  try {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      builder: (_) => BlocProvider.value(value: cubit, child: const _CommentsSheet()),
    );
    final s = cubit.state;
    return s.loading || s.error != null ? null : s.comments.length;
  } finally {
    await cubit.close();
  }
}

class _CommentsSheet extends StatelessWidget {
  const _CommentsSheet();

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    final height = MediaQuery.sizeOf(context).height * 0.75;
    final inset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: inset),
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: c.surface,
          border: Border(top: BorderSide(color: c.strong, width: 2)),
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: c.line)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        tr('Comments'),
                        style: TextStyle(fontFamily: OLType.sans, fontWeight: FontWeight.w600, fontSize: OLType.h3, color: c.text),
                      ),
                    ),
                  ),
                  IconButton(icon: const Icon(OLIcons.close), tooltip: tr('Close'), onPressed: () => Navigator.pop(context)),
                ],
              ),
            ),
            const Expanded(child: CommentsListView()),
            const CommentInputBar(),
          ],
        ),
      ),
    );
  }
}

/// Scrollable list of comments driven by the nearest [CommentsCubit].
class CommentsListView extends StatelessWidget {
  const CommentsListView({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<CommentsCubit>().state;
    if (s.loading) return const OLLoadingList(count: 3, itemHeight: 64);
    if (s.error != null && s.comments.isEmpty) {
      return SingleChildScrollView(
        child: OLErrorView(message: errorText(s.error!), onRetry: context.read<CommentsCubit>().retry),
      );
    }
    if (s.comments.isEmpty) {
      return SingleChildScrollView(
        child: OLEmptyState(
          icon: OLIcons.comment,
          title: tr('No comments yet'),
          message: tr('Start the conversation with the first comment.'),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: s.comments.length,
      separatorBuilder: (_, _) => const SizedBox(height: 20),
      itemBuilder: (_, i) => CommentTile(comment: s.comments[i]),
    );
  }
}

/// One comment row: small avatar, name, time and text. The author can delete
/// their own comment. Requires a [CommentsCubit] above it.
class CommentTile extends StatelessWidget {
  final Comment comment;
  const CommentTile({super.key, required this.comment});

  Future<void> _delete(BuildContext context) async {
    final cubit = context.read<CommentsCubit>();
    final ok = await confirmOL(
      context,
      title: tr('Delete comment?'),
      message: tr('This comment will be removed for everyone.'),
      confirmLabel: tr('Delete'),
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    try {
      await cubit.delete(comment.id);
      if (context.mounted) showOLSnack(context, tr('Comment deleted'));
    } catch (e) {
      if (context.mounted) showOLSnack(context, errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    final mine = comment.authorId.isNotEmpty && comment.authorId == context.uid;
    final deleting = context.select<CommentsCubit, bool>((b) => b.state.deleting.contains(comment.id));
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: comment.authorId.isEmpty ? null : () => AppNav.toUser(context, comment.authorId),
          child: OLAvatar.small(name: comment.authorName, url: comment.authorAvatar),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: comment.authorName,
                      style: TextStyle(fontFamily: OLType.sans, fontWeight: FontWeight.w600, fontSize: 16, color: c.text),
                    ),
                    if (comment.createdAt != null)
                      TextSpan(
                        text: ' · ${timeAgo(comment.createdAt)}',
                        style: TextStyle(fontFamily: OLType.sans, fontSize: 16, color: c.muted),
                      ),
                  ],
                ),
              ),
              Text(
                comment.text,
                style: TextStyle(fontFamily: OLType.sans, fontSize: 16, height: 1.5, color: c.body),
              ),
            ],
          ),
        ),
        if (mine)
          deleting
              ? const SizedBox(
                  width: 44,
                  height: 44,
                  child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
                )
              : IconButton(
                  icon: Icon(OLIcons.delete, color: c.muted),
                  tooltip: tr('Delete comment'),
                  onPressed: () => _delete(context),
                ),
      ],
    );
  }
}

/// Comment input with a send button. The comment list above stays visible
/// while a comment is being posted (FD-05). Requires a [CommentsCubit].
class CommentInputBar extends StatefulWidget {
  const CommentInputBar({super.key});

  @override
  State<CommentInputBar> createState() => _CommentInputBarState();
}

class _CommentInputBarState extends State<CommentInputBar> {
  final _ctl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _ctl.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _ctl.text.trim();
    if (text.isEmpty) return;
    try {
      await context.read<CommentsCubit>().add(text);
      if (mounted) _ctl.clear();
    } catch (e) {
      if (mounted) showOLSnack(context, errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    final sending = context.select<CommentsCubit, bool>((b) => b.state.sending);
    final canSend = !sending && _ctl.text.trim().isNotEmpty;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.line)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _ctl,
                readOnly: sending,
                minLines: 1,
                maxLines: 4,
                maxLength: 1000,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                style: TextStyle(fontFamily: OLType.sans, fontSize: 16, color: c.text),
                decoration: InputDecoration(hintText: tr('Add a comment'), counterText: ''),
              ),
            ),
            const SizedBox(width: 12),
            Semantics(
              button: true,
              label: tr('Send'),
              child: Tooltip(
                message: tr('Send'),
                child: Material(
                  color: canSend || sending ? c.action : c.line,
                  borderRadius: BorderRadius.circular(OLGeometry.controlRadius),
                  child: InkWell(
                    onTap: canSend ? _send : null,
                    borderRadius: BorderRadius.circular(OLGeometry.controlRadius),
                    child: SizedBox(
                      width: OLGeometry.buttonHeight,
                      height: OLGeometry.buttonHeight,
                      child: Center(
                        child: sending
                            ? SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: c.onAction))
                            : Icon(OLIcons.send, size: 20, color: canSend ? c.onAction : c.muted),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
