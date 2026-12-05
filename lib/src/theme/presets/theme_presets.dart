import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:flutter/material.dart';
import 'package:material_ui/material_ui.dart' as mu;

import 'theme_preset.dart';

/// Catalog of selectable themes: the palettes already used across the
/// workspace plus curated open-source sets from `flex_color_scheme`.
abstract final class ThemePresets {
  static final List<ThemePreset> all = List<ThemePreset>.unmodifiable(
    <ThemePreset>[..._workspace, ..._flex],
  );

  static ThemePreset? byId(String id) {
    for (final ThemePreset p in all) {
      if (p.id == id) return p;
    }
    return null;
  }

  static final List<ThemePreset> _workspace = <ThemePreset>[
    ThemePreset.fromSeed(
      id: 'forkable_teal',
      name: 'Forkable Teal',
      description:
          'Deep teal with green and amber accents. The template default.',
      source: 'forkable',
      seed: const Color(0xFF1A5F7A),
      secondary: const Color(0xFF57A773),
      tertiary: const Color(0xFFE8A838),
    ),
    ThemePreset.fromSeed(
      id: 'khelam_green',
      name: 'Khelam Green',
      description: 'Clean sports green on near-white surfaces.',
      source: 'khelam',
      seed: const Color(0xFF097339),
    ),
    ThemePreset.fromSeed(
      id: 'vidanta_crimson',
      name: 'Vidanta Crimson',
      description: 'Bold crimson seed; looks best in dark mode.',
      source: 'vidanta',
      seed: const Color(0xFFD8322B),
    ),
    ThemePreset.fromSeed(
      id: 'vakund_forest',
      name: 'Vakund Forest',
      description: 'Forest green Material 3 seed.',
      source: 'vakund',
      seed: const Color(0xFF2E7D32),
    ),
    ThemePreset.fromSeed(
      id: 'tune_mentor_sunrise',
      name: 'Tune Mentor Sunrise',
      description: 'Warm orange with teal and grape accents.',
      source: 'librosa-service',
      seed: const Color(0xFFE8590C),
      secondary: const Color(0xFF0F9488),
      tertiary: const Color(0xFF7C3AED),
    ),
  ];

  /// flex_color_scheme 9 builds on `material_ui`, whose [mu.ColorScheme] is a
  /// distinct type from the framework one, so copy the slots across.
  static ColorScheme _fromMu(mu.ColorScheme c) => ColorScheme(
    brightness: c.brightness,
    primary: c.primary,
    onPrimary: c.onPrimary,
    primaryContainer: c.primaryContainer,
    onPrimaryContainer: c.onPrimaryContainer,
    secondary: c.secondary,
    onSecondary: c.onSecondary,
    secondaryContainer: c.secondaryContainer,
    onSecondaryContainer: c.onSecondaryContainer,
    tertiary: c.tertiary,
    onTertiary: c.onTertiary,
    tertiaryContainer: c.tertiaryContainer,
    onTertiaryContainer: c.onTertiaryContainer,
    error: c.error,
    onError: c.onError,
    errorContainer: c.errorContainer,
    onErrorContainer: c.onErrorContainer,
    surface: c.surface,
    onSurface: c.onSurface,
    onSurfaceVariant: c.onSurfaceVariant,
    outline: c.outline,
    outlineVariant: c.outlineVariant,
    shadow: c.shadow,
    scrim: c.scrim,
    inverseSurface: c.inverseSurface,
    onInverseSurface: c.onInverseSurface,
    inversePrimary: c.inversePrimary,
    surfaceTint: c.surfaceTint,
    surfaceDim: c.surfaceDim,
    surfaceBright: c.surfaceBright,
    surfaceContainerLowest: c.surfaceContainerLowest,
    surfaceContainerLow: c.surfaceContainerLow,
    surfaceContainer: c.surfaceContainer,
    surfaceContainerHigh: c.surfaceContainerHigh,
    surfaceContainerHighest: c.surfaceContainerHighest,
  );

  static ThemePreset _flexPreset(FlexScheme scheme, String name, String blurb) {
    return ThemePreset(
      id: scheme.name.replaceAllMapped(
        RegExp('[A-Z]'),
        (Match m) => '_${m[0]!.toLowerCase()}',
      ),
      name: name,
      description: blurb,
      source: 'flex_color_scheme',
      light: _fromMu(
        FlexThemeData.light(scheme: scheme, useMaterial3: true).colorScheme,
      ),
      dark: _fromMu(
        FlexThemeData.dark(scheme: scheme, useMaterial3: true).colorScheme,
      ),
    );
  }

  static final List<ThemePreset> _flex = <ThemePreset>[
    _flexPreset(FlexScheme.shadZinc, 'Shadcn Zinc', 'Neutral monochrome.'),
    _flexPreset(FlexScheme.shadBlue, 'Shadcn Blue', 'Crisp product blue.'),
    _flexPreset(FlexScheme.shadGreen, 'Shadcn Green', 'Calm modern green.'),
    _flexPreset(FlexScheme.shadRose, 'Shadcn Rose', 'Soft rose.'),
    _flexPreset(FlexScheme.shadViolet, 'Shadcn Violet', 'Vivid violet.'),
    _flexPreset(FlexScheme.shadOrange, 'Shadcn Orange', 'Warm orange.'),
    _flexPreset(FlexScheme.indigo, 'Indigo', 'Classic indigo and blue-grey.'),
    _flexPreset(FlexScheme.deepBlue, 'Deep Blue', 'Navy with sky accents.'),
    _flexPreset(FlexScheme.jungle, 'Jungle', 'Deep green with gold.'),
    _flexPreset(FlexScheme.mandyRed, 'Mandy Red', 'Muted brick red.'),
    _flexPreset(FlexScheme.sakura, 'Sakura', 'Cherry-blossom pink.'),
    _flexPreset(FlexScheme.espresso, 'Espresso', 'Coffee browns.'),
    _flexPreset(FlexScheme.aquaBlue, 'Aqua Blue', 'Fresh aqua and teal.'),
    _flexPreset(FlexScheme.gold, 'Gold', 'Rich gold and amber.'),
  ];
}
