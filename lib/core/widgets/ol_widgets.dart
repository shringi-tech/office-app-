import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../theme/tokens.dart';

/// Line icons used across the app. One stroke set, no emoji (PRD D.1).
class OLIcons {
  OLIcons._();
  static const home = Icons.home_outlined;
  static const groups = Icons.groups_outlined;
  static const mail = Icons.mail_outline;
  static const confess = Icons.visibility_off_outlined;
  static const chats = Icons.chat_bubble_outline;
  static const bell = Icons.notifications_none;
  static const back = Icons.arrow_back;
  static const close = Icons.close;
  static const more = Icons.more_vert;
  static const like = Icons.favorite_border;
  static const liked = Icons.favorite;
  static const comment = Icons.mode_comment_outlined;
  static const share = Icons.ios_share;
  static const photo = Icons.image_outlined;
  static const video = Icons.videocam_outlined;
  static const send = Icons.send_outlined;
  static const search = Icons.search;
  static const add = Icons.add;
  static const addPerson = Icons.person_add_alt_outlined;
  static const phone = Icons.call_outlined;
  static const videoCall = Icons.videocam_outlined;
  static const mic = Icons.mic_none;
  static const micOff = Icons.mic_off_outlined;
  static const camOff = Icons.videocam_off_outlined;
  static const flip = Icons.cameraswitch_outlined;
  static const speaker = Icons.volume_up_outlined;
  static const endCall = Icons.call_end_outlined;
  static const copy = Icons.copy_outlined;
  static const save = Icons.bookmark_border;
  static const edit = Icons.edit_outlined;
  static const delete = Icons.delete_outline;
  static const check = Icons.check;
  static const lock = Icons.lock_outline;
  static const email = Icons.alternate_email;
  static const settings = Icons.settings_outlined;
  static const logout = Icons.logout;
  static const poll = Icons.bar_chart;
  static const megaphone = Icons.campaign_outlined;
  static const flag = Icons.outlined_flag;
  static const block = Icons.block;
  static const school = Icons.school_outlined;
  static const office = Icons.business_outlined;
  static const info = Icons.info_outline;
  static const warning = Icons.warning_amber_outlined;
  static const refresh = Icons.refresh;
  static const play = Icons.play_arrow_outlined;
  static const pause = Icons.pause;
  static const sparkle = Icons.auto_awesome_outlined;
  static const visibility = Icons.visibility_outlined;
  static const visibilityOff = Icons.visibility_off_outlined;
  static const language = Icons.translate;
  static const darkMode = Icons.dark_mode_outlined;
  static const google = Icons.account_circle_outlined;
}

/// Top bar. When [onBack] is given, the title area starts with a back control.
class OLTopBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final VoidCallback? onBack;
  final List<Widget> actions;
  final PreferredSizeWidget? bottom;

  const OLTopBar({super.key, required this.title, this.onBack, this.actions = const [], this.bottom});

  @override
  Size get preferredSize => Size.fromHeight(OLGeometry.topBar + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) {
    return AppBar(
      automaticallyImplyLeading: false,
      titleSpacing: onBack == null ? 16 : 0,
      leading: onBack == null
          ? null
          : IconButton(icon: const Icon(OLIcons.back), tooltip: tr('Back'), onPressed: onBack),
      title: Text(title, overflow: TextOverflow.ellipsis),
      actions: [...actions, const SizedBox(width: 8)],
      bottom: bottom,
    );
  }
}

/// Icon button with an optional gold count badge.
class OLIconBadgeButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final int count;
  final VoidCallback? onPressed;
  const OLIconBadgeButton({super.key, required this.icon, required this.label, this.count = 0, this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: count > 0 ? '$label, $count ${tr('unread')}' : label,
      child: SizedBox(
        width: OLGeometry.touch,
        height: OLGeometry.touch,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: IconButton(icon: Icon(icon), onPressed: onPressed, tooltip: label),
            ),
            if (count > 0) Positioned(top: 2, right: 0, child: OLBadge(count: count)),
          ],
        ),
      ),
    );
  }
}

