import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:house_ai/house_ai.dart';
import 'package:house_ai/house_ai_io.dart';

const _config = ChatConfig(
  workingDirectory: '/tmp',
  roleText: 'You are a test agent.',
  agentsDir: '/nonexistent/agents',
  flagScript: '/nonexistent/flag',
  claudeAllowedTools: ['Read', 'Grep', 'Glob', 'Bash(queue:*)'],
);

// Tests run from this package or, in the pre-commit gate, from the repo root.
File _fixtureFile(String name) {
  const dir = 'test/fixtures/chat';
  final prefix = Directory(dir).existsSync() ? '' : 'packages/house_ai/';
  return File('$prefix$dir/$name');
}

List<ChatEvent> _run(String fixture, List<ChatEvent> Function(String) parse) =>
    _fixtureFile(fixture).readAsLinesSync().expand(parse).toList();

ChatConfig _cfg(String dir) => ChatConfig(
  workingDirectory: dir,
  roleText: 'r',
  agentsDir: dir,
  flagScript: '$dir/flag',
);

void main() {
  group('opencode parser (real hunter fixtures)', () {
    test('plain reply: text and session id', () {
      final ev = _run('opencode_hunter_say_hi.jsonl', parseOpencodeLine);
      expect(ev.whereType<TextEvent>().map((e) => e.text).join(), 'Hi! 👋');
      expect(
        ev.whereType<SessionEvent>().first.id,
        'ses_dcea8a9f2ffepLysZ92Cxz8S7C',
      );
      expect(ev.whereType<ErrorEvent>(), isEmpty);
    });

    test('resumed run: tool lines then text, same session', () {
      final ev = _run('opencode_hunter_tool_resume.jsonl', parseOpencodeLine);
      final tools = ev.whereType<ToolEvent>().toList();
      expect(tools, hasLength(2));
      expect(tools.every((t) => t.tool == 'bash'), isTrue);
      expect(tools.last.summary, startsWith('ran rtk read'));
      expect(ev.whereType<TextEvent>().single.text, contains('# Product'));
      expect(ev.whereType<SessionEvent>().map((e) => e.id).toSet(), {
        'ses_dcea8a9f2ffepLysZ92Cxz8S7C',
      });
    });

    test('error event carries the message', () {
      final ev = parseOpencodeLine(
        '{"type":"error","sessionID":"s1","error":{"name":"APIError",'
        '"data":{"message":"rate limited"}}}',
      );
      expect(ev.whereType<ErrorEvent>().single.message, 'rate limited');
    });

    test('junk lines are ignored', () {
      expect(parseOpencodeLine('not json'), isEmpty);
      expect(parseOpencodeLine('[1,2]'), isEmpty);
    });
  });

  group('claude parser', () {
    test('real auth failure: session id and one error, no reply text', () {
      final ev = _run('claude_auth_error.jsonl', parseClaudeLine);
      expect(
        ev.whereType<SessionEvent>().first.id,
        '386dae04-fd18-47f4-a5be-4077070ad36d',
      );
      expect(ev.whereType<TextEvent>(), isEmpty);
      expect(
        ev.whereType<ErrorEvent>().single.message,
        contains('OAuth session expired'),
      );
    });

    // No successful Claude fixture could be recorded (CLI auth expired), so
    // these lines follow the stream-json shape of the real fixture above.
    test('assistant text and tool_use become events', () {
      final ev = parseClaudeLine(
        '{"type":"assistant","session_id":"x","message":{"model":"claude-haiku",'
        '"content":[{"type":"text","text":"Looking."},'
        '{"type":"tool_use","name":"Read","input":{"file_path":"/a/b/PRODUCT.md"}},'
        '{"type":"tool_use","name":"Bash","input":{"command":"/Users/rubenk/bin/queue show T389"}},'
        '{"type":"tool_use","name":"Grep","input":{"pattern":"keep"}}]}}',
      );
      expect((ev[0] as TextEvent).text, 'Looking.');
      expect((ev[1] as ToolEvent).summary, 'read PRODUCT.md');
      expect((ev[2] as ToolEvent).summary, 'ran queue show T389');
      expect((ev[3] as ToolEvent).tool, 'search');
    });

    test('successful result gives the session id, no error', () {
      final ev = parseClaudeLine(
        '{"type":"result","subtype":"success","is_error":false,'
        '"result":"hi","session_id":"abc"}',
      );
      expect(ev.single, isA<SessionEvent>());
    });
  });

  group('args', () {
    test('claude resumes and keeps the configured read-only tools', () {
      final a = claudeArgs(_config, 'haiku', 'hello', 'sid');
      expect(a.sublist(0, 2), ['-p', 'hello']);
      expect(a, containsAllInOrder(['--resume', 'sid']));
      expect(a, containsAllInOrder(['--model', 'haiku']));
      expect(a, contains('Bash(queue:*)'));
      expect(a, isNot(contains('Edit')));
      expect(
        claudeArgs(_config, 'haiku', 'x', null),
        isNot(contains('--resume')),
      );
    });

    test('opencode sends the role text only on a new session', () {
      expect(
        opencodeArgs(_config, 'hunter', 'hi', null).last,
        startsWith(_config.roleText),
      );
      final r = opencodeArgs(_config, 'hunter', 'hi', 's1');
      expect(r.last, 'hi');
      expect(r, containsAllInOrder(['--session', 's1']));
    });

    test('claudeAllowedTools is applied after --allowedTools', () {
      final a = claudeArgs(_config, 'haiku', 'x', null);
      final i = a.indexOf('--allowedTools');
      expect(a.sublist(i + 1), _config.claudeAllowedTools);
      expect(
        a,
        containsAllInOrder(['--append-system-prompt', _config.roleText]),
      );
    });

    test('a long path to a bin command is shortened in the tool line', () {
      final ev = parseClaudeLine(
        '{"type":"assistant","message":{"model":"m","content":['
        '{"type":"tool_use","name":"Bash","input":{"command":"/Users/someone/bin/queue show T1"}}]}}',
      );
      expect((ev.single as ToolEvent).summary, 'ran queue show T1');
    });
  });

  test('runner: a failed run gives one error with its exit code', () async {
    final dir = Directory.systemTemp.createTempSync('fakecli');
    final fixture = _fixtureFile('claude_auth_error.jsonl').absolute.path;
    final exe = File('${dir.path}/claude')
      ..writeAsStringSync('#!/bin/sh\ncat "$fixture"\necho boom >&2\nexit 1\n');
    await Process.run('chmod', ['+x', exe.path]);
    final ev = await ProcessChatRunner(
      CliEnv(claude: exe.path, path: '/usr/bin:/bin'),
      _cfg(dir.path),
    ).send(ChatEngine.claude('haiku'), 'hi').toList();
    final errs = ev.whereType<ErrorEvent>().toList();
    expect(errs, hasLength(1));
    expect(errs.single.message, contains('OAuth session expired'));
    expect(errs.single.exitCode, 1);
    expect(ev.last, isA<DoneEvent>());
    dir.deleteSync(recursive: true);
  });

  test('runner: no output and non-zero exit shows the stderr tail', () async {
    final dir = Directory.systemTemp.createTempSync('fakecli');
    final exe = File('${dir.path}/opencode')
      ..writeAsStringSync('#!/bin/sh\necho "agent not found" >&2\nexit 2\n');
    await Process.run('chmod', ['+x', exe.path]);
    final ev = await ProcessChatRunner(
      CliEnv(opencode: exe.path, path: '/usr/bin:/bin'),
      _cfg(dir.path),
    ).send(ChatEngine.opencode('hunter'), 'hi').toList();
    final err = ev.whereType<ErrorEvent>().single;
    expect(err.message, 'agent not found');
    expect(err.exitCode, 2);
    dir.deleteSync(recursive: true);
  });
}
