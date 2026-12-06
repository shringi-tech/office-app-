import 'package:flutter/material.dart';

/// Perfact Design Language tokens used by Office Lafada (PRD Appendix D).
///
/// Access in widgets with `context.ol` (see the extension at the bottom).
@immutable
class OLColors extends ThemeExtension<OLColors> {
  final Color surface;
  final Color raised;
  final Color tint;
  final Color brand;
  final Color deep;
  final Color text;
  final Color body;
  final Color muted;
  final Color head;
  final Color line;
  final Color strong;
  final Color action;
  final Color onAction;
  final Color accent;
  final Color ink;
  final Color info;
  final Color infoSoft;
  final Color focus;
  final Color danger;
  final Color scrim;

  const OLColors({
    required this.surface,
    required this.raised,
    required this.tint,
    required this.brand,
    required this.deep,
    required this.text,
    required this.body,
    required this.muted,
    required this.head,
    required this.line,
    required this.strong,
    required this.action,
    required this.onAction,
    required this.accent,
    required this.ink,
    required this.info,
    required this.infoSoft,
    required this.focus,
    required this.danger,
    required this.scrim,
  });

  static const light = OLColors(
    surface: Color(0xFFFFFFFF),
    raised: Color(0xFFFFFFFF),
    tint: Color(0xFFECF8F1),
    brand: Color(0xFF0B7743),
    deep: Color(0xFF085631),
    text: Color(0xFF112A1E),
    body: Color(0xFF3A413E),
    muted: Color(0xFF69726E),
    head: Color(0xFF0B7743),
    line: Color(0xFFD6DBD9),
    strong: Color(0xFF0B7743),
    action: Color(0xFF0B7743),
    onAction: Color(0xFFFFFFFF),
    accent: Color(0xFFFFCA37),
    ink: Color(0xFF112A1E),
    info: Color(0xFF1070C0),
    infoSoft: Color(0xFFE8F2FB),
    focus: Color(0xFF1070C0),
    danger: Color(0xFFB3261E),
    scrim: Color(0x8C112A1E),
  );

  static const dark = OLColors(
    surface: Color(0xFF112A1E),
    raised: Color(0xFF3A413E),
    tint: Color(0xFF085631),
    brand: Color(0xFF0B7743),
    deep: Color(0xFF085631),
    text: Color(0xFFFFFFFF),
    body: Color(0xFFECF8F1),
    muted: Color(0xFFD6DBD9),
    head: Color(0xFF6FC383),
    line: Color(0xFF69726E),
    strong: Color(0xFF6FC383),
    action: Color(0xFF6FC383),
    onAction: Color(0xFF112A1E),
    accent: Color(0xFFFFCA37),
    ink: Color(0xFF112A1E),
    info: Color(0xFF2DAFE0),
    infoSoft: Color(0xFF3A413E),
    focus: Color(0xFF2DAFE0),
    danger: Color(0xFFFFB4AB),
    scrim: Color(0xB3000000),
  );

  @override
  OLColors copyWith() => this;

  @override
  OLColors lerp(ThemeExtension<OLColors>? other, double t) {
    if (other is! OLColors) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return OLColors(
      surface: l(surface, other.surface),
      raised: l(raised, other.raised),
      tint: l(tint, other.tint),
      brand: l(brand, other.brand),
      deep: l(deep, other.deep),
      text: l(text, other.text),
      body: l(body, other.body),
      muted: l(muted, other.muted),
      head: l(head, other.head),
      line: l(line, other.line),
      strong: l(strong, other.strong),
      action: l(action, other.action),
      onAction: l(onAction, other.onAction),
      accent: l(accent, other.accent),
      ink: l(ink, other.ink),
      info: l(info, other.info),
      infoSoft: l(infoSoft, other.infoSoft),
      focus: l(focus, other.focus),
      danger: l(danger, other.danger),
      scrim: l(scrim, other.scrim),
    );
  }
}

/// Typography and geometry constants.
class OLType {
  OLType._();
  static const String sans = 'IBMPlexSans';
  static const String serif = 'IBMPlexSerif';
  static const String mono = 'IBMPlexMono';

  /// Font sizes from the design canvas. Text never goes below 16.
  static const double body = 16;
  static const double h3 = 18.67;
  static const double title = 21.33;
  static const double h1 = 26.67;
  static const double display = 42.67;
}

class OLGeometry {
  OLGeometry._();
  static const double controlRadius = 2;
  static const double cardRadius = 4;
  static const double touch = 44;
  static const double buttonHeight = 48;
  static const double topBar = 64;
  static const double tabBar = 72;
  static const double gutter = 16;
}

extension OLThemeX on BuildContext {
  OLColors get ol => Theme.of(this).extension<OLColors>() ?? OLColors.light;
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
}
