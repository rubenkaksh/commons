import 'package:commons/commons.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final ThemePreset teal = ThemePresets.byId('forkable_teal')!;
  final ThemePreset zinc = ThemePresets.byId('shad_zinc')!;
  const Size phone = ThemePresetScreenPreview.phoneSize;

  /// A desktop-sized window, like the picker on the web.
  void desktopWindow(WidgetTester tester) {
    tester.view
      ..physicalSize = const Size(1440, 900)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  /// Hosts [child] the way an app does: inside its own MaterialApp page.
  Widget host(Widget child, {Size? box}) => MaterialApp(
    home: Scaffold(
      body: Center(
        child: SizedBox.fromSize(size: box, child: child),
      ),
    ),
  );

  ThemePresetScreenPreview preview(
    ThemePreset preset, {
    Brightness brightness = Brightness.light,
    String? fontFamily,
  }) => ThemePresetScreenPreview(
    preset: preset,
    brightness: brightness,
    screen: const SampleHomeScreen(),
    fontFamily: fontFamily,
  );

  final Finder screen = find.byType(SampleHomeScreen);

  for (final Size box in <Size>[
    const Size(368, 868),
    const Size(800, 360),
    const Size(200, 160),
    const Size(24, 16),
  ]) {
    testWidgets('scales the phone into a '
        '${box.width.round()}x${box.height.round()} box', (
      WidgetTester tester,
    ) async {
      desktopWindow(tester);
      await tester.pumpWidget(host(preview(teal), box: box));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final Rect area = tester.getRect(find.byType(ThemePresetScreenPreview));
      final Rect shown = tester.getRect(screen);
      expect(area.inflate(0.01).contains(shown.topLeft), isTrue);
      expect(area.inflate(0.01).contains(shown.bottomRight), isTrue);
      // Laid out as a real phone, shown at most at 100%.
      expect(tester.getSize(screen), phone);
      expect(shown.width, lessThanOrEqualTo(phone.width));
    });
  }

  testWidgets('shows the phone at 100% when height is unbounded', (
    WidgetTester tester,
  ) async {
    desktopWindow(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ListView(children: <Widget>[preview(teal)])),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(tester.getRect(screen).size, phone);
    expect(
      find.text('Forkable Teal · Light · 412 × 917 dp · 100%'),
      findsOneWidget,
    );
  });

  testWidgets('captions the preset, the mode and the scale shown', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    desktopWindow(tester);
    await tester.pumpWidget(
      host(
        preview(teal, brightness: Brightness.dark),
        box: const Size(400, 600),
      ),
    );
    await tester.pumpAndSettle();

    final double scale = tester.getRect(screen).width / phone.width;
    expect(scale, lessThan(1));
    final int percent = (scale * 100).round();
    expect(
      find.text('Forkable Teal · Dark · 412 × 917 dp · $percent%'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Forkable Teal, dark mode, phone preview'),
      findsOneWidget,
    );
    // The status bar is decoration, not content.
    expect(find.text('9:30'), findsOneWidget);
    expect(find.bySemanticsLabel('9:30'), findsNothing);
    semantics.dispose();
  });

  testWidgets('gives the screen phone metrics and system bar insets', (
    WidgetTester tester,
  ) async {
    desktopWindow(tester);
    await tester.pumpWidget(
      host(
        preview(teal, brightness: Brightness.dark),
        box: const Size(400, 600),
      ),
    );
    await tester.pumpAndSettle();

    final MediaQueryData media = MediaQuery.of(tester.element(screen));
    const EdgeInsets systemBars = EdgeInsets.only(top: 24, bottom: 24);
    expect(media.size, phone);
    expect(media.padding, systemBars);
    expect(media.viewPadding, systemBars);
    expect(media.platformBrightness, Brightness.dark);

    // The first viewport is composed down to the palette. (The test font is
    // wider than real fonts, so the full fit is checked on real renders.)
    final Rect navigation = tester.getRect(find.byType(NavigationBar));
    final Rect swatch = tester.getRect(
      find
          .ancestor(of: find.text('Primary'), matching: find.byType(Container))
          .first,
    );
    expect(swatch.top, lessThan(navigation.top));
  });

  testWidgets('previews a phone on Android conventions whatever the host', (
    WidgetTester tester,
  ) async {
    desktopWindow(tester);
    await tester.pumpWidget(host(preview(zinc), box: const Size(400, 600)));
    await tester.pumpAndSettle();

    final ThemeData theme = Theme.of(tester.element(screen));
    expect(theme.platform, TargetPlatform.android);
    expect(theme.materialTapTargetSize, MaterialTapTargetSize.padded);
    expect(theme.colorScheme.primary, zinc.schemeFor(Brightness.light).primary);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('applies the font family to text and component themes', (
    WidgetTester tester,
  ) async {
    desktopWindow(tester);
    await tester.pumpWidget(
      host(preview(teal, fontFamily: 'Montserrat'), box: const Size(400, 600)),
    );
    await tester.pumpAndSettle();

    final ThemeData theme = Theme.of(tester.element(screen));
    const Set<WidgetState> enabled = <WidgetState>{};
    expect(theme.textTheme.titleLarge!.fontFamily, 'Montserrat');
    expect(theme.textTheme.bodyMedium!.fontFamily, 'Montserrat');
    // App bar titles take their style from the text theme (no themed
    // titleTextStyle), so the rendered title carries the family.
    for (final Element title in find.text('Home').evaluate()) {
      expect(
        (title.renderObject! as RenderParagraph).text.style!.fontFamily,
        'Montserrat',
      );
    }
    expect(
      theme.filledButtonTheme.style!.textStyle!.resolve(enabled)!.fontFamily,
      'Montserrat',
    );
    expect(
      theme.navigationBarTheme.labelTextStyle!.resolve(enabled)!.fontFamily,
      'Montserrat',
    );
    expect(find.text('Montserrat\nMaterial 3'), findsOneWidget);
  });

  testWidgets('morphs to a new preset and keeps the screen state', (
    WidgetTester tester,
  ) async {
    desktopWindow(tester);
    const Size box = Size(400, 600);
    await tester.pumpWidget(host(preview(teal), box: box));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Explore'));
    await tester.pumpAndSettle();

    await tester.pumpWidget(host(preview(zinc), box: box));
    final Color target = zinc.schemeFor(Brightness.light).primary;
    expect(Theme.of(tester.element(screen)).colorScheme.primary, isNot(target));
    await tester.pumpAndSettle();
    expect(Theme.of(tester.element(screen)).colorScheme.primary, target);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      1,
    );
  });

  testWidgets('switches presets at once under reduced motion', (
    WidgetTester tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    desktopWindow(tester);
    const Size box = Size(400, 600);
    await tester.pumpWidget(host(preview(teal), box: box));
    await tester.pumpAndSettle();
    expect(MediaQuery.disableAnimationsOf(tester.element(screen)), isTrue);

    await tester.pumpWidget(host(preview(zinc), box: box));
    expect(
      Theme.of(tester.element(screen)).colorScheme.primary,
      zinc.schemeFor(Brightness.light).primary,
    );
  });
}
