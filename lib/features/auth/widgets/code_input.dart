import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/tokens.dart';

/// Six separate digit boxes for the email code. Typing advances to the next
/// box, deleting moves back, and pasting a code fills every box.
class CodeInput extends StatefulWidget {
  final int length;
  final ValueChanged<String> onChanged;
  final ValueChanged<String>? onCompleted;
  final bool enabled;

  const CodeInput({super.key, this.length = 6, required this.onChanged, this.onCompleted, this.enabled = true});

  @override
  State<CodeInput> createState() => CodeInputState();
}

class CodeInputState extends State<CodeInput> {
  late final List<TextEditingController> _ctrls = List.generate(widget.length, (_) => TextEditingController());
  late final List<FocusNode> _nodes = List.generate(widget.length, (i) => FocusNode(onKeyEvent: (n, e) => _onKey(i, e)));
  late final List<String> _values = List.filled(widget.length, '');

  String get code => _values.join();

  /// Empties every box and focuses the first.
  void clear() {
    for (var i = 0; i < widget.length; i++) {
      _values[i] = '';
      _ctrls[i].text = '';
    }
    _nodes.first.requestFocus();
    widget.onChanged(code);
  }

  @override
  void dispose() {
    for (final c in _ctrls) {
      c.dispose();
    }
    for (final n in _nodes) {
      n.dispose();
    }
    super.dispose();
  }

  KeyEventResult _onKey(int i, KeyEvent e) {
    // Backspace in an empty box clears the previous box and moves there.
    if (e is KeyDownEvent && e.logicalKey == LogicalKeyboardKey.backspace && _values[i].isEmpty && i > 0) {
      _set(i - 1, '');
      _nodes[i - 1].requestFocus();
      _notify();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _set(int i, String v) {
    _values[i] = v;
    _ctrls[i].value = TextEditingValue(text: v, selection: TextSelection.collapsed(offset: v.length));
  }

  void _notify() {
    final c = code;
    widget.onChanged(c);
    if (c.length == widget.length) widget.onCompleted?.call(c);
  }

  void _onChanged(int i, String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    final old = _values[i];
    if (digits.isEmpty) {
      // Deleted the digit in this box: step back to the previous one.
      _set(i, '');
      if (i > 0) _nodes[i - 1].requestFocus();
    } else if (digits.length == 1) {
      _set(i, digits);
      _advance(i);
    } else if (digits.length == 2 && old.isNotEmpty) {
      // Typed over an existing digit: keep the new one.
      final next = digits[0] == old ? digits[1] : digits[0];
      _set(i, next);
      _advance(i);
    } else {
      // Pasted several digits: fill from this box onwards.
      var j = i;
      for (final ch in digits.split('')) {
        if (j >= widget.length) break;
        _set(j, ch);
        j++;
      }
      if (j >= widget.length) {
        _nodes[widget.length - 1].unfocus();
      } else {
        _nodes[j].requestFocus();
      }
    }
    _notify();
  }

  void _advance(int i) {
    if (i < widget.length - 1) {
      _nodes[i + 1].requestFocus();
    } else {
      _nodes[i].unfocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    final border = OutlineInputBorder(borderRadius: BorderRadius.circular(2), borderSide: BorderSide(color: c.strong));
    return Row(
      children: [
        for (var i = 0; i < widget.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Semantics(
              label: tr('Digit {n} of {total}', {'n': '${i + 1}', 'total': '${widget.length}'}),
              textField: true,
              child: TextField(
                controller: _ctrls[i],
                focusNode: _nodes[i],
                enabled: widget.enabled,
                autofocus: i == 0,
                keyboardType: TextInputType.number,
                textInputAction: i == widget.length - 1 ? TextInputAction.done : TextInputAction.next,
                textAlign: TextAlign.center,
                autofillHints: i == 0 ? const [AutofillHints.oneTimeCode] : null,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (v) => _onChanged(i, v),
                style: TextStyle(fontFamily: OLType.mono, fontSize: OLType.h1, height: 1.2, color: c.text),
                decoration: InputDecoration(
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  constraints: const BoxConstraints(minHeight: 56),
                  border: border,
                  enabledBorder: border,
                  counterText: '',
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
