import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/session/session_cubit.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/ol_widgets.dart';
import '../../../data/repositories/repositories.dart';
import '../cubit/confessions_cubit.dart';

/// Opens the anonymous replies sheet. [onAdded] runs after each reply posts.
Future<void> showConfessionComments(BuildContext context,
    {required ConfessionRepository repo, required String confessionId, required VoidCallback onAdded}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.zero,
      side: BorderSide(color: context.ol.strong, width: 2),
    ),
    builder: (_) => BlocProvider(
      create: (_) => ConfessionCommentsCubit(repo, confessionId),
      child: _CommentsSheet(onAdded: onAdded),
    ),
  );
}

class _CommentsSheet extends StatefulWidget {
  final VoidCallback onAdded;
  const _CommentsSheet({required this.onAdded});
  @override
  State<_CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<_CommentsSheet> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final body = _text.text.trim();
    if (body.isEmpty) return;
    try {
      await context.read<ConfessionCommentsCubit>().send(body);
      if (!mounted) return;
      _text.clear();
      widget.onAdded();
    } catch (e) {
      if (!mounted) return;
      showOLSnack(context, errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    final media = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: media.size.height * 0.85),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
              child: Row(
                children: [
                  Expanded(child: OLSectionTitle(tr('Anonymous replies'))),
                  IconButton(tooltip: tr('Close'), icon: const Icon(OLIcons.close), onPressed: () => Navigator.pop(context)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: OLNote(title: tr('Anonymous'), text: tr('Replies show a pseudonym. Your name is never shown.')),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: BlocBuilder<ConfessionCommentsCubit, ConfessionCommentsState>(
                builder: (context, s) {
                  if (s.loading) return const SizedBox(height: 240, child: OLLoadingList(count: 3, itemHeight: 64));
                  if (s.error != null) {
                    return OLErrorView(message: s.error!, onRetry: context.read<ConfessionCommentsCubit>().retry);
                  }
                  if (s.comments.isEmpty) {
                    return OLEmptyState(
                      icon: OLIcons.comment,
                      title: tr('No replies yet'),
                      message: tr('Be the first to reply. Your reply is anonymous too.'),
                    );
                  }
                  return ListView.builder(
                    shrinkWrap: true,
                    itemCount: s.comments.length,
                    itemBuilder: (_, i) {
                      final cm = s.comments[i];
                      final name = cm.authorName.isEmpty ? tr('Anonymous') : cm.authorName;
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            OLAvatar.small(name: tr('Anonymous')),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    spacing: 8,
                                    children: [
                                      Text(name,
                                          style: TextStyle(
                                              fontFamily: OLType.sans, fontWeight: FontWeight.w600, fontSize: 16, color: c.text)),
                                      Text(timeAgo(cm.createdAt),
                                          style: TextStyle(fontFamily: OLType.sans, fontSize: 16, color: c.muted)),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(cm.text,
                                      style: TextStyle(fontFamily: OLType.sans, fontSize: 16, height: 1.5, color: c.text)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
              decoration: BoxDecoration(border: Border(top: BorderSide(color: c.line))),
              child: SafeArea(
                top: false,
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _text,
                        minLines: 1,
                        maxLines: 4,
                        maxLength: 500,
                        textInputAction: TextInputAction.newline,
                        style: TextStyle(fontFamily: OLType.sans, fontSize: 16, color: c.text),
                        decoration: InputDecoration(hintText: tr('Reply anonymously'), counterText: ''),
                      ),
                    ),
                    const SizedBox(width: 4),
                    BlocBuilder<ConfessionCommentsCubit, ConfessionCommentsState>(
                      buildWhen: (a, b) => a.sending != b.sending,
                      builder: (context, s) => SizedBox(
                        width: OLGeometry.touch,
                        height: OLGeometry.touch,
                        child: s.sending
                            ? Center(
                                child: SizedBox(
                                    width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: c.head)))
                            : IconButton(
                                tooltip: tr('Send reply'),
                                icon: Icon(OLIcons.send, color: c.head),
                                onPressed: _send,
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
