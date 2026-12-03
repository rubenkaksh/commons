import 'dart:io';

import 'chat_config.dart';
import 'cli_env.dart';
import 'engine.dart';

/// `(ok, reason)` for one engine; reason is shown when ok is false.
typedef FlagCheck = Future<(bool, String)> Function(String engine);

/// Lists every engine the picker shows: the Claude tiers, then each
/// opencode agent found in [agentsDir]. Unavailable ones stay listed, disabled.
class EngineRegistry {
  EngineRegistry({
    required this.agentsDir,
    required this.env,
    required this.flagCheck,
  });

  final String agentsDir;
  final CliEnv env;
  final FlagCheck flagCheck;

  /// The real machine: agents from [ChatConfig.agentsDir], the flag script at
  /// [ChatConfig.flagScript], and the binaries resolved through a login shell.
  static Future<EngineRegistry> fromConfig(ChatConfig config) async {
    final flag = config.flagScript;
    return EngineRegistry(
      agentsDir: config.agentsDir,
      env: await resolveCliEnv(),
      flagCheck: (name) async {
        if (!File(flag).existsSync()) return (true, '');
        try {
          final r = await Process.run(flag, ['check', name]);
          final why = '${r.stdout}${r.stderr}'.trim();
          // The flag script only tracks some juniors; an agent it does not
          // know has no off switch or limit, so it stays available.
          if (r.exitCode == 0 || why.contains('unknown engine')) {
            return (true, '');
          }
          return (false, why.isEmpty ? 'flag check failed' : why);
        } catch (e) {
          return (false, 'flag check failed: $e');
        }
      },
    );
  }

  Future<List<ChatEngine>> discover() async {
    final out = <ChatEngine>[
      for (final t in ChatEngine.claudeTiers)
        env.claude == null
            ? ChatEngine.claude(t).disabled('not installed')
            : ChatEngine.claude(t),
    ];
    final names = <String>[];
    final d = Directory(agentsDir);
    if (d.existsSync()) {
      for (final f in d.listSync()) {
        final n = f.uri.pathSegments.last;
        // `scribe.md.bak` and friends end in something other than `.md`.
        if (f is File && n.endsWith('.md')) {
          names.add(n.substring(0, n.length - 3));
        }
      }
    }
    names.sort();
    for (final n in names) {
      final e = ChatEngine.opencode(n);
      if (env.opencode == null) {
        out.add(e.disabled('not installed'));
        continue;
      }
      final (ok, why) = await flagCheck(n);
      out.add(ok ? e : e.disabled(why));
    }
    return out;
  }
}

CliEnv? _cached;

/// Ask a login shell once where `claude` and `opencode` live and what PATH
/// it has; fall back to the usual install spots.
Future<CliEnv> resolveCliEnv() async {
  if (_cached != null) return _cached!;
  String? claude, opencode, path;
  try {
    final r = await Process.run('/bin/zsh', [
      '-lc',
      r'printf "claude=%s\nopencode=%s\nPATH=%s\n" "$(command -v claude)" '
          r'"$(command -v opencode)" "$PATH"',
    ]).timeout(const Duration(seconds: 10));
    for (final l in '${r.stdout}'.split('\n')) {
      final i = l.indexOf('=');
      if (i < 0) continue;
      final v = l.substring(i + 1).trim();
      if (v.isEmpty) continue;
      switch (l.substring(0, i)) {
        case 'claude':
          claude = v;
        case 'opencode':
          opencode = v;
        case 'PATH':
          path = v;
      }
    }
  } catch (_) {}
  final home = Platform.environment['HOME'] ?? '';
  String? first(List<String> ps) =>
      ps.where((p) => File(p).existsSync()).firstOrNull;
  claude ??= first(['$home/.local/bin/claude', '/opt/homebrew/bin/claude']);
  opencode ??= first(['/opt/homebrew/bin/opencode', '$home/.local/bin/opencode']);
  path ??= [
    '$home/bin',
    '$home/.local/bin',
    '/opt/homebrew/bin',
    '/usr/local/bin',
    '/usr/bin',
    '/bin',
  ].join(':');
  return _cached = CliEnv(claude: claude, opencode: opencode, path: path);
}