class OLBadge extends StatelessWidget {
  final int count;
  const OLBadge({super.key, required this.count});
  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    return ExcludeSemantics(
      child: Container(
        constraints: const BoxConstraints(minWidth: 22, minHeight: 22),
        padding: const EdgeInsets.symmetric(horizontal: 5),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: c.accent, borderRadius: BorderRadius.circular(2)),
        child: Text(count > 99 ? '99+' : '$count',
            style: TextStyle(fontFamily: OLType.sans, fontWeight: FontWeight.w600, fontSize: 16, height: 1.2, color: c.ink)),
      ),
    );
  }
}

enum OLButtonKind { primary, outline, quiet, gold, danger }

class OLButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final OLButtonKind kind;
  final bool expand;
  final bool loading;

  const OLButton(this.label,
      {super.key, this.onPressed, this.icon, this.kind = OLButtonKind.primary, this.expand = true, this.loading = false});

  const OLButton.outline(this.label, {super.key, this.onPressed, this.icon, this.expand = true, this.loading = false})
      : kind = OLButtonKind.outline;
  const OLButton.quiet(this.label, {super.key, this.onPressed, this.icon, this.expand = false, this.loading = false})
      : kind = OLButtonKind.quiet;
  const OLButton.gold(this.label, {super.key, this.onPressed, this.icon, this.expand = true, this.loading = false})
      : kind = OLButtonKind.gold;

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    final (Color bg, Color fg, BorderSide? side) = switch (kind) {
      OLButtonKind.primary => (c.action, c.onAction, null),
      OLButtonKind.outline => (Colors.transparent, c.head, BorderSide(color: c.strong)),
      OLButtonKind.quiet => (Colors.transparent, c.head, null),
      OLButtonKind.gold => (c.accent, c.ink, null),
      OLButtonKind.danger => (Colors.transparent, c.danger, BorderSide(color: c.danger)),
    };
    final child = loading
        ? SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: fg))
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, size: 20, color: fg), const SizedBox(width: 8)],
              Flexible(child: Text(label, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center)),
            ],
          );
    final btn = TextButton(
      onPressed: loading ? null : onPressed,
      style: TextButton.styleFrom(
        backgroundColor: onPressed == null && kind != OLButtonKind.quiet ? bg.withValues(alpha: bg.a * 0.5) : bg,
        foregroundColor: fg,
        disabledForegroundColor: fg.withValues(alpha: 0.6),
        minimumSize: Size(OLGeometry.touch, kind == OLButtonKind.quiet ? OLGeometry.touch : OLGeometry.buttonHeight),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(2), side: side ?? BorderSide.none),
        textStyle: const TextStyle(fontFamily: OLType.sans, fontSize: 16, fontWeight: FontWeight.w600, height: 1.2),
      ),
      child: child,
    );
    return expand ? SizedBox(width: double.infinity, child: btn) : btn;
  }
}

class OLCard extends StatelessWidget {
  final Widget child;
  final bool tint;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? borderColor;
  const OLCard({super.key, required this.child, this.tint = false, this.padding = const EdgeInsets.all(16), this.onTap, this.borderColor});

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    final box = Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: tint ? c.tint : c.raised,
        border: Border.all(color: borderColor ?? c.line),
        borderRadius: BorderRadius.circular(OLGeometry.cardRadius),
      ),
      child: child,
    );
    if (onTap == null) return box;
    return Material(
      color: Colors.transparent,
      child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(OLGeometry.cardRadius), child: box),
    );
  }
}

/// Labelled text field: the label sits above the input, as on the canvas.
class OLTextField extends StatelessWidget {
  final String label;
  final TextEditingController? controller;
  final String? hint;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final bool obscure;
  final Widget? suffix;
  final IconData? prefixIcon;
  final int maxLines;
  final int? minLines;
  final int? maxLength;
  final bool enabled;
  final ValueChanged<String>? onChanged;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final Iterable<String>? autofillHints;
  final String? helper;

