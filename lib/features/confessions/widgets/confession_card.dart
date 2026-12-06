import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/ol_widgets.dart';
import '../../../data/models/models.dart';

enum ConfessionAction { delete, report, block }

/// Confession card (Confessions canvas): anonymous header, text, five
/// text-labelled reactions (CF-04), Reply and an options menu.
class ConfessionCard extends StatelessWidget {
  final Confession confession;
  final bool mine;
  final bool reported;
  final ValueChanged<String> onReact;
  final VoidCallback onReply;
  final ValueChanged<ConfessionAction> onAction;

  const ConfessionCard({
    super.key,
    required this.confession,
    required this.mine,
    required this.reported,
    required this.onReact,
    required this.onReply,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    final replies = confession.commentCount;
    return OLCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              OLAvatar(name: tr('Anonymous')),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr('Anonymous'),
                        style: TextStyle(fontFamily: OLType.sans, fontWeight: FontWeight.w600, fontSize: 16, color: c.text)),
                    Text(timeAgo(confession.createdAt), style: TextStyle(fontFamily: OLType.sans, fontSize: 16, color: c.muted)),
                  ],
                ),
              ),
              PopupMenuButton<ConfessionAction>(
                tooltip: tr('Confession options'),
                icon: Icon(OLIcons.more, color: c.text),
                onSelected: onAction,
                itemBuilder: (_) => [
                  if (mine)
                    PopupMenuItem(
                      value: ConfessionAction.delete,
                      child: _MenuRow(icon: OLIcons.delete, label: tr('Delete my post')),
                    ),
                  if (!mine && !reported)
                    PopupMenuItem(
                      value: ConfessionAction.report,
                      child: _MenuRow(icon: OLIcons.flag, label: tr('Report')),
                    ),
                  if (!mine)
                    PopupMenuItem(
                      value: ConfessionAction.block,
                      child: _MenuRow(icon: OLIcons.block, label: tr('Block this poster')),
                    ),
                  if (!mine && reported)
                    PopupMenuItem(
                      enabled: false,
                      child: _MenuRow(icon: OLIcons.check, label: tr('Reported')),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(confession.text, style: TextStyle(fontFamily: OLType.sans, fontSize: 16, height: 1.5, color: c.text)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final e in reactionLabels.entries)
                ReactionButton(
                  label: tr(e.value),
                  count: confession.reactions[e.key] ?? 0,
                  selected: confession.myReaction == e.key,
                  onTap: () => onReact(e.key),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Transform.translate(
            offset: const Offset(-10, 0),
            child: OLActionLink(
              icon: OLIcons.comment,
              label: replies > 0 ? '${tr('Reply')} (${countFormat(replies)})' : tr('Reply'),
              semanticLabel: replies > 0 ? tr('Reply, {n} replies', {'n': countFormat(replies)}) : tr('Reply'),
              onTap: onReply,
            ),
          ),
        ],
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  final IconData icon;
  final String label;
  const _MenuRow({required this.icon, required this.label});
  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 22, color: context.ol.text),
        const SizedBox(width: 12),
        Flexible(child: Text(label, style: TextStyle(fontFamily: OLType.sans, fontSize: 16, color: context.ol.text))),
      ],
    );
  }
}

/// Text-labelled reaction: the word plus its count. The selected reaction is
/// shown with a strong border and the word "Your reaction" for readers.
class ReactionButton extends StatelessWidget {
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;
  const ReactionButton({super.key, required this.label, required this.count, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    return Semantics(
      button: true,
      selected: selected,
      label: selected
          ? tr('{label}, {n}, your reaction', {'label': label, 'n': countFormat(count)})
          : tr('{label}, {n}', {'label': label, 'n': countFormat(count)}),
      child: ExcludeSemantics(
        child: Material(
          color: selected ? c.tint : c.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(OLGeometry.controlRadius),
            side: BorderSide(color: selected ? c.strong : c.line, width: selected ? 2 : 1),
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(OLGeometry.controlRadius),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: OLGeometry.touch, minWidth: OLGeometry.touch),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(label,
                        style: TextStyle(
                            fontFamily: OLType.sans,
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                            height: 1,
                            color: selected ? c.head : c.text)),
                    const SizedBox(width: 6),
                    Text(countFormat(count),
                        style: TextStyle(
                            fontFamily: OLType.mono, fontSize: 16, height: 1, color: selected ? c.head : c.muted)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
