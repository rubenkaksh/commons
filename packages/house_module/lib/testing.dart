/// Fakes for House and manager tests.
library;

import 'package:flutter/widgets.dart';

import 'house_module.dart';

/// In-memory [RawKeyValueStore]; share one instance between fake hosts to test
/// namespace isolation.
class InMemoryRawStore implements RawKeyValueStore {
  final Map<String, String> data = {};

  @override
  Future<Set<String>> allKeys() async => data.keys.toSet();

  @override
  Future<void> delete(String key) async => data.remove(key);

  @override
  Future<String?> read(String key) async => data[key];

  @override
  Future<void> write(String key, String value) async => data[key] = value;
}

class FakeSecureStore implements SecureStore {
  final Map<String, String> data = {};

  @override
  Future<void> clear() async => data.clear();

  @override
  Future<void> delete(String key) async => data.remove(key);

  @override
  Future<String?> read(String key) async => data[key];

  @override
  Future<void> write(String key, String value) async => data[key] = value;
}

class FakeModuleStorage implements ModuleStorage {
  FakeModuleStorage(RawKeyValueStore raw, String moduleId)
    : kv = PrefixedKeyValueStore(raw, moduleId),
      dataDir = '/fake/modules/$moduleId',
      cacheDir = '/fake/cache/modules/$moduleId';

  @override
  final KeyValueStore kv;
  @override
  final String dataDir;
  @override
  final String cacheDir;
  @override
  final SecureStore secure = FakeSecureStore();
}

class FakeHouseAiHooks implements HouseAiHooks {
  FakeHouseAiHooks({this.hostProvidesChat = false});

  @override
  final bool hostProvidesChat;
  String Function()? screenContext;
  final List<String> asked = [];

  @override
  Future<void> ask(String prompt) async => asked.add(prompt);

  @override
  void setScreenContext(String Function() describe) => screenContext = describe;
}

class FakeHouseLogger implements HouseLogger {
  final List<String> lines = [];

  @override
  void error(String message, [Object? error, StackTrace? stackTrace]) =>
      lines.add('error: $message');

  @override
  void info(String message) => lines.add('info: $message');

  @override
  void warn(String message) => lines.add('warn: $message');
}

class FakeModuleHost implements ModuleHost {
  FakeModuleHost({
    required this.moduleId,
    RawKeyValueStore? raw,
    ModuleTheme theme = ModuleTheme.light,
    bool visible = true,
    bool hostProvidesChat = false,
  }) : storage = FakeModuleStorage(raw ?? InMemoryRawStore(), moduleId),
       theme = ValueNotifier(theme),
       visible = ValueNotifier(visible),
       ai = FakeHouseAiHooks(hostProvidesChat: hostProvidesChat);

  @override
  final String moduleId;
  @override
  final ModuleStorage storage;
  @override
  final ValueNotifier<ModuleTheme> theme;
  @override
  final ValueNotifier<bool> visible;
  @override
  final FakeHouseAiHooks ai;
  @override
  final FakeHouseLogger log = FakeHouseLogger();

  final List<ModuleLink> openedLinks = [];
  final List<Uri> openedExternal = [];

  @override
  Future<void> openLink(ModuleLink link) async => openedLinks.add(link);

  @override
  Future<void> openExternal(Uri url) async => openedExternal.add(url);
}

/// A module that records its lifecycle; set [attachError] to simulate failure.
class FakeModule implements HouseModule {
  FakeModule({
    this.id = 'fake',
    this.displayName = 'Fake',
    this.contractVersion = 1,
    this.attachError,
    this.tools = const [],
  });

  @override
  final String id;
  @override
  final String displayName;
  @override
  final int contractVersion;
  @override
  final List<ModuleTool> tools;

  Object? attachError;
  ModuleHost? host;
  bool attached = false;
  bool detached = false;
  final List<ModuleLink> links = [];

  @override
  Future<void> attach(ModuleHost host) async {
    if (attachError != null) throw attachError!;
    this.host = host;
    attached = true;
  }

  @override
  Widget buildRoot(BuildContext context) => const SizedBox.shrink();

  @override
  Future<void> handleLink(ModuleLink link) async => links.add(link);

  @override
  Future<LegacyImportReport?> importLegacy(LegacySource source) async => null;

  @override
  Future<void> detach() async {
    detached = true;
    attached = false;
  }
}