  const OLTextField({
    super.key,
    required this.label,
    this.controller,
    this.hint,
    this.validator,
    this.keyboardType,
    this.obscure = false,
    this.suffix,
    this.prefixIcon,
    this.maxLines = 1,
    this.minLines,
    this.maxLength,
    this.enabled = true,
    this.onChanged,
    this.textInputAction,
    this.onSubmitted,
    this.autofillHints,
    this.helper,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontFamily: OLType.sans, fontWeight: FontWeight.w600, fontSize: 16, height: 1.3, color: c.text)),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          validator: validator,
          keyboardType: keyboardType,
          obscureText: obscure,
          maxLines: obscure ? 1 : maxLines,
          minLines: minLines,
          maxLength: maxLength,
          enabled: enabled,
          onChanged: onChanged,
          textInputAction: textInputAction,
          onFieldSubmitted: onSubmitted,
          autofillHints: autofillHints,
          style: TextStyle(fontFamily: OLType.sans, fontSize: 16, color: c.text),
          decoration: InputDecoration(
            hintText: hint,
            suffixIcon: suffix,
            prefixIcon: prefixIcon == null ? null : Icon(prefixIcon),
            helperText: helper,
            helperMaxLines: 3,
            helperStyle: TextStyle(fontFamily: OLType.sans, fontSize: 16, color: c.muted),
            counterText: maxLength == null ? null : '',
          ),
        ),
      ],
    );
  }
}

class OLChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;
  const OLChip({super.key, required this.label, this.selected = false, this.onTap, this.icon});

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? c.action : c.surface,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(2), side: BorderSide(color: selected ? c.action : c.line)),
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: OLGeometry.touch),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[Icon(icon, size: 20, color: selected ? c.onAction : c.text), const SizedBox(width: 6)],
                  Text(label,
                      style: TextStyle(
                          fontFamily: OLType.sans,
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                          height: 1,
                          color: selected ? c.onAction : c.text)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class OLTag extends StatelessWidget {
  final String label;
  final bool gold;
  const OLTag(this.label, {super.key, this.gold = false});
  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    return Container(
      constraints: const BoxConstraints(minHeight: 28),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: gold ? c.accent : Colors.transparent,
        border: Border.all(color: gold ? c.accent : c.line),
        borderRadius: BorderRadius.circular(2),
      ),
      child: Text(label,
          style: TextStyle(fontFamily: OLType.sans, fontWeight: FontWeight.w600, fontSize: 16, height: 1.1, color: gold ? c.ink : c.text)),
    );
  }
}

/// Segmented control (canvas `.seg`).
class OLSegmented<T> extends StatelessWidget {
  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;
  const OLSegmented({super.key, required this.options, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    return Container(
      decoration: BoxDecoration(border: Border.all(color: c.strong), borderRadius: BorderRadius.circular(2)),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          for (final (v, label) in options)
            Expanded(
              child: Semantics(
                selected: v == value,
                button: true,
                child: Material(
                  color: v == value ? c.action : Colors.transparent,
                  child: InkWell(
                    onTap: () => onChanged(v),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: OLGeometry.touch),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(label,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontFamily: OLType.sans,
                              fontWeight: FontWeight.w600,
                              fontSize: 16,
                              height: 1.1,
                              color: v == value ? c.onAction : c.head)),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Blue information panel with a word label.
class OLNote extends StatelessWidget {
  final String title;
  final String text;
  const OLNote({super.key, required this.title, required this.text});
  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(color: c.infoSoft, border: Border.all(color: c.line), borderRadius: BorderRadius.circular(2)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(fontFamily: OLType.sans, fontWeight: FontWeight.w600, fontSize: 16, color: c.info)),
          Text(text, style: TextStyle(fontFamily: OLType.sans, fontSize: 16, color: c.text, height: 1.5)),
        ],
      ),
    );
  }
}

/// Gold caution panel with ink text.
class OLCaution extends StatelessWidget {
  final String title;
  final String text;
  const OLCaution({super.key, required this.title, required this.text});
  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(color: c.accent, borderRadius: BorderRadius.circular(2)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(fontFamily: OLType.sans, fontWeight: FontWeight.w600, fontSize: 16, color: c.ink)),
          Text(text, style: TextStyle(fontFamily: OLType.sans, fontSize: 16, color: c.ink, height: 1.5)),
        ],
      ),
    );
  }
}

/// Square avatar: shows the image when a URL is set, otherwise initials.
class OLAvatar extends StatelessWidget {
  final String name;
  final String? url;
  final double size;
  final bool online;
  const OLAvatar({super.key, required this.name, this.url, this.size = 44, this.online = false});
  const OLAvatar.small({super.key, required this.name, this.url, this.online = false}) : size = 36;
  const OLAvatar.large({super.key, required this.name, this.url, this.online = false}) : size = 88;

