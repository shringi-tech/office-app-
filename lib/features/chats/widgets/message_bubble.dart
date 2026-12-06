import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/ol_widgets.dart';
import '../../../data/models/models.dart';

/// One message in the chat room. Mine are filled with the action colour,
/// theirs are bordered; system and call messages are small centred rows.
class MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final bool mine;

  /// Upload progress from 0 to 1 for an image being sent.
  final double? progress;
  final VoidCallback? onRetry;

  const MessageBubble({super.key, required this.message, required this.mine, this.progress, this.onRetry});

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    final m = message;
    final time = clockTime(m.createdAt);

    if (m.type == MessageType.system) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 24),
        child: Text(m.text, textAlign: TextAlign.center, style: TextStyle(color: c.muted, fontSize: OLType.body, height: 1.4)),
      );
    }

    if (m.type == MessageType.call) {
      return Semantics(
        label: [m.text, if (time.isNotEmpty) time].join(', '),
        excludeSemantics: true,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(OLIcons.phone, size: 20, color: c.muted),
            const SizedBox(width: 8),
            Flexible(
              child: Text(m.text.isEmpty ? tr('Call') : m.text,
                  style: TextStyle(color: c.muted, fontSize: OLType.body)),
            ),
            if (time.isNotEmpty) ...[
              const SizedBox(width: 8),
              Text(time, style: TextStyle(color: c.muted, fontSize: OLType.body)),
            ],
          ],
        ),
      );
    }

    final fg = mine ? c.onAction : c.text;
    final bg = mine ? c.action : c.surface;
    final border = mine ? c.action : c.line;
    final failed = m.sendState == SendState.failed;

    Widget content;
    if (m.type == MessageType.image) {
      content = _image(context);
    } else {
      content = Text(m.text, style: TextStyle(color: fg, fontSize: OLType.body, height: 1.5));
    }

    final bubble = Container(
      constraints: BoxConstraints(maxWidth: (MediaQuery.sizeOf(context).width * 0.75).clamp(0, 300).toDouble()),
      padding: m.type == MessageType.image ? const EdgeInsets.all(4) : const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        border: Border.all(color: failed ? c.danger : border),
        borderRadius: BorderRadius.circular(OLGeometry.cardRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          content,
          if (time.isNotEmpty)
            Padding(
              padding: m.type == MessageType.image ? const EdgeInsets.fromLTRB(0, 4, 8, 4) : const EdgeInsets.only(top: 2),
              child: Text(time, style: TextStyle(color: mine ? c.onAction : c.muted, fontSize: OLType.body, height: 1.2)),
            ),
        ],
      ),
    );

    final who = mine ? tr('You') : tr('They');
    final kind = m.type == MessageType.image ? tr('Photo') : m.text;
    return Align(
      alignment: mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
      child: Semantics(
        label: [who, kind, if (time.isNotEmpty) time].join(', '),
        button: onRetry != null,
        excludeSemantics: true,
        child: GestureDetector(onTap: onRetry, child: bubble),
      ),
    );
  }

  Widget _image(BuildContext context) {
    final c = context.ol;
    final m = message;
    if (m.imageUrl.isEmpty) {
      // Still uploading or failed.
      final p = progress;
      return SizedBox(
        width: 240,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            OLHatch(
              height: 160,
              label: m.sendState == SendState.failed
                  ? tr('Image not sent')
                  : (p == null ? tr('Uploading') : tr('Uploading {n}%', {'n': '${(p * 100).round()}'})),
            ),
            if (p != null && m.sendState == SendState.pending) ...[
              const SizedBox(height: 4),
              LinearProgressIndicator(value: p, color: c.onAction, backgroundColor: c.tint, minHeight: 4),
            ],
          ],
        ),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(2),
      child: Image.network(
        m.imageUrl,
        width: 240,
        fit: BoxFit.cover,
        loadingBuilder: (_, child, ev) => ev == null ? child : SizedBox(width: 240, child: OLHatch(height: 160, label: tr('Loading'))),
        errorBuilder: (_, _, _) => SizedBox(width: 240, child: OLHatch(height: 160, label: tr('Image not available'))),
      ),
    );
  }
}

/// The delivery word under my latest message, and the retry prompt under a
/// failed one (MS-06).
class MessageStatusLine extends StatelessWidget {
  final ChatMessage message;
  final VoidCallback? onRetry;
  const MessageStatusLine({super.key, required this.message, this.onRetry});

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    final (String word, Color color) = switch (message.sendState) {
      SendState.failed => (tr('Not sent, tap to retry'), c.danger),
      SendState.pending => (tr('Sending'), c.muted),
      SendState.sent => (message.seen ? tr('Seen') : tr('Sent'), message.seen ? c.head : c.muted),
    };
    final text = Text(word,
        style: TextStyle(
            color: color,
            fontSize: OLType.body,
            fontWeight: message.sendState == SendState.failed ? FontWeight.w600 : FontWeight.w400));
    return Align(
      alignment: AlignmentDirectional.centerEnd,
      child: onRetry == null
          ? Padding(padding: const EdgeInsets.only(top: 4), child: text)
          : Semantics(
              button: true,
              child: InkWell(
                onTap: onRetry,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: OLGeometry.touch),
                  child: Align(widthFactor: 1, alignment: AlignmentDirectional.centerEnd, child: text),
                ),
              ),
            ),
    );
  }
}
