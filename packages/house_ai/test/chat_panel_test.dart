import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_ai/house_ai.dart';

class _FakeRunner implements ChatRunner {
  final ctrl = StreamController<ChatEvent>();
  final sent = <(String, String, String?)>[];
  bool stopped = false;

  @override
  Stream<ChatEvent> send(ChatEngine e, String text, {String? sessionId}) {
    sent.add((e.id, text, sessionId));
    return ctrl.stream;
  }

  @override
  void stop() {
    if (stopped) return;
    stopped = true;
    ctrl
      ..add(const DoneEvent(143, stopped: true))
      ..close();
  }
}

class _FakeBackend implements ChatBackend {
  _FakeBackend(this.list);
  final List<ChatEngine> list;
  final runners = <_FakeRunner>[];

  @override
  Future<List<ChatEngine>> engines() async => list;

  @override
  ChatRunner runner() => (runners..add(_FakeRunner())).last;
}

final _engines = [
  ChatEngine.claude('haiku'),
  ChatEngine.claude('sonnet'),
  ChatEngine.opencode('hunter'),
  ChatEngine.opencode('flash').disabled('flash: off'),
];

Future<(_FakeBackend, ChatStore)> _pump(
  WidgetTester tester, {
  ChatContext ctx = ChatContext.general,
  String? last,
  void Function(ChatEngine, ChatMsg)? onRetryWith,
  ChatStore? store,
}) async {
  final b = _FakeBackend(_engines);
  final s = store ?? ChatStore('memory');
  if (last != null) s.lastEngine = last;
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 400,
          child: ChatPanel(
            backend: b,
            store: s,
            chatContext: ctx,
            onClose: () {},
            palette: ChatPalette.light,
            emptyTitle: 'Ask about a card or the product',
            onRetryWith: onRetryWith,
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  return (b, s);
}

void main() {
  testWidgets('empty state, default engine Claude Sonnet', (tester) async {
    await _pump(tester);
    expect(find.text('Ask about a card or the product'), findsOneWidget);
    expect(find.text('Claude Sonnet'), findsOneWidget);
    expect(find.byKey(const Key('chat-send')), findsOneWidget);
  });

  testWidgets('streams text, shows tool lines, then resumes the session', (
    tester,
  ) async {
    final (b, s) = await _pump(tester, last: 'claude-haiku');
    await tester.enterText(find.byKey(const Key('chat-input')), 'what next?');
    await tester.tap(find.byKey(const Key('chat-send')));
    await tester.pump();

    final r = b.runners.single;
    expect(r.sent.single, ('claude-haiku', 'what next?', null));
    expect(find.byKey(const Key('chat-streaming')), findsOneWidget);
    expect(find.byKey(const Key('chat-stop')), findsOneWidget);

    r.ctrl
      ..add(const SessionEvent('s-1'))
      ..add(const ToolEvent('bash', 'ran queue show T389'))
      ..add(const TextEvent('T389 is '))
      ..add(const TextEvent('next.'));
    await tester.pump();
    expect(find.text('ran queue show T389'), findsOneWidget);
    expect(find.text('T389 is next.'), findsOneWidget);

    r.ctrl
      ..add(const DoneEvent(0))
      ..close();
    await tester.pump();
    expect(find.byKey(const Key('chat-streaming')), findsNothing);
    expect(s.thread('general').sessionFor('claude-haiku'), 's-1');

    await tester.enterText(find.byKey(const Key('chat-input')), 'and then?');
    await tester.tap(find.byKey(const Key('chat-send')));
    await tester.pump();
    expect(b.runners.last.sent.single, ('claude-haiku', 'and then?', 's-1'));
  });

  testWidgets('card context is sent with the first message only', (
    tester,
  ) async {
    const ctx = ChatContext(
      key: 'pm:T1',
      label: 'pm:T1 title',
      brief: 'Card pm:T1',
    );
    final (b, _) = await _pump(tester, ctx: ctx);
    await tester.enterText(find.byKey(const Key('chat-input')), 'keep it?');
    await tester.tap(find.byKey(const Key('chat-send')));
    await tester.pump();
    expect(b.runners.single.sent.single.$2, 'Card pm:T1\n\nkeep it?');
  });

  testWidgets('error shows stderr tail and exit code, retry re-sends', (
    tester,
  ) async {
    final (b, _) = await _pump(tester);
    await tester.enterText(find.byKey(const Key('chat-input')), 'hi');
    await tester.tap(find.byKey(const Key('chat-send')));
    await tester.pump();
    b.runners.single.ctrl
      ..add(const ErrorEvent('OAuth session expired', exitCode: 1))
      ..add(const DoneEvent(1))
      ..close();
    await tester.pump();
    expect(find.byKey(const Key('chat-error')), findsOneWidget);
    expect(find.text('The run failed (exit 1)'), findsOneWidget);
    expect(find.text('OAuth session expired'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pump();
    expect(b.runners, hasLength(2));
    expect(b.runners.last.sent.single.$2, 'hi');
    expect(find.byKey(const Key('chat-error')), findsNothing);
  });

  testWidgets('stop kills the run and says so', (tester) async {
    final (b, _) = await _pump(tester);
    await tester.enterText(find.byKey(const Key('chat-input')), 'long one');
    await tester.tap(find.byKey(const Key('chat-send')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('chat-stop')));
    await tester.pump();
    expect(b.runners.single.stopped, isTrue);
    expect(find.text('stopped by you'), findsOneWidget);
    expect(find.byKey(const Key('chat-send')), findsOneWidget);
  });

  testWidgets('a disabled engine shows why and blocks sending', (
    tester,
  ) async {
    await _pump(tester, last: 'opencode-flash');
    expect(find.byKey(const Key('engine-unavailable')), findsOneWidget);
    expect(find.textContaining('flash: off'), findsWidgets);
    final send = tester.widget<IconButton>(
      find.byKey(const Key('chat-send')),
    );
    expect(send.onPressed, isNull);
  });

  testWidgets('picker lists every engine with its own icon', (tester) async {
    await _pump(tester);
    await tester.tap(find.byKey(const Key('engine-picker')));
    await tester.pumpAndSettle();
    for (final e in _engines) {
      expect(find.text(e.label), findsWidgets);
    }
    expect(find.byType(EngineIcon), findsAtLeastNWidgets(_engines.length));
  });

  group('engine chip and retry hook', () {
    Future<_FakeBackend> reply(
      WidgetTester tester,
      String engine, {
      void Function(ChatEngine, ChatMsg)? hook,
    }) async {
      final (b, _) = await _pump(tester, last: engine, onRetryWith: hook);
      await tester.enterText(find.byKey(const Key('chat-input')), 'hello');
      await tester.tap(find.byKey(const Key('chat-send')));
      await tester.pump();
      b.runners.single.ctrl
        ..add(const TextEvent('an answer'))
        ..add(const DoneEvent(0))
        ..close();
      await tester.pump();
      return b;
    }

    testWidgets('a Haiku reply shows chip "Haiku" and Retry with Sonnet', (
      tester,
    ) async {
      final calls = <(String, String)>[];
      await reply(tester, 'claude-haiku', hook: (e, m) => calls.add((e.id, m.text)));
      expect(find.text('Haiku'), findsOneWidget);
      expect(find.byType(EngineChip), findsOneWidget);
      await tester.tap(find.byKey(const Key('retry-with-sonnet')));
      await tester.pump();
      expect(calls, [('claude-sonnet', 'an answer')]);
    });

    testWidgets('a Sonnet reply shows its chip but no Retry button', (
      tester,
    ) async {
      await reply(tester, 'claude-sonnet', hook: (_, _) {});
      expect(find.text('Sonnet'), findsOneWidget);
      expect(find.byKey(const Key('retry-with-sonnet')), findsNothing);
    });

    testWidgets('with hooks null no button and no chip render', (tester) async {
      await reply(tester, 'claude-haiku');
      expect(find.text('an answer'), findsOneWidget);
      expect(find.byKey(const Key('retry-with-sonnet')), findsNothing);
      expect(find.text('Retry with Sonnet'), findsNothing);
      expect(find.byType(EngineChip), findsNothing);
    });
  });
}
