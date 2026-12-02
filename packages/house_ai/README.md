# house_ai

Shared HOUSE AI chat engine, router and panel, extracted from `product_manager` so the Creator's House apps use one implementation. `lib/house_ai.dart` is the pure Dart/Flutter barrel (engine model, events, store types, router, palette, panel); `lib/house_ai_io.dart` is the `dart:io` barrel (process runner, engine registry, file-backed store). Consumed by git tag from the commons repo.
