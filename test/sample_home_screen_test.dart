import 'dart:math' as math;

import 'package:commons/commons.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// WCAG contrast ratio of two opaque colours, from 1 to 21.
double contrast(Color a, Color b) {
  final double la = a.computeLuminance();
  final double lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  /// Lays the sample out on the compact phone it is designed for.
  Future<void> pumpHome(WidgetTester tester, {ThemeData? theme}) async {
    tester.view
      ..physicalSize = ThemePresetScreenPreview.phoneSize
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(theme: theme, home: const SampleHomeScreen()),
    );
    await tester.pumpAndSettle();
  }

  ThemeData presetTheme(String id, Brightness brightness) =>
      ThemePresets.byId(id)!.themeFor(brightness);

  NavigationBar navigationBar(WidgetTester tester) =>
      tester.widget<NavigationBar>(find.byType(NavigationBar));

  testWidgets('is a composed root screen without placeholders', (
    WidgetTester tester,
  ) async {
    await pumpHome(
      tester,
      theme: presetTheme('forkable_teal', Brightness.light),
    );

    expect(tester.takeException(), isNull);
    // A root destination has nothing to go back to.
    expect(find.byType(BackButton), findsNothing);
    expect(find.byIcon(Icons.arrow_back), findsNothing);
    // No debug action row, no letter avatars.
    for (final String debug in <String>['Continue', 'Skip', 'New']) {
      expect(find.text(debug), findsNothing, reason: debug);
    }
    expect(find.byType(CircleAvatar), findsNothing);

    expect(find.text('Getting started'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Start setup'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Not now'), findsOneWidget);
    expect(find.text('Your project'), findsOneWidget);
    expect(find.text('Palette'), findsOneWidget);
    expect(find.byType(NavigationDestination), findsNWidgets(3));
  });

  testWidgets('opens with a large, headline-size title', (
    WidgetTester tester,
  ) async {
    await pumpHome(
      tester,
      theme: presetTheme('forkable_teal', Brightness.light),
    );
    // Theme.of localizes the text geometry (sizes, heights) into the theme.
    final ThemeData theme = Theme.of(
      tester.element(find.byType(SampleHomeScreen)),
    );

    // SliverAppBar.large draws the title twice: hidden in the toolbar and
    // expanded below it. The tallest one is the expanded title.
    final Finder home = find.text('Home');
    final List<Rect> titles = <Rect>[
      for (int i = 0; i < home.evaluate().length; i++)
        tester.getRect(home.at(i)),
    ];
    expect(titles, isNotEmpty);
    // M3 large top app bar: 152dp expanded, title at headline size.
    expect(
      tester
          .renderObject<RenderSliver>(find.byType(SliverAppBar))
          .geometry!
          .paintExtent,
      152,
    );
    final TextStyle headline = theme.textTheme.headlineMedium!;
    expect(
      titles.map((Rect r) => r.height).reduce(math.max),
      closeTo(headline.fontSize! * headline.height!, 0.5),
    );
  });

  testWidgets('switches destinations from the navigation bar', (
    WidgetTester tester,
  ) async {
    await pumpHome(
      tester,
      theme: presetTheme('forkable_teal', Brightness.light),
    );
    expect(navigationBar(tester).selectedIndex, 0);
    expect(navigationBar(tester).animationDuration, isNull);

    await tester.tap(find.text('Explore'));
    await tester.pumpAndSettle();
    expect(navigationBar(tester).selectedIndex, 1);
  });

  testWidgets('does not animate the navigation bar under reduced motion', (
    WidgetTester tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpHome(
      tester,
      theme: presetTheme('forkable_teal', Brightness.dark),
    );
    expect(navigationBar(tester).animationDuration, Duration.zero);
  });

  testWidgets('names the typeface the theme really uses', (
    WidgetTester tester,
  ) async {
    final ThemeData theme = presetTheme('forkable_teal', Brightness.light);
    await pumpHome(tester, theme: theme);
    final String family = theme.textTheme.bodyMedium!.fontFamily!;
    expect(find.text('$family\nMaterial 3'), findsOneWidget);
  });

  for (final String id in <String>[
    'forkable_teal',
    'shad_zinc',
    'vidanta_crimson',
  ]) {
    for (final Brightness brightness in Brightness.values) {
      testWidgets('keeps the hero action visible on its card: '
          '$id ${brightness.name}', (WidgetTester tester) async {
        await pumpHome(tester, theme: presetTheme(id, brightness));
        final Color card = tester
            .widget<Card>(
              find
                  .ancestor(
                    of: find.text('Getting started'),
                    matching: find.byType(Card),
                  )
                  .first,
            )
            .color!;
        final Color action = tester
            .widget<Material>(
              find
                  .descendant(
                    of: find.byType(FilledButton),
                    matching: find.byType(Material),
                  )
                  .first,
            )
            .color!;
        // WCAG 2.1 SC 1.4.11 non-text contrast.
        expect(contrast(action, card), greaterThanOrEqualTo(3));
      });
    }
  }

  for (final String id in <String>[
    'forkable_teal',
    'shad_zinc',
    'vidanta_crimson',
  ]) {
    for (final Brightness brightness in Brightness.values) {
      testWidgets('meets tap target, label and contrast guidelines: '
          '$id ${brightness.name}', (WidgetTester tester) async {
        final SemanticsHandle semantics = tester.ensureSemantics();
        await pumpHome(tester, theme: presetTheme(id, brightness));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        semantics.dispose();
      });
    }
  }
}
