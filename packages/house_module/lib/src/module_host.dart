import 'package:flutter/foundation.dart';

import 'key_value_store.dart';
import 'module_theme.dart';
import 'types.dart';

/// Keychain-backed store for tokens and API keys, keyed per module.
abstract interface class SecureStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
  Future<void> clear();
}

abstract interface class ModuleStorage {
  /// Keys are stored as `house.<moduleId>.<key>`; `clear()` removes ONLY this
  /// module's keys.
  KeyValueStore get kv;

  /// `<appSupport>/modules/<id>/`: durable user data (never ~/.cache).
  String get dataDir;

  /// Purgeable cache directory.
  String get cacheDir;

  /// Keychain-backed: tokens and API keys.
  SecureStore get secure;
}

abstract interface class HouseAiHooks {
  /// True when House's chat dock is on screen: the module hides its own chat
  /// panel and relies on `tools`.
  bool get hostProvidesChat;

  /// One-line description of what the module is showing now.
  void setScreenContext(String Function() describe);

  /// "Ask HOUSE AI about this" button inside a module.
  Future<void> ask(String prompt);
}

abstract interface class ModuleHost {
  String get moduleId;
  ModuleStorage get storage;

  /// Changes on dark/light and room accent.
  ValueListenable<ModuleTheme> get theme;

  /// False while another room is shown; modules pause watchers and timers.
  ValueListenable<bool> get visible;

  HouseAiHooks get ai;
  HouseLogger get log;

  /// Cross-module navigation.
  Future<void> openLink(ModuleLink link);

  /// The only way out of the sandbox.
  Future<void> openExternal(Uri url);
}
