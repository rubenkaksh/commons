# house_module

The contract between House (the host app) and the manager apps it embeds
(products, revenue, ledgerose). Dart types only, no `dart:io`, no dependencies
except Flutter. `contractVersion` is 1.

- `HouseModule` / `ModuleHost` / `ModuleStorage` / `HouseAiHooks`: the interfaces.
- `PrefixedKeyValueStore`: stores keys as `house.<moduleId>.<key>`; `clear()`
  removes only that module's keys.
- `ModuleTheme`: tokens House pushes to a module through `ModuleHost.theme`.
- `ModuleFailed`: the widget House shows when `attach` throws.
- `package:house_module/testing.dart`: `FakeModuleHost`, `FakeModule`,
  `InMemoryKeyValueStore`, `FakeSecureStore`.

Design: `docs/creators-house/design/house-modules-design.md` (section 2, 4.1, 5.1).
