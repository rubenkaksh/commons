import 'dart:convert';

import 'chat_config.dart';
import 'engine.dart';

// ---------------------------------------------------------------- events

sealed class ChatEvent {
  const ChatEvent();
}

/// A chunk of the agent's reply.
class TextEvent extends ChatEvent {
  const TextEvent(this.text);
  final String text;
}

/// A tool call, already summarised for a compact line ("ran queue show T389").
class ToolEvent extends ChatEvent {
  const ToolEvent(this.tool, this.summary);

  /// Normalised tool kind: read, bash, search, other.
  final String tool;
  final String summary;
}

/// The CLI's conversation id, used for `--resume` / `--session` next time.
class SessionEvent extends ChatEvent {
  const SessionEvent(this.id);
  final String id;
}

/// The run failed; [message] is what the owner sees.
class ErrorEvent extends ChatEvent {
  const ErrorEvent(this.message, {this.exitCode});
  final String message;
  final int? exitCode;
}

/// The process ended (always the last event).
class DoneEvent extends ChatEvent {
  const DoneEvent(this.exitCode, {this.stopped = false});
  final int exitCode;
  final bool stopped;
}

// ---------------------------------------------------------------- parsers

String _base(String p) => p.split('/').where((s) => s.isNotEmpty).lastOrNull ?? p;

String _clip(String s, [int n = 80]) {
  final one = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  return one.length <= n ? one : '${one.substring(0, n - 1)}…';
}

/// Summarise a tool call from either CLI into one short line.
ToolEvent toolSummary(String name, Map<String, dynamic> input) {
  final n = name.toLowerCase();
  String? s(String k) => input[k] is String ? input[k] as String : null;
  if (n == 'read') {
    final f = s('file_path') ?? s('filePath') ?? s('path') ?? '';
    return ToolEvent('read', 'read ${_base(f)}');
  }
  if (n == 'bash') {
    var cmd = (s('command') ?? '').trim();
    cmd = cmd.replaceFirstMapped(RegExp(r'^/Users/[^ ]*/bin/(\w+)\b'), (m) => m[1]!);
    return ToolEvent('bash', 'ran ${_clip(cmd)}');
  }
  if (n == 'grep' || n == 'glob') {
    return ToolEvent('search', 'searched ${_clip(s('pattern') ?? '')}');
  }
  return ToolEvent('other', 'used $name');
}

/// One line of `claude -p --output-format stream-json --verbose`.
List<ChatEvent> parseClaudeLine(String line) {
  final Map<String, dynamic> j;
  try {
    final d = jsonDecode(line);
    if (d is! Map<String, dynamic>) return const [];
    j = d;
  } catch (_) {
    return const [];
  }
  final out = <ChatEvent>[];
  switch (j['type']) {
    case 'system' when j['subtype'] == 'init':
      if (j['session_id'] is String) out.add(SessionEvent(j['session_id']));
    case 'assistant':
      final m = j['message'];
      // CLI-made messages (auth failures) repeat what `result` reports.
      if (m is! Map || m['model'] == '<synthetic>') break;
      for (final c in (m['content'] as List? ?? const [])) {
        if (c is! Map) continue;
        if (c['type'] == 'text' && c['text'] is String) {
          out.add(TextEvent(c['text']));
        } else if (c['type'] == 'tool_use') {
          out.add(
            toolSummary(
              '${c['name']}',
              (c['input'] as Map?)?.cast<String, dynamic>() ?? const {},
            ),
          );
        }
      }
    case 'result':
      if (j['session_id'] is String) out.add(SessionEvent(j['session_id']));
      if (j['is_error'] == true) {
        out.add(ErrorEvent('${j['result'] ?? j['subtype'] ?? 'error'}'));
      }
  }
  return out;
}

/// One line of `opencode run --format json`.
List<ChatEvent> parseOpencodeLine(String line) {
  final Map<String, dynamic> j;
  try {
    final d = jsonDecode(line);
    if (d is! Map<String, dynamic>) return const [];
    j = d;
  } catch (_) {
    return const [];
  }
  final out = <ChatEvent>[];
  if (j['sessionID'] is String) out.add(SessionEvent(j['sessionID']));
  final part = j['part'];
  switch (j['type']) {
    case 'text' when part is Map && part['text'] is String:
      out.add(TextEvent(part['text']));
    case 'tool_use' when part is Map:
      final state = part['state'];
      final input = state is Map && state['input'] is Map
          ? (state['input'] as Map).cast<String, dynamic>()
          : const <String, dynamic>{};
      out.add(toolSummary('${part['tool']}', input));
    case 'error':
      final e = j['error'];
      String msg = '$e';
      if (e is Map) {
        final data = e['data'];
        msg = data is Map && data['message'] != null
            ? '${data['message']}'
            : '${e['message'] ?? e['name'] ?? e}';
      }
      out.add(ErrorEvent(msg));
  }
  return out;
}

// ---------------------------------------------------------------- args

List<String> claudeArgs(
  ChatConfig config,
  String model,
  String text,
  String? sessionId,
) => [
  '-p',
  text,
  '--output-format',
  'stream-json',
  '--verbose',
  '--model',
  model,
  if (sessionId != null) ...['--resume', sessionId],
  '--append-system-prompt',
  config.roleText,
  '--permission-mode',
  'default',
  '--allowedTools',
  ...config.claudeAllowedTools,
];

List<String> opencodeArgs(
  ChatConfig config,
  String agent,
  String text,
  String? sessionId,
) => [
  'run',
  '--agent',
  agent,
  '--format',
  'json',
  if (sessionId != null) ...['--session', sessionId],
  // `--` so a message starting with "-" is never read as a flag.
  '--',
  sessionId == null ? '${config.roleText}\n\n$text' : text,
];

// ---------------------------------------------------------------- runner

/// Sends one message and streams the reply; [stop] kills the run.
abstract class ChatRunner {
  Stream<ChatEvent> send(ChatEngine engine, String text, {String? sessionId});
  void stop();
}
