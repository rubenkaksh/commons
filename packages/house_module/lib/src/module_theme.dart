import 'dart:ui' show Brightness, Color;

/// Tokens House pushes to a module through `ModuleHost.theme`. Each module maps
/// this to its own ThemeData.
class ModuleTheme {
  const ModuleTheme({
    required this.brightness,
    required this.background,
    required this.surface,
    required this.line,
    required this.textPrimary,
    required this.textSecondary,
    required this.error,
    required this.focus,
    required this.radius,
    required this.fontSans,
    required this.fontSerif,
    required this.accent,
  });

  final Brightness brightness;
  final Color background;
  final Color surface;
  final Color line;
  final Color textPrimary;
  final Color textSecondary;
  final Color error;
  final Color focus;
  final double radius;
  final String fontSans;
  final String fontSerif;

  /// The room's token colour.
  final Color accent;

  ModuleTheme copyWith({
    Brightness? brightness,
    Color? background,
    Color? surface,
    Color? line,
    Color? textPrimary,
    Color? textSecondary,
    Color? error,
    Color? focus,
    double? radius,
    String? fontSans,
    String? fontSerif,
    Color? accent,
  }) => ModuleTheme(
    brightness: brightness ?? this.brightness,
    background: background ?? this.background,
    surface: surface ?? this.surface,
    line: line ?? this.line,
    textPrimary: textPrimary ?? this.textPrimary,
    textSecondary: textSecondary ?? this.textSecondary,
    error: error ?? this.error,
    focus: focus ?? this.focus,
    radius: radius ?? this.radius,
    fontSans: fontSans ?? this.fontSans,
    fontSerif: fontSerif ?? this.fontSerif,
    accent: accent ?? this.accent,
  );

  /// A neutral light theme, handy as a default in tests and fakes.
  static const ModuleTheme light = ModuleTheme(
    brightness: Brightness.light,
    background: Color(0xFFFFFFFF),
    surface: Color(0xFFF5F5F5),
    line: Color(0xFFDDDDDD),
    textPrimary: Color(0xFF111111),
    textSecondary: Color(0xFF666666),
    error: Color(0xFFB00020),
    focus: Color(0xFF3366FF),
    radius: 8,
    fontSans: 'sans-serif',
    fontSerif: 'serif',
    accent: Color(0xFFE8590C),
  );

  @override
  bool operator ==(Object other) =>
      other is ModuleTheme &&
      other.brightness == brightness &&
      other.background == background &&
      other.surface == surface &&
      other.line == line &&
      other.textPrimary == textPrimary &&
      other.textSecondary == textSecondary &&
      other.error == error &&
      other.focus == focus &&
      other.radius == radius &&
      other.fontSans == fontSans &&
      other.fontSerif == fontSerif &&
      other.accent == accent;

  @override
  int get hashCode => Object.hash(
    brightness,
    background,
    surface,
    line,
    textPrimary,
    textSecondary,
    error,
    focus,
    radius,
    fontSans,
    fontSerif,
    accent,
  );
}
