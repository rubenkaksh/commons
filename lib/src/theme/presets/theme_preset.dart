import 'package:flutter/material.dart';

import '../component_themes.dart';
import '../typography.dart';

/// A named, reusable light/dark [ColorScheme] pair that can be turned into a
/// full app [ThemeData] via [ComponentThemes.build].
class ThemePreset {
  const ThemePreset({
    required this.id,
    required this.name,
    required this.description,
    required this.source,
    required this.light,
    required this.dark,
  });

  /// Seed-based preset: both schemes are generated from [seed].
  factory ThemePreset.fromSeed({
    required String id,
    required String name,
    required String description,
    required String source,
    required Color seed,
    Color? secondary,
    Color? tertiary,
  }) {
    ColorScheme scheme(Brightness b) => ColorScheme.fromSeed(
      seedColor: seed,
      brightness: b,
      secondary: secondary,
      tertiary: tertiary,
    );
    return ThemePreset(
      id: id,
      name: name,
      description: description,
      source: source,
      light: scheme(Brightness.light),
      dark: scheme(Brightness.dark),
    );
  }

  /// Stable key used by scripts and the picker (`snake_case`).
  final String id;
  final String name;
  final String description;

  /// Where the palette comes from, e.g. `vidanta` or `flex_color_scheme`.
  final String source;
  final ColorScheme light;
  final ColorScheme dark;

  ColorScheme schemeFor(Brightness brightness) =>
      brightness == Brightness.light ? light : dark;

  ThemeData themeFor(Brightness brightness) {
    final ColorScheme scheme = schemeFor(brightness);
    return ComponentThemes.build(
      colorScheme: scheme,
      textTheme: AppTypography.textTheme(scheme),
      brightness: brightness,
    );
  }

  ThemeData get lightTheme => themeFor(Brightness.light);
  ThemeData get darkTheme => themeFor(Brightness.dark);

  /// Source for a forkable-style `AppPalette` that reproduces this preset's
  /// brand seeds; paste it over `lib/core/theme/app_palette.dart`.
  ///
  /// Neutral chroma and the success / warning / info seeds are not part of a
  /// preset: they default to the forkable template values, so a project that
  /// changed them passes its own.
  String toPaletteSource({
    double neutralChroma = 6,
    double neutralVariantChroma = 8,
    Color successSeed = const Color(0xFF1E8E3E),
    Color warningSeed = const Color(0xFFE8A838),
    Color infoSeed = const Color(0xFF0B6BCB),
  }) {
    String hex(Color c) =>
        'Color(0x${c.toARGB32().toRadixString(16).toUpperCase().padLeft(8, '0')})';
    return '''
import 'package:flutter/material.dart';

/// Brand and semantic seed colors: preset "$name" ($source).
abstract final class AppPalette {
  static const Color seed = ${hex(light.primary)};
  static const Color secondarySeed = ${hex(light.secondary)};
  static const Color tertiarySeed = ${hex(light.tertiary)};
  static const Color errorSeed = ${hex(light.error)};

  /// Chroma of the neutral / neutral-variant palettes (primary hue).
  static const double neutralChroma = $neutralChroma;
  static const double neutralVariantChroma = $neutralVariantChroma;

  /// Primary role overrides.
  static const Color primaryLight = ${hex(light.primary)};
  static const Color primaryDark = ${hex(dark.primary)};

  /// Semantic seeds, exposed through `SemanticColors`.
  static const Color successSeed = ${hex(successSeed)};
  static const Color warningSeed = ${hex(warningSeed)};
  static const Color infoSeed = ${hex(infoSeed)};
}
''';
  }
}
