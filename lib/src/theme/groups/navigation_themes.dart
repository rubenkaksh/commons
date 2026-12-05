import 'package:flutter/material.dart';

/// Navigation-related [ThemeData] builders (app bars, navigation bars/rails,
/// drawers, tab bars). Internal to the theme package.
abstract final class NavigationThemes {
  /// Minimum WCAG contrast ratio between a selection indicator and the
  /// surface it sits on for the pill to read as a highlight. Seed-based
  /// schemes give ~1.1 for secondaryContainer; shadcn-style neutrals give
  /// ~1.0 (invisible), so those fall back to primaryContainer.
  static const double minIndicatorContrast = 1.08;

  /// Picks the selection-indicator colour (and the colour of content drawn on
  /// it) for a navigation surface with background [background]: the M3
  /// default secondaryContainer when it stands out, else primaryContainer,
  /// else primary.
  static ({Color indicator, Color onIndicator}) indicatorFor(
    ColorScheme c,
    Color background,
  ) {
    final List<({Color indicator, Color onIndicator})> candidates =
        <({Color indicator, Color onIndicator})>[
      (indicator: c.secondaryContainer, onIndicator: c.onSecondaryContainer),
      (indicator: c.primaryContainer, onIndicator: c.onPrimaryContainer),
      (indicator: c.primary, onIndicator: c.onPrimary),
    ];
    for (final candidate in candidates) {
      if (contrastRatio(candidate.indicator, background) >=
          minIndicatorContrast) {
        return candidate;
      }
    }
    return candidates.last;
  }

  /// WCAG 2 contrast ratio between two opaque colours (1.0 to 21.0).
  static double contrastRatio(Color a, Color b) {
    final double la = a.computeLuminance() + 0.05;
    final double lb = b.computeLuminance() + 0.05;
    return la > lb ? la / lb : lb / la;
  }

  // No titleTextStyle here: AppBarTheme.titleTextStyle also overrides the
  // expanded title of SliverAppBar.medium/large, shrinking it to titleLarge.
  // The M3 defaults already use textTheme.titleLarge in foregroundColor for
  // regular app bars and headline/display sizes for the expanded titles.
  static AppBarTheme appBar({required ColorScheme c, required TextTheme t}) {
    return AppBarTheme(
      elevation: 0,
      scrolledUnderElevation: 3,
      centerTitle: false,
      backgroundColor: c.surface,
      foregroundColor: c.onSurface,
      surfaceTintColor: c.surfaceTint,
      iconTheme: IconThemeData(color: c.onSurfaceVariant),
    );
  }

  static NavigationBarThemeData navigationBar({
    required ColorScheme c,
    required TextTheme t,
  }) {
    final Color background = c.surfaceContainer;
    final ind = indicatorFor(c, background);
    return NavigationBarThemeData(
      elevation: 3,
      height: 80,
      backgroundColor: background,
      indicatorColor: ind.indicator,
      // Labels sit below the indicator, on the bar itself.
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        return t.labelMedium?.copyWith(
          color: states.contains(WidgetState.selected)
            ? c.onSurface
            : c.onSurfaceVariant,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        return IconThemeData(
          color: states.contains(WidgetState.selected)
            ? ind.onIndicator
            : c.onSurfaceVariant,
        );
      }),
    );
  }

  static NavigationRailThemeData navigationRail({
    required ColorScheme c,
    required TextTheme t,
  }) {
    final Color background = c.surface;
    final ind = indicatorFor(c, background);
    return NavigationRailThemeData(
      backgroundColor: background,
      indicatorColor: ind.indicator,
      selectedIconTheme: IconThemeData(color: ind.onIndicator),
      unselectedIconTheme: IconThemeData(color: c.onSurfaceVariant),
      selectedLabelTextStyle: t.labelMedium?.copyWith(color: c.onSurface),
      unselectedLabelTextStyle:
          t.labelMedium?.copyWith(color: c.onSurfaceVariant),
    );
  }

  static NavigationDrawerThemeData navigationDrawer({
    required ColorScheme c,
    required TextTheme t,
  }) {
    final Color background = c.surfaceContainerLow;
    final ind = indicatorFor(c, background);
    return NavigationDrawerThemeData(
      backgroundColor: background,
      indicatorColor: ind.indicator,
      elevation: 1,
      // Drawer labels sit inside the indicator pill.
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        return t.labelLarge?.copyWith(
          color: states.contains(WidgetState.selected)
            ? ind.onIndicator
            : c.onSurface,
        );
      }),
    );
  }

  static BottomNavigationBarThemeData bottomNavigationBar({
    required ColorScheme c,
  }) {
    return BottomNavigationBarThemeData(
      backgroundColor: c.surfaceContainer,
      selectedItemColor: c.onSecondaryContainer,
      unselectedItemColor: c.onSurfaceVariant,
      type: BottomNavigationBarType.fixed,
      elevation: 3,
    );
  }

  static TabBarThemeData tabBar({required ColorScheme c, required TextTheme t}) {
    return TabBarThemeData(
      labelColor: c.primary,
      unselectedLabelColor: c.onSurfaceVariant,
      indicatorColor: c.primary,
      indicatorSize: TabBarIndicatorSize.label,
      labelStyle: t.titleSmall,
      unselectedLabelStyle: t.titleSmall,
      dividerColor: c.outlineVariant,
    );
  }
}
