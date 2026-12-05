import 'package:commons/commons.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// WCAG 2 contrast ratio of two opaque colours, from 1 to 21.
double contrast(Color a, Color b) {
  final double la = a.computeLuminance() + 0.05;
  final double lb = b.computeLuminance() + 0.05;
  return la > lb ? la / lb : lb / la;
}

void main() {
  for (final ThemePreset p in ThemePresets.all) {
    for (final Brightness b in Brightness.values) {
      final String label = '${p.id} ${b.name}';

      test('text is on-surface coloured: $label', () {
        final ThemeData theme = p.themeFor(b);
        final ColorScheme c = theme.colorScheme;
        final TextTheme t = theme.textTheme;
        for (final TextStyle? style in <TextStyle?>[
          t.bodyMedium,
          t.bodyLarge,
          t.titleLarge,
          t.headlineMedium,
          t.displaySmall,
          t.labelLarge,
        ]) {
          expect(style?.color, c.onSurface, reason: label);
        }
        // WCAG AA body text.
        expect(
          contrast(t.bodyMedium!.color!, c.surface),
          greaterThanOrEqualTo(4.5),
          reason: label,
        );
      });

      test('navigation indicators stand out from their bars: $label', () {
        final ThemeData theme = p.themeFor(b);
        final ColorScheme c = theme.colorScheme;

        final NavigationBarThemeData bar = theme.navigationBarTheme;
        expect(bar.indicatorColor, isNot(bar.backgroundColor), reason: label);
        expect(
          contrast(bar.indicatorColor!, bar.backgroundColor!),
          greaterThanOrEqualTo(1.08),
          reason: label,
        );
        // Selected icon sits on the indicator, so it must read on it. 2.5,
        // not 3: flex shadOrange's own primaryContainer pair is 2.8.
        final Color icon = bar.iconTheme!
            .resolve(<WidgetState>{WidgetState.selected})!
            .color!;
        expect(
          contrast(icon, bar.indicatorColor!),
          greaterThanOrEqualTo(2.5),
          reason: label,
        );

        final NavigationRailThemeData rail = theme.navigationRailTheme;
        expect(
          contrast(rail.indicatorColor!, rail.backgroundColor!),
          greaterThanOrEqualTo(1.08),
          reason: label,
        );
        final NavigationDrawerThemeData drawer = theme.navigationDrawerTheme;
        expect(
          contrast(drawer.indicatorColor!, drawer.backgroundColor!),
          greaterThanOrEqualTo(1.08),
          reason: label,
        );
        expect(bar.backgroundColor, c.surfaceContainer, reason: label);
      });

      test('app bar theme leaves the title style to the variant: $label', () {
        // A themed titleTextStyle would also shrink the expanded title of
        // SliverAppBar.medium/large.
        expect(p.themeFor(b).appBarTheme.titleTextStyle, isNull, reason: label);
      });
    }
  }

  testWidgets('regular AppBar title keeps titleLarge in onSurface', (
    WidgetTester tester,
  ) async {
    final ThemeData theme = ThemePresets.byId('shad_zinc')!.lightTheme;
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(appBar: AppBar(title: const Text('Plain'))),
      ),
    );
    final ThemeData resolved = Theme.of(tester.element(find.text('Plain')));
    final RenderParagraph para = tester.renderObject<RenderParagraph>(
      find.text('Plain'),
    );
    final TextStyle style = para.text.style!;
    expect(style.fontSize, resolved.textTheme.titleLarge!.fontSize);
    expect(style.fontWeight, resolved.textTheme.titleLarge!.fontWeight);
    expect(style.color, resolved.colorScheme.onSurface);
  });
}
