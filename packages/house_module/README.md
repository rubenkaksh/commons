# house_module

The contract between House (the host app) and the manager apps it embeds
(products, revenue, ledgerose). Dart types only, no `dart:io`, no dependencies
except Flutter. `contractVersion` is 1.

- `HouseModule` / `ModuleHost` / `ModuleStorage` / `HouseAiHooks`: the interfaces.
- `PrefixedKeyValueStore`: stores keys as `house.<moduleId>.<key>`; `clear()`
  removes only that module's keys.
- `ModuleTheme`: tokens House pushes to a module through `ModuleHost.theme`.
- `package:house_module/theme.dart`: `moduleTheme.toThemeData()`, the House
  tokens as a Material `ThemeData`.
- `ModuleFailed`: the widget House shows when `attach` throws.
- `LegacyImporter`: copies a standalone app's data into a module (copy only,
  snapshot first, verified before the `.legacy-import.json` marker, safe to
  re-run). House implements `LegacyData` and `FileModuleStorage`. A module:

  ```dart
  Future<LegacyImportReport?> importLegacy(LegacySource source) async {
    final storage = host.storage as FileModuleStorage;
    return LegacyImporter(kv: storage.kv, files: storage.files).run(source);
  }
  ```
- `MediaRow` / `MediaTile` / `MediaRowHeader` / `MediaTileStrip`: a titled
  sideways row of posters (image or icon, title, subtitle, optional badge,
  top-end and footer slots, tap callback) with an empty state. No app types.
- `package:house_module/testing.dart`: `FakeModuleHost`, `FakeModule`,
  `InMemoryRawStore`, `FakeSecureStore`, `InMemoryModuleFiles`,
  `FakeLegacyData`.

Design: `docs/creators-house/design/house-modules-design.md` (section 2, 4.1, 5.1).
