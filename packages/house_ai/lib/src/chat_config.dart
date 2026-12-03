/// Everything that differs per app, passed to the registry, runner and panel.
class ChatConfig {
  const ChatConfig({
    required this.workingDirectory,
    required this.roleText,
    required this.agentsDir,
    required this.flagScript,
    this.claudeAllowedTools = defaultClaudeAllowedTools,
  });

  /// Directory the CLI processes run in.
  final String workingDirectory;

  /// Appended to every Claude run; opencode gets it as a preamble on the first
  /// message of a session (its CLI has no system-prompt flag).
  final String roleText;

  /// Folder of opencode agent `*.md` files; one engine per file.
  final String agentsDir;

  /// Path of the `flag` script (`flag check <engine>`); a missing file means
  /// every engine is available.
  final String flagScript;

  /// Passed after `--allowedTools` to every Claude run.
  final List<String> claudeAllowedTools;

  static const defaultClaudeAllowedTools = ['Read', 'Grep', 'Glob'];
}
