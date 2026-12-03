import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:house_ai/house_ai.dart';
import 'package:house_ai/house_ai_io.dart';

void main() {
  late Directory dir;
  setUp(() {
    dir = Directory.systemTemp.createTempSync('agents');
    for (final n in [
      'hunter.md',
      'flash.md',
      'scribe.md',
      'scribe.md.bak',
      'notes.txt',
    ]) {
      File('${dir.path}/$n').writeAsStringSync('x');
    }
  });
  tearDown(() => dir.deleteSync(recursive: true));

  test('lists claude tiers then agents, skips .bak, disables flagged off', () async {
    final checked = <String>[];
    final r = EngineRegistry(
      agentsDir: dir.path,
      env: const CliEnv(claude: '/c', opencode: '/o'),
      flagCheck: (n) async {
        checked.add(n);
        return n == 'flash' ? (false, 'flash: off') : (true, '');
      },
    );
    final es = await r.discover();
    expect(es.map((e) => e.id), [
      'claude-haiku',
      'claude-sonnet',
      'opencode-flash',
      'opencode-hunter',
      'opencode-scribe',
    ]);
    expect(checked, ['flash', 'hunter', 'scribe']);
    final flash = es.firstWhere((e) => e.name == 'flash');
    expect(flash.available, isFalse);
    expect(flash.reason, 'flash: off');
  });

  test('hunter is disabled when flagCheck returns (false, reason)', () async {
    final r = EngineRegistry(
      agentsDir: dir.path,
      env: const CliEnv(claude: '/c', opencode: '/o'),
      flagCheck: (n) async =>
          n == 'hunter' ? (false, 'hunter: limit reached') : (true, ''),
    );
    final es = await r.discover();
    final hunter = es.firstWhere((e) => e.name == 'hunter');
    expect(hunter.available, isFalse);
    expect(hunter.reason, 'hunter: limit reached');
    expect(es.firstWhere((e) => e.name == 'scribe').available, isTrue);
    expect(es.firstWhere((e) => e.id == 'claude-sonnet').available, isTrue);
  });

  test('missing binaries disable the whole group', () async {
    final r = EngineRegistry(
      agentsDir: dir.path,
      env: const CliEnv(),
      flagCheck: (_) async => (true, ''),
    );
    final es = await r.discover();
    expect(es.every((e) => !e.available && e.reason == 'not installed'), isTrue);
  });

  test('a missing agents folder lists only the claude tiers', () async {
    final r = EngineRegistry(
      agentsDir: '${dir.path}/nope',
      env: const CliEnv(claude: '/c', opencode: '/o'),
      flagCheck: (_) async => (true, ''),
    );
    expect((await r.discover()).map((e) => e.id), ['claude-haiku', 'claude-sonnet']);
  });

  test('fromConfig reads agents from the config and uses its flag script', () async {
    final flag = File('${dir.path}/flag')
      ..writeAsStringSync(
        '#!/bin/sh\nif [ "\$2" = hunter ]; then echo "hunter: off"; exit 1; fi\nexit 0\n',
      );
    await Process.run('chmod', ['+x', flag.path]);
    final r = await EngineRegistry.fromConfig(
      ChatConfig(
        workingDirectory: dir.path,
        roleText: 'r',
        agentsDir: dir.path,
        flagScript: flag.path,
      ),
    );
    expect(r.agentsDir, dir.path);
    final (ok, why) = await r.flagCheck('hunter');
    expect(ok, isFalse);
    expect(why, 'hunter: off');
    expect((await r.flagCheck('scribe')).$1, isTrue);
  });

  test('fromConfig treats a missing flag script as all available', () async {
    final r = await EngineRegistry.fromConfig(
      ChatConfig(
        workingDirectory: dir.path,
        roleText: 'r',
        agentsDir: dir.path,
        flagScript: '${dir.path}/no-flag',
      ),
    );
    expect((await r.flagCheck('hunter')).$1, isTrue);
  });
}
