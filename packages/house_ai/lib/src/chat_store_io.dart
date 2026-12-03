import 'dart:io';

import 'chat_store.dart';

/// Stores the chat JSON in a file, written through a temp file and rename.
class FileChatStorage implements ChatStorage {
  const FileChatStorage();

  @override
  Future<String?> read(String path) async {
    final f = File(path);
    if (!f.existsSync()) return null;
    return f.readAsString();
  }

  @override
  Future<void> write(String path, String data) async {
    final f = File(path);
    await f.parent.create(recursive: true);
    final tmp = File('$path.tmp');
    await tmp.writeAsString(data);
    await tmp.rename(path);
  }
}

/// `~/.cache/<appName>/chat.json`.
String defaultChatStorePath(String appName) =>
    '${Platform.environment['HOME'] ?? ''}/.cache/$appName/chat.json';

/// A [ChatStore] backed by a file; [path] defaults to [defaultChatStorePath].
ChatStore fileChatStore(String appName, {String? path}) => ChatStore(
  path ?? defaultChatStorePath(appName),
  storage: const FileChatStorage(),
);
