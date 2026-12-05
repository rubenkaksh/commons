import 'package:commons/commons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  screenPreviewTests();
  test('preset ids are unique and resolvable', () {
    final ids = ThemePresets.all.map((p) => p.id).toList();
    expect(ids.toSet().length, ids.length);
    expect(ThemePresets.byId('khelam_green'), isNotNull);
    expect(ThemePresets.byId('shad_zinc'), isNotNull);
    expect(ThemePresets.byId('nope'), isNull);
  });

  test('every preset builds light and dark themes', () {
    for (final p in ThemePresets.all) {
      expect(p.lightTheme.brightness, Brightness.light, reason: p.id);
      expect(p.darkTheme.brightness, Brightness.dark, reason: p.id);
    }
  });

  test('palette source matches the forkable AppPalette shape', () {
    final preset = ThemePreset(
      id: 'sample',
      name: 'Sample',
      description: 'Fixed colors',
      source: 'test',
      light: const ColorScheme.light(
        primary: Color(0xFF111111),
        secondary: Color(0xFF222222),
        tertiary: Color(0xFF333333),
        error: Color(0xFF444444),
      ),
      dark: const ColorScheme.dark(primary: Color(0xFF555555)),
    );
    expect(preset.toPaletteSource(), '''
import 'package:flutter/material.dart';

/// Brand and semantic seed colors: preset "Sample" (test).
abstract final class AppPalette {
  static const Color seed = Color(0xFF111111);
  static const Color secondarySeed = Color(0xFF222222);
  static const Color tertiarySeed = Color(0xFF333333);
  static const Color errorSeed = Color(0xFF444444);

  /// Chroma of the neutral / neutral-variant palettes (primary hue).
  static const double neutralChroma = 6.0;
  static const double neutralVariantChroma = 8.0;

  /// Primary role overrides.
  static const Color primaryLight = Color(0xFF111111);
  static const Color primaryDark = Color(0xFF555555);

  /// Semantic seeds, exposed through `SemanticColors`.
  static const Color successSeed = Color(0xFF1E8E3E);
  static const Color warningSeed = Color(0xFFE8A838);
  static const Color infoSeed = Color(0xFF0B6BCB);
}
''');
  });

  test('palette source keeps the neutral and semantic values passed in', () {
    final out = ThemePresets.byId('forkable_teal')!.toPaletteSource(
      neutralChroma: 4,
      neutralVariantChroma: 10,
      successSeed: const Color(0xFF010101),
      warningSeed: const Color(0xFF020202),
      infoSeed: const Color(0xFF030303),
    );
    expect(out, contains('double neutralChroma = 4.0;'));
    expect(out, contains('double neutralVariantChroma = 10.0;'));
    expect(out, contains('successSeed = Color(0xFF010101);'));
    expect(out, contains('warningSeed = Color(0xFF020202);'));
    expect(out, contains('infoSeed = Color(0xFF030303);'));
  });

  testWidgets('picker reports taps', (tester) async {
    ThemePreset? picked;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ThemePresetPicker(
            selectedId: null,
            presets: ThemePresets.all.take(2).toList(),
            onSelected: (p) => picked = p,
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('preset_khelam_green')));
    expect(picked?.id, 'khelam_green');
  });
}

void screenPreviewTests() {
  testWidgets('screen preview renders sample home under every preset', (
    tester,
  ) async {
    for (final p in ThemePresets.all) {
      for (final b in Brightness.values) {
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: SizedBox(
                width: 400,
                child: ThemePresetScreenPreview(
                  preset: p,
                  brightness: b,
                  screen: const SampleHomeScreen(),
                ),
              ),
            ),
          ),
        );
        expect(find.text('Getting started'), findsOneWidget, reason: p.id);
        expect(tester.takeException(), isNull, reason: p.id);
      }
    }
  });
}
