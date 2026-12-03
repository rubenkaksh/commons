import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:house_ai/house_ai.dart';
import 'package:house_ai/house_ai_io.dart';

void main() {
  test('store round-trips threads, session per engine, last pick', () async {
    final dir = Directory.systemTemp.createTempSync('chat');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = '${dir.path}/sub/chat.json';
    final s = fileChatStore('x', path: path)..lastEngine = 'opencode-hunter';
    s.thread('pm:T1')
      ..messages.add(ChatMsg(MsgRole.owner, 'q'))
      ..messages.add(ChatMsg(MsgRole.tool, 'read X', tool: 'read'))
      ..sessionId = 'ses1'
      ..sessionEngine = 'opencode-hunter';
    await s.save();
    final t = fileChatStore('x', path: path);
    await t.load();
    expect(t.lastEngine, 'opencode-hunter');
    final th = t.thread('pm:T1');
    expect(th.messages.map((m) => m.text), ['q', 'read X']);
    expect(th.messages[1].tool, 'read');
    expect(th.sessionFor('opencode-hunter'), 'ses1');
    expect(th.sessionFor('claude-haiku'), isNull);
  });

  test('a corrupt file starts fresh', () async {
    final dir = Directory.systemTemp.createTempSync('chat');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = '${dir.path}/chat.json';
    File(path).writeAsStringSync('{not json');
    final s = fileChatStore('x', path: path);
    await s.load();
    expect(s.threads, isEmpty);
  });

  test('without storage the store is memory only and save is a no-op', () async {
    final s = ChatStore('nowhere')..thread('g').messages.add(ChatMsg(MsgRole.owner, 'q'));
    await s.save();
    expect(s.thread('g').messages, hasLength(1));
  });

  test('defaultChatStorePath puts the app name in the path', () {
    expect(defaultChatStorePath('house'), endsWith('/.cache/house/chat.json'));
  });
}
