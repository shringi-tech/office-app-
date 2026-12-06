import 'package:flutter/material.dart';

import '../../../core/theme/tokens.dart';

/// Call screens always sit on deep green in both themes (canvas Call and
/// Incoming), so their foreground is the light theme's on-action white.
Color callForeground(BuildContext context) => OLColors.light.onAction;

/// A labelled square call control: outlined, filled when [active], or gold
/// for the primary action (End, Accept).
class CallControlButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool active;
  final bool gold;
  final double size;
  final bool loading;

  const CallControlButton({
    super.key,
    required this.icon,
    required this.label,
    this.onPressed,
    this.active = false,
    this.gold = false,
    this.size = 56,
    this.loading = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    final fg = callForeground(context);
    final Color boxColor = gold ? c.accent : (active ? fg : Colors.transparent);
    final Color iconColor = gold ? c.ink : (active ? c.deep : fg);
    final disabled = onPressed == null && !loading;
    return Semantics(
      button: true,
      toggled: gold ? null : active,
      label: label,
      excludeSemantics: true,
      child: Opacity(
        opacity: disabled ? 0.5 : 1,
        child: InkWell(
          onTap: loading ? null : onPressed,
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                    color: boxColor,
                    border: gold ? null : Border.all(color: fg, width: size > 60 ? 2 : 1),
                    borderRadius: BorderRadius.circular(OLGeometry.controlRadius),
                  ),
                  child: Center(
                    child: loading
                        ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: iconColor))
                        : Icon(icon, color: iconColor, size: 26),
                  ),
                ),
                const SizedBox(height: 6),
                Text(label, style: TextStyle(fontFamily: OLType.sans, fontSize: OLType.body, color: fg, height: 1.2)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The large avatar on deep green, with a brand fill and white border as in
/// the canvas.
class CallAvatar extends StatelessWidget {
  final String name;
  final String url;
  const CallAvatar({super.key, required this.name, required this.url});

  static String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    final fg = callForeground(context);
    final initials = Center(
      child: Text(_initials(name),
          style: TextStyle(fontFamily: OLType.serif, fontWeight: FontWeight.w600, fontSize: OLType.h1, color: fg, height: 1)),
    );
    final hasUrl = url.startsWith('http');
    return ExcludeSemantics(
      child: Container(
        width: 88,
        height: 88,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: c.brand,
          border: Border.all(color: fg),
          borderRadius: BorderRadius.circular(OLGeometry.cardRadius),
        ),
        child: hasUrl ? Image.network(url, fit: BoxFit.cover, errorBuilder: (_, _, _) => initials) : initials,
      ),
    );
  }
}