  static String initials(String name) {
    final parts = name.trim().replaceAll('@', '').split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    final fallback = Center(
      child: Text(initials(name),
          style: TextStyle(
              fontFamily: size >= 80 ? OLType.serif : OLType.sans,
              fontWeight: FontWeight.w600,
              fontSize: size >= 80 ? OLType.h1 : 16,
              height: 1,
              color: c.text)),
    );
    final hasUrl = url != null && url!.isNotEmpty && url!.startsWith('http');
    final box = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: c.tint, border: Border.all(color: c.line), borderRadius: BorderRadius.circular(4)),
      clipBehavior: Clip.antiAlias,
      child: hasUrl
          ? Image.network(url!, fit: BoxFit.cover, width: size, height: size, errorBuilder: (_, _, _) => fallback)
          : fallback,
    );
    return Semantics(
      label: online ? '$name, ${tr('online')}' : name,
      image: true,
      child: ExcludeSemantics(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            box,
            if (online)
              Positioned(
                right: -3,
                bottom: -3,
                child: Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(color: c.brand, border: Border.all(color: c.surface, width: 2), borderRadius: BorderRadius.circular(2)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Diagonal hatch used where an image is loading or missing.
class OLHatch extends StatelessWidget {
  final double height;
  final String label;
  const OLHatch({super.key, this.height = 160, this.label = 'Image'});
  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(border: Border.all(color: c.line), borderRadius: BorderRadius.circular(4)),
      clipBehavior: Clip.antiAlias,
      child: CustomPaint(
        painter: _HatchPainter(c.tint, c.surface),
        child: Center(
          child: Text(tr(label), style: TextStyle(fontFamily: OLType.sans, fontWeight: FontWeight.w600, fontSize: 16, color: c.muted)),
        ),
      ),
    );
  }
}

class _HatchPainter extends CustomPainter {
  final Color a;
  final Color b;
  _HatchPainter(this.a, this.b);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = b);
    final p = Paint()
      ..color = a
      ..strokeWidth = 10;
    for (double x = -size.height; x < size.width + size.height; x += 20) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), p);
    }
  }

  @override
  bool shouldRepaint(covariant _HatchPainter old) => old.a != a || old.b != b;
}

/// Horizontal progress bar for poll results.
class OLBar extends StatelessWidget {
  final double value;
  const OLBar({super.key, required this.value});
  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    return Container(
      height: 12,
      decoration: BoxDecoration(color: c.tint, border: Border.all(color: c.line), borderRadius: BorderRadius.circular(2)),
      clipBehavior: Clip.antiAlias,
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: FractionallySizedBox(widthFactor: value.clamp(0, 1), heightFactor: 1, child: ColoredBox(color: c.brand)),
      ),
    );
  }
}

/// Switch row used in Settings and forms.
class OLSwitchRow extends StatelessWidget {
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  const OLSwitchRow({super.key, required this.title, this.subtitle, required this.value, this.onChanged});
  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    return MergeSemantics(
      child: InkWell(
        onTap: onChanged == null ? null : () => onChanged!(!value),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: TextStyle(fontFamily: OLType.sans, fontWeight: FontWeight.w600, fontSize: 16, color: c.text)),
                    if (subtitle != null) Text(subtitle!, style: TextStyle(fontFamily: OLType.sans, fontSize: 16, color: c.muted)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Switch(value: value, onChanged: onChanged),
            ],
          ),
        ),
      ),
    );
  }
}

/// List row with hairline divider (canvas `.li`).
class OLListItem extends StatelessWidget {
  final Widget? leading;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool highlight;
  const OLListItem({super.key, this.leading, required this.title, this.subtitle, this.trailing, this.onTap, this.highlight = false});
  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    return Material(
      color: highlight ? c.tint : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
          child: Row(
            children: [
              if (leading != null) ...[leading!, const SizedBox(width: 12)],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontFamily: OLType.sans, fontWeight: FontWeight.w600, fontSize: 16, color: c.text)),
                    if (subtitle != null)
                      Text(subtitle!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontFamily: OLType.sans, fontSize: 16, color: c.muted, height: 1.4)),
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 8), trailing!],
            ],
          ),
        ),
      ),
    );
  }
}

