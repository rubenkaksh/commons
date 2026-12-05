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

  test('palette source embeds the preset seed', () {
    final p = ThemePresets.byId('forkable_teal')!;
    expect(p.toPaletteSource(), contains('abstract final class AppPalette'));
    expect(p.toPaletteSource(), contains('static const Color seed = Color(0x'));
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
