import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_ai/house_ai.dart';

void main() {
  test('claudeTiers offers haiku and sonnet only (no Opus)', () {
    expect(ChatEngine.claudeTiers, ['haiku', 'sonnet']);
  });

  test('ChatEngine ids and labels', () {
    expect(ChatEngine.claude('haiku').label, 'Claude Haiku');
    expect(ChatEngine.claude('haiku').id, 'claude-haiku');
    expect(ChatEngine.opencode('hunter').id, 'opencode-hunter');
    expect(ChatEngine.defaultId, 'claude-sonnet');
  });

  test('disabled keeps identity and carries the reason', () {
    final e = ChatEngine.opencode('flash').disabled('flash: off');
    expect(e.id, 'opencode-flash');
    expect(e.available, isFalse);
    expect(e.reason, 'flash: off');
  });

  testWidgets('EngineIcon renders for claude, a known junior and an unknown one',
      (tester) async {
    for (final e in [
      ChatEngine.claude('sonnet'),
      ChatEngine.opencode('hunter'),
      ChatEngine.opencode('nobody'),
    ]) {
      await tester.pumpWidget(MaterialApp(home: EngineIcon(e)));
      expect(find.byType(EngineIcon), findsOneWidget);
    }
    expect(find.byIcon(Icons.smart_toy), findsOneWidget);
  });
}