/// Post and card action link (icon plus text, muted unless active).
class OLActionLink extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback? onTap;
  final String? semanticLabel;
  const OLActionLink({super.key, required this.icon, required this.label, this.active = false, this.onTap, this.semanticLabel});
  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    final col = active ? c.head : c.muted;
    return Semantics(
      button: true,
      selected: active,
      label: semanticLabel,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(2),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: OLGeometry.touch, minWidth: OLGeometry.touch),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 22, color: col),
                const SizedBox(width: 6),
                ExcludeSemantics(
                  excluding: semanticLabel != null,
                  child: Text(label, style: TextStyle(fontFamily: OLType.sans, fontWeight: FontWeight.w600, fontSize: 16, color: col)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class OLSectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const OLSectionTitle(this.text, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    return Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(text,
                style: TextStyle(fontFamily: OLType.sans, fontWeight: FontWeight.w600, fontSize: OLType.h3, height: 1.3, color: c.text)),
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class OLHeading extends StatelessWidget {
  final String text;
  final double size;
  const OLHeading(this.text, {super.key, this.size = OLType.h1});
  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Text(text,
          style: TextStyle(fontFamily: OLType.serif, fontWeight: FontWeight.w600, fontSize: size, height: 1.2, color: context.ol.head)),
    );
  }
}

class OLEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  const OLEmptyState({super.key, required this.icon, required this.title, required this.message, this.actionLabel, this.onAction});
  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(color: c.tint, border: Border.all(color: c.line), borderRadius: BorderRadius.circular(4)),
              child: Icon(icon, size: 40, color: c.head),
            ),
            const SizedBox(height: 20),
            OLHeading(title, size: OLType.title),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center, style: TextStyle(fontFamily: OLType.sans, fontSize: 16, color: c.body, height: 1.5)),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 24),
              OLButton(actionLabel!, onPressed: onAction, expand: false),
            ],
          ],
        ),
      ),
    );
  }
}

class OLErrorView extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;
  const OLErrorView({super.key, required this.message, this.onRetry});
  @override
  Widget build(BuildContext context) {
    return OLEmptyState(
      icon: OLIcons.warning,
      title: tr('Something went wrong'),
      message: message,
      actionLabel: onRetry == null ? null : tr('Try again'),
      onAction: onRetry,
    );
  }
}

/// Simple skeleton list made of hairline cards.
class OLLoadingList extends StatelessWidget {
  final int count;
  final double itemHeight;
  const OLLoadingList({super.key, this.count = 4, this.itemHeight = 96});
  @override
  Widget build(BuildContext context) {
    final c = context.ol;
    return Semantics(
      label: tr('Loading'),
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        physics: const NeverScrollableScrollPhysics(),
        itemCount: count,
        separatorBuilder: (_, _) => const SizedBox(height: 16),
        itemBuilder: (_, _) => Container(
          height: itemHeight,
          decoration: BoxDecoration(color: c.tint, border: Border.all(color: c.line), borderRadius: BorderRadius.circular(4)),
        ),
      ),
    );
  }
}

/// Labelled floating action that sits above the tab bar (PRD D.2).
class OLFab extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final Object? heroTag;
  const OLFab({super.key, required this.label, required this.icon, required this.onPressed, this.heroTag});
  @override
  Widget build(BuildContext context) {
    return FloatingActionButton.extended(heroTag: heroTag ?? label, onPressed: onPressed, icon: Icon(icon), label: Text(label));
  }
}

/// Show a short message in a floating snackbar.
void showOLSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Confirmation dialog returning true when confirmed.
Future<bool> confirmOL(BuildContext context,
    {required String title, required String message, required String confirmLabel, bool destructive = false}) async {
  final res = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        OLButton.quiet(tr('Cancel'), onPressed: () => Navigator.pop(ctx, false)),
        OLButton(confirmLabel,
            expand: false,
            kind: destructive ? OLButtonKind.danger : OLButtonKind.primary,
            onPressed: () => Navigator.pop(ctx, true)),
      ],
    ),
  );
  return res ?? false;
}
