import 'chat_config.dart';
import 'chat_panel.dart';
import 'cli_env.dart';
import 'engine.dart';
import 'engine_registry.dart';
import 'process_runner.dart';
import 'runner.dart';

/// The real machine: discovers engines once, spawns one CLI per message.
class SystemChatBackend implements ChatBackend {
  SystemChatBackend(this.config);
  final ChatConfig config;
  Future<EngineRegistry>? _reg;
  CliEnv _env = const CliEnv();

  @override
  Future<List<ChatEngine>> engines() async {
    final r = await (_reg ??= EngineRegistry.fromConfig(config));
    _env = r.env;
    return r.discover();
  }

  @override
  ChatRunner runner() => ProcessChatRunner(_env, config);
}
