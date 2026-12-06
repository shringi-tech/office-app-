import 'package:flutter/material.dart';

import 'tokens.dart';

/// Material themes built from the Perfact tokens. Hairlines replace shadows,
/// corners are 2 px on controls and 4 px on cards, fonts are bundled IBM Plex.
class AppTheme {
  AppTheme._();

  static ThemeData get lightTheme => _build(OLColors.light, Brightness.light);
  static ThemeData get darkTheme => _build(OLColors.dark, Brightness.dark);

  static ThemeData _build(OLColors c, Brightness b) {
    const ctl = BorderRadius.all(Radius.circular(OLGeometry.controlRadius));
    const card = BorderRadius.all(Radius.circular(OLGeometry.cardRadius));

    TextStyle sans(double size, FontWeight w, Color col, {double h = 1.5}) =>
        TextStyle(fontFamily: OLType.sans, fontSize: size, fontWeight: w, color: col, height: h);
    TextStyle serif(double size, Color col) =>
        TextStyle(fontFamily: OLType.serif, fontSize: size, fontWeight: FontWeight.w600, color: col, height: 1.2);

    final textTheme = TextTheme(
      displaySmall: serif(OLType.display, c.head),
      headlineMedium: serif(OLType.h1, c.head),
      headlineSmall: serif(OLType.title, c.head),
      titleLarge: serif(OLType.title, c.head),
      titleMedium: sans(OLType.h3, FontWeight.w600, c.text, h: 1.3),
      titleSmall: sans(OLType.body, FontWeight.w600, c.text, h: 1.3),
      bodyLarge: sans(OLType.body, FontWeight.w400, c.body),
      bodyMedium: sans(OLType.body, FontWeight.w400, c.body),
      bodySmall: sans(OLType.body, FontWeight.w400, c.muted),
      labelLarge: sans(OLType.body, FontWeight.w600, c.text, h: 1.2),
      labelMedium: sans(OLType.body, FontWeight.w600, c.text, h: 1.2),
      labelSmall: sans(OLType.body, FontWeight.w600, c.muted, h: 1.2),
    );

    final scheme = ColorScheme(
      brightness: b,
      primary: c.action,
      onPrimary: c.onAction,
      secondary: c.accent,
      onSecondary: c.ink,
      tertiary: c.info,
      onTertiary: Colors.white,
      error: c.danger,
      onError: b == Brightness.light ? Colors.white : c.ink,
      surface: c.surface,
      onSurface: c.text,
      surfaceContainerHighest: c.tint,
      outline: c.line,
      outlineVariant: c.line,
    );

    final inputBorder = OutlineInputBorder(borderRadius: ctl, borderSide: BorderSide(color: c.strong));

    return ThemeData(
      useMaterial3: true,
      brightness: b,
      colorScheme: scheme,
      fontFamily: OLType.sans,
      scaffoldBackgroundColor: c.surface,
      canvasColor: c.surface,
      dividerColor: c.line,
      textTheme: textTheme,
      extensions: [c],
      splashFactory: InkRipple.splashFactory,
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      appBarTheme: AppBarTheme(
        backgroundColor: c.surface,
        foregroundColor: c.text,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: OLGeometry.topBar,
        centerTitle: false,
        titleTextStyle: serif(OLType.title, c.head),
        iconTheme: IconThemeData(color: c.text, size: 24),
        shape: Border(bottom: BorderSide(color: c.line)),
      ),
      dividerTheme: DividerThemeData(color: c.line, thickness: 1, space: 1),
      cardTheme: CardThemeData(
        color: c.raised,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: card, side: BorderSide(color: c.line)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: c.action,
          foregroundColor: c.onAction,
          elevation: 0,
          minimumSize: const Size(OLGeometry.touch, OLGeometry.buttonHeight),
          shape: const RoundedRectangleBorder(borderRadius: ctl),
          textStyle: sans(OLType.body, FontWeight.w600, c.onAction, h: 1.2),
          padding: const EdgeInsets.symmetric(horizontal: 16),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.action,
          foregroundColor: c.onAction,
          minimumSize: const Size(OLGeometry.touch, OLGeometry.buttonHeight),
          shape: const RoundedRectangleBorder(borderRadius: ctl),
          textStyle: sans(OLType.body, FontWeight.w600, c.onAction, h: 1.2),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: c.head,
          minimumSize: const Size(OLGeometry.touch, OLGeometry.buttonHeight),
          side: BorderSide(color: c.strong),
          shape: const RoundedRectangleBorder(borderRadius: ctl),
          textStyle: sans(OLType.body, FontWeight.w600, c.head, h: 1.2),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: c.head,
          minimumSize: const Size(OLGeometry.touch, OLGeometry.touch),
          shape: const RoundedRectangleBorder(borderRadius: ctl),
          textStyle: sans(OLType.body, FontWeight.w600, c.head, h: 1.2),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: c.text,
          minimumSize: const Size(OLGeometry.touch, OLGeometry.touch),
          shape: const RoundedRectangleBorder(borderRadius: ctl),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        hintStyle: sans(OLType.body, FontWeight.w400, c.muted),
        labelStyle: sans(OLType.body, FontWeight.w600, c.text),
        floatingLabelBehavior: FloatingLabelBehavior.never,
        border: inputBorder,
        enabledBorder: inputBorder,
        focusedBorder: OutlineInputBorder(borderRadius: ctl, borderSide: BorderSide(color: c.focus, width: 2)),
        errorBorder: OutlineInputBorder(borderRadius: ctl, borderSide: BorderSide(color: c.danger)),
        focusedErrorBorder: OutlineInputBorder(borderRadius: ctl, borderSide: BorderSide(color: c.danger, width: 2)),
        errorStyle: sans(OLType.body, FontWeight.w400, c.danger, h: 1.3),
        prefixIconColor: c.muted,
        suffixIconColor: c.muted,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: c.surface,
        selectedColor: c.action,
        side: BorderSide(color: c.line),
        shape: const RoundedRectangleBorder(borderRadius: ctl),
        labelStyle: sans(OLType.body, FontWeight.w600, c.text, h: 1),
        secondaryLabelStyle: sans(OLType.body, FontWeight.w600, c.onAction, h: 1),
        showCheckmark: false,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: c.head,
        unselectedLabelColor: c.muted,
        labelStyle: sans(OLType.body, FontWeight.w600, c.head, h: 1.1),
        unselectedLabelStyle: sans(OLType.body, FontWeight.w600, c.muted, h: 1.1),
        indicator: UnderlineTabIndicator(borderSide: BorderSide(color: c.strong, width: 3)),
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: c.line,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        modalBarrierColor: c.scrim,
        shape: Border(top: BorderSide(color: c.strong, width: 2)),
        elevation: 0,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: card, side: BorderSide(color: c.line)),
        titleTextStyle: serif(OLType.title, c.head),
        contentTextStyle: sans(OLType.body, FontWeight.w400, c.body),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: c.ink,
        contentTextStyle: sans(OLType.body, FontWeight.w400, Colors.white),
        behavior: SnackBarBehavior.floating,
        shape: const RoundedRectangleBorder(borderRadius: ctl),
        elevation: 0,
        actionTextColor: c.accent,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: c.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: card, side: BorderSide(color: c.line)),
        textStyle: sans(OLType.body, FontWeight.w400, c.text),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: c.text,
        textColor: c.text,
        minVerticalPadding: 12,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        titleTextStyle: sans(OLType.body, FontWeight.w600, c.text),
        subtitleTextStyle: sans(OLType.body, FontWeight.w400, c.muted),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: c.action, linearTrackColor: c.tint),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: c.action,
        foregroundColor: c.onAction,
        elevation: 0,
        highlightElevation: 0,
        shape: const RoundedRectangleBorder(borderRadius: ctl),
        extendedTextStyle: sans(OLType.body, FontWeight.w600, c.onAction, h: 1.2),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? c.onAction : c.strong),
        trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? c.action : c.tint),
        trackOutlineColor: WidgetStatePropertyAll(c.strong),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? c.action : Colors.transparent),
        side: BorderSide(color: c.strong, width: 1.5),
        shape: const RoundedRectangleBorder(borderRadius: ctl),
      ),
      radioTheme: RadioThemeData(fillColor: WidgetStatePropertyAll(c.action)),
      dropdownMenuTheme: DropdownMenuThemeData(textStyle: sans(OLType.body, FontWeight.w400, c.text)),
      navigationBarTheme: NavigationBarThemeData(backgroundColor: c.surface, surfaceTintColor: Colors.transparent),
    );
  }
}
