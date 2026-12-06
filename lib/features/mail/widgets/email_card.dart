import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/ol_widgets.dart';
import '../../../data/models/models.dart';

/// One tone card on the results view (MailResults canvas). The header
/// expands and collapses the email; the body shows the email in a readable
/// box with Copy and Save actions.
class EmailCard extends StatefulWidget {
  final GeneratedEmail email;
  final bool initiallyExpanded;

  /// When true the email text can be changed before saving (draft editing).
  final bool editable;
  final bool saved;
  final bool saving;
  final ValueChanged<String> onCopy;
  final ValueChanged<String> onSave;

  const EmailCard({
    super.key,
    required this.email,
    required this.onCopy,
    required this.onSave,
    this.initiallyExpanded = false,
    this.editable = false,
    this.saved = false,
    this.saving = false,
  });

  @override
  State<EmailCard> createState() => _EmailCardState();
}

class _EmailCardState extends State<EmailCard> {
  late bool _expanded = widget.initiallyExpanded;
  late final TextEditingController _text = TextEditingController(text: widget.email.text);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  String get _current => widget.editable ? _text.text : widget.email.text;

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    final textStyle = TextStyle(fontFamily: OLType.sans, fontSize: 16, height: 1.5, color: c.text);
    return OLCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: _expanded,
            child: InkWell(
              onTap: () => setState(() => _expanded = !_expanded),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(widget.email.tone,
                            style: TextStyle(fontFamily: OLType.sans, fontWeight: FontWeight.w600, fontSize: 16, color: c.text)),
                      ),
                      if (widget.saved) ...[
                        OLTag(tr('Saved')),
                        const SizedBox(width: 8),
                      ],
                      ExcludeSemantics(
                        child: Icon(_expanded ? Icons.expand_less : Icons.expand_more, size: 24, color: c.text),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (_expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.editable)
                    TextField(
                      controller: _text,
                      minLines: 6,
                      maxLines: null,
                      keyboardType: TextInputType.multiline,
                      style: textStyle,
                      decoration: InputDecoration(hintText: tr('Email text')),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: c.surface,
                        border: Border.all(color: c.line),
                        borderRadius: BorderRadius.circular(OLGeometry.controlRadius),
                      ),
                      child: SelectableText(widget.email.text, style: textStyle),
                    ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OLButton.outline(tr('Copy'), icon: OLIcons.copy, onPressed: () => widget.onCopy(_current)),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OLButton(
                          widget.saved ? tr('Update draft') : tr('Save draft'),
                          icon: OLIcons.save,
                          loading: widget.saving,
                          onPressed: () => widget.onSave(_current),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
