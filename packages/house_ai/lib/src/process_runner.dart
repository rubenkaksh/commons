import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'chat_config.dart';
import 'cli_env.dart';
import 'engine.dart';
import 'runner.dart';

/// Spawns one CLI process per message (scout option A).
class ProcessChatRunner implements ChatRunner {
  ProcessChatRunner(this.env, this.config);
  final CliEnv env;
  final ChatConfig config;
  Process? _proc;
  bool _stopped = false;

  @override
  Stream<ChatEvent> send(
    ChatEngine engine,
    String text, {
    String? sessionId,
  }) async* {
    _stopped = false;
    final claude = engine.kind == EngineKind.claude;
    final exe = claude ? env.claude : env.opencode;
    if (exe == null) {
      yield ErrorEvent('${claude ? 'claude' : 'opencode'} not installed');
      yield const DoneEvent(127);
      return;
    }
    final args = claude
        ? claudeArgs(config, engine.name, text, sessionId)
        : opencodeArgs(config, engine.name, text, sessionId);
    final parse = claude ? parseClaudeLine : parseOpencodeLine;
    final Process p;
    try {
      p = await Process.start(
        exe,
        args,
        workingDirectory: config.workingDirectory,
        environment: {if (env.path != null) 'PATH': env.path!},
      );
    } on ProcessException catch (e) {
      yield ErrorEvent('could not start $exe: ${e.message}');
      yield const DoneEvent(127);
      return;
    }
    _proc = p;
    // Nothing is sent on stdin; close it so a CLI never waits for input.
    unawaited(p.stdin.close());
    final err = <String>[];
    final errDone = p.stderr
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((l) {
          err.add(l);
          if (err.length > 20) err.removeAt(0);
        })
        .asFuture<void>();
    // Held until exit so one failure shows as one error, with its exit code.
    ErrorEvent? failed;
    await for (final line
        in p.stdout.transform(utf8.decoder).transform(const LineSplitter())) {
      for (final e in parse(line)) {
        if (e is ErrorEvent) {
          failed = e;
        } else {
          yield e;
        }
      }
    }
    final code = await p.exitCode;
    await errDone.catchError((_) {});
    _proc = null;
    if (_stopped) {
      yield DoneEvent(code, stopped: true);
      return;
    }
    if (failed != null) {
      yield ErrorEvent(failed.message, exitCode: code == 0 ? null : code);
    } else if (code != 0) {
      final tail = err.where((l) => l.trim().isNotEmpty).join('\n');
      yield ErrorEvent(
        tail.isEmpty ? 'exited with code $code' : tail,
        exitCode: code,
      );
    }
    yield DoneEvent(code);
  }

  @override
  void stop() {
    _stopped = true;
    _proc?.kill(ProcessSignal.sigterm);
  }
}
