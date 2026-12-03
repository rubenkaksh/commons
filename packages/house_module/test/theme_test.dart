import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_module/theme.dart';

void main() {
  final custom = ModuleTheme.light.copyWith(
    brightness: Brightness.dark,
    accent: const Color(0xFF123456),
    background: const Color(0xFF010203),
    surface: const Color(0xFF111213),
    line: const Color(0xFF212223),
    textPrimary: const Color(0xFFF1F2F3),
    textSecondary: const Color(0xFFA1A2A3),
    error: const Color(0xFFFF0000),
    focus: const Color(0xFF00FF00),
    radius: 3,
    fontSans: 'HouseSans',
    fontSerif: 'HouseSerif',
  );

  test('a custom ModuleTheme changes primary, background and neutrals', () {
    final t = custom.toThemeData();
    expect(t.brightness, Brightness.dark);
    expect(t.colorScheme.primary, custom.accent);
    expect(t.colorScheme.onPrimary, Colors.white);
    expect(t.scaffoldBackgroundColor, custom.background);
    expect(t.colorScheme.surface, custom.surface);
    expect(t.colorScheme.surfaceContainerHigh, custom.surface);
    expect(t.colorScheme.outline, custom.line);
    expect(t.dividerColor, custom.line);
    expect(t.colorScheme.onSurface, custom.textPrimary);
    expect(t.colorScheme.error, custom.error);
    expect(
      t.primaryColor,
      isNot(ModuleTheme.light.toThemeData().primaryColor),
    );
  });

  test('type and radius follow the tokens', () {
    final t = custom.toThemeData();
    expect(t.textTheme.bodyMedium?.fontFamily, 'HouseSans');
    expect(t.textTheme.bodyMedium?.color, custom.textPrimary);
    expect(t.textTheme.bodySmall?.color, custom.textSecondary);
    expect(t.textTheme.headlineSmall?.fontFamily, 'HouseSerif');
    expect(
      (t.cardTheme.shape! as RoundedRectangleBorder).borderRadius,
      BorderRadius.circular(3),
    );
    expect(
      t.inputDecorationTheme.focusedBorder?.borderSide.color,
      custom.focus,
    );
  });

  test('text on a light accent is dark', () {
    expect(
      custom.copyWith(accent: const Color(0xFFFFEE88)).onAccent,
      Colors.black,
    );
  });

  testWidgets('a pane wrapped in the theme paints it', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Theme(
          data: custom.toThemeData(),
          child: const Scaffold(body: TextField()),
        ),
      ),
    );
    final material = tester.widget<Material>(
      find
          .descendant(of: find.byType(Scaffold), matching: find.byType(Material))
          .first,
    );
    expect(material.color, custom.background);
  });
}
