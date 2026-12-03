import 'package:flutter/widgets.dart';

import 'module_host.dart';
import 'types.dart';

/// What a manager exposes from lib/module.dart. House owns the MaterialApp,
/// window, menu, quit and storage root; a module owns everything inside its pane.
abstract interface class HouseModule {
  /// 'products' | 'revenue' | 'ledgerose'; matches [moduleIdPattern].
  /// Storage namespace and rooms.json key. Never renamed.
  String get id;

  String get displayName;

  /// House refuses a module newer than it understands.
  int get contractVersion;

  /// Once, before the first build. Throwing => the room shows Failed(reason).
  Future<void> attach(ModuleHost host);

  /// The module root. MUST NOT create a MaterialApp or call runApp.
  Widget buildRoot(BuildContext context);

  /// Deep link in from HOUSE AI or another module.
  Future<void> handleLink(ModuleLink link);

  /// Tools HOUSE AI may call. Names are prefixed `<id>__` by House.
  List<ModuleTool> get tools;

  /// Optional: copy a standalone app's data into this module.
  Future<LegacyImportReport?> importLegacy(LegacySource source);

  /// Close DB, cancel watchers.
  Future<void> detach();
}
