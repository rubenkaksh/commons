/// Theme bridge (design 5.1, phase B): House neutrals, type and room accent as a
/// Material [ThemeData]. A module starts from this, or maps [ModuleTheme] onto
/// its own tokens.
library;

import 'package:flutter/material.dart';

import 'src/module_theme.dart';

export 'src/module_theme.dart';

extension ModuleThemeData on ModuleTheme {
  /// Black or white, whichever reads better on [accent].
  Color get onAccent => _on(accent);

  /// [ModuleTheme.accent] becomes `primary` and `secondary`; [fontSerif] is
  /// used for display and headline styles, [fontSans] for the rest.
  ThemeData toThemeData() {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: accent,
          brightness: brightness,
        ).copyWith(
          primary: accent,
          onPrimary: onAccent,
          secondary: accent,
          onSecondary: onAccent,
          surface: surface,
          onSurface: textPrimary,
          onSurfaceVariant: textSecondary,
          surfaceContainerLowest: surface,
          surfaceContainerLow: surface,
          surfaceContainer: surface,
          surfaceContainerHigh: surface,
          surfaceContainerHighest: surface,
          surfaceTint: Colors.transparent,
          outline: line,
          outlineVariant: line,
          error: error,
          onError: _on(error),
        );
    final base = ThemeData(colorScheme: scheme, fontFamily: fontSans);
    final text = base.textTheme.apply(
      bodyColor: textPrimary,
      displayColor: textPrimary,
    );
    TextStyle? serif(TextStyle? s) => s?.copyWith(fontFamily: fontSerif);
    final corners = BorderRadius.circular(radius);
    final shape = RoundedRectangleBorder(borderRadius: corners);
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: corners,
          borderSide: BorderSide(color: color, width: width),
        );
    final button = ButtonStyle(shape: WidgetStatePropertyAll(shape));
    return base.copyWith(
      scaffoldBackgroundColor: background,
      canvasColor: background,
      cardColor: surface,
      dividerColor: line,
      focusColor: focus.withValues(alpha: 0.24),
      textTheme: text.copyWith(
        displayLarge: serif(text.displayLarge),
        displayMedium: serif(text.displayMedium),
        displaySmall: serif(text.displaySmall),
        headlineLarge: serif(text.headlineLarge),
        headlineMedium: serif(text.headlineMedium),
        headlineSmall: serif(text.headlineSmall),
        bodySmall: text.bodySmall?.copyWith(color: textSecondary),
        labelSmall: text.labelSmall?.copyWith(color: textSecondary),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: textPrimary,
      ),
      dividerTheme: DividerThemeData(color: line),
      cardTheme: CardThemeData(
        color: surface,
        shape: RoundedRectangleBorder(
          borderRadius: corners,
          side: BorderSide(color: line),
        ),
      ),
      dialogTheme: DialogThemeData(backgroundColor: surface, shape: shape),
      popupMenuTheme: PopupMenuThemeData(color: surface, shape: shape),
      inputDecorationTheme: InputDecorationThemeData(
        border: border(line),
        enabledBorder: border(line),
        focusedBorder: border(focus, 2),
        errorBorder: border(error),
        focusedErrorBorder: border(error, 2),
      ),
      filledButtonTheme: FilledButtonThemeData(style: button),
      elevatedButtonTheme: ElevatedButtonThemeData(style: button),
      outlinedButtonTheme: OutlinedButtonThemeData(style: button),
      textButtonTheme: TextButtonThemeData(style: button),
    );
  }
}

Color _on(Color c) =>
    ThemeData.estimateBrightnessForColor(c) == Brightness.dark
    ? Colors.white
    : Colors.black;
