/// Which CLI runs an engine.
enum EngineKind { claude, opencode }

/// One choice in the chat engine picker: a Claude model tier or an opencode
/// agent. [available] false keeps it listed but disabled with [reason].
class ChatEngine {
  const ChatEngine({
    required this.id,
    required this.label,
    required this.kind,
    required this.name,
    this.available = true,
    this.reason,
  });

  /// Stable id stored in chat.json: `claude-haiku`, `opencode-hunter`.
  final String id;
  final String label;
  final EngineKind kind;

  /// The model alias (`haiku`) or the opencode agent name (`hunter`).
  final String name;
  final bool available;
  final String? reason;

  ChatEngine disabled(String why) => ChatEngine(
    id: id,
    label: label,
    kind: kind,
    name: name,
    available: false,
    reason: why,
  );

  static const claudeTiers = ['haiku', 'sonnet']; // Opus removed from the picker (owner 2026-12-01)

  static ChatEngine claude(String tier) => ChatEngine(
    id: 'claude-$tier',
    label: 'Claude ${tier[0].toUpperCase()}${tier.substring(1)}',
    kind: EngineKind.claude,
    name: tier,
  );

  static ChatEngine opencode(String agent) => ChatEngine(
    id: 'opencode-$agent',
    label: agent,
    kind: EngineKind.opencode,
    name: agent,
  );

  static const defaultId = 'claude-sonnet';
}
