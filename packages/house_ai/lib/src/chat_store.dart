import 'dart:convert';

/// What a chat is about: the whole workspace ("general") or one item.
class ChatContext {
  const ChatContext({required this.key, required this.label, this.brief});

  /// Thread key: `general` or `project:id`.
  final String key;
  final String label;

  /// Card facts sent with the first message of a new session.
  final String? brief;

  static const general = ChatContext(key: 'general', label: 'General');
}

enum MsgRole { owner, agent, tool, error }

class ChatMsg {
  ChatMsg(this.role, this.text, {this.tool, this.engineId, this.exitCode});
  final MsgRole role;
  String text;

  /// For [MsgRole.tool]: read, bash, search, other.
  final String? tool;
  final String? engineId;
  final int? exitCode;

  Map<String, dynamic> toJson() => {
    'role': role.name,
    'text': text,
    'tool': ?tool,
    'engine': ?engineId,
    'exit': ?exitCode,
  };

  static ChatMsg fromJson(Map<String, dynamic> j) => ChatMsg(
    MsgRole.values.firstWhere(
      (r) => r.name == j['role'],
      orElse: () => MsgRole.agent,
    ),
    '${j['text'] ?? ''}',
    tool: j['tool'] as String?,
    engineId: j['engine'] as String?,
    exitCode: j['exit'] as int?,
  );
}

/// One conversation. A session id belongs to one engine: switching engine in
/// a thread starts a new CLI session but keeps the visible history.
class ChatThread {
  ChatThread(this.key, {List<ChatMsg>? messages, this.sessionId, this.sessionEngine})
    : messages = messages ?? [];
  final String key;
  final List<ChatMsg> messages;
  String? sessionId;
  String? sessionEngine;

  String? sessionFor(String engineId) =>
      sessionEngine == engineId ? sessionId : null;

  Map<String, dynamic> toJson() => {
    'messages': [for (final m in messages) m.toJson()],
    'session_id': ?sessionId,
    'session_engine': ?sessionEngine,
  };

  static ChatThread fromJson(String key, Map<String, dynamic> j) => ChatThread(
    key,
    messages: [
      for (final m in (j['messages'] as List? ?? const []))
        if (m is Map) ChatMsg.fromJson(m.cast<String, dynamic>()),
    ],
    sessionId: j['session_id'] as String?,
    sessionEngine: j['session_engine'] as String?,
  );
}

/// Reads and writes the store's JSON text. Pure Dart so the panel does not
/// pull in `dart:io`; `house_ai_io.dart` supplies [FileChatStorage].
abstract class ChatStorage {
  /// The stored text, or null when nothing is stored at [path].
  Future<String?> read(String path);

  /// Replaces the text at [path] (all-or-nothing).
  Future<void> write(String path, String data);
}

/// Threads, session ids and the last engine pick. Persisted through [storage]
/// at [path]; with no storage it is memory only. No secrets are stored.
class ChatStore {
  ChatStore(this.path, {this.storage});
  final String path;
  final ChatStorage? storage;
  String? lastEngine;
  final Map<String, ChatThread> threads = {};

  ChatThread thread(String key) => threads.putIfAbsent(key, () => ChatThread(key));

  Future<void> load() async {
    try {
      final text = await storage?.read(path);
      if (text == null) return;
      final j = jsonDecode(text);
      if (j is! Map) return;
      lastEngine = j['last_engine'] as String?;
      final ts = j['threads'];
      if (ts is Map) {
        ts.forEach((k, v) {
          if (v is Map) {
            threads['$k'] = ChatThread.fromJson('$k', v.cast<String, dynamic>());
          }
        });
      }
    } catch (_) {
      // A corrupt cache starts fresh rather than blocking the panel.
    }
  }

  Future<void> save() async {
    final s = storage;
    if (s == null) return;
    await s.write(
      path,
      const JsonEncoder.withIndent(' ').convert({
        'last_engine': ?lastEngine,
        'threads': {for (final e in threads.entries) e.key: e.value.toJson()},
      }),
    );
  }
}
