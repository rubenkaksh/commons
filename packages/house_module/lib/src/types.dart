/// Contract version this package implements. House refuses a module whose
/// `contractVersion` is greater than this.
const int contractVersion = 1;

/// Valid module ids: `^[a-z][a-z0-9_]{1,23}$`.
final RegExp moduleIdPattern = RegExp(r'^[a-z][a-z0-9_]{1,23}$');

/// A deep link into a module, e.g. `ModuleLink('products', 'card/T471')`.
class ModuleLink {
  const ModuleLink(this.moduleId, this.path);

  final String moduleId;
  final String path;

  @override
  bool operator ==(Object other) =>
      other is ModuleLink && other.moduleId == moduleId && other.path == path;

  @override
  int get hashCode => Object.hash(moduleId, path);

  @override
  String toString() => 'ModuleLink($moduleId, $path)';
}

/// Result of a [ModuleTool] run. Treated as untrusted text by House.
class ToolResult {
  const ToolResult(this.text, {this.isError = false});

  final String text;
  final bool isError;
}

/// A tool HOUSE AI may call. House prefixes [name] with `<moduleId>__`.
class ModuleTool {
  const ModuleTool({
    required this.name,
    required this.description,
    required this.jsonSchema,
    required this.mutating,
    required this.run,
  });

  final String name;
  final String description;

  /// Arguments schema, validated in Dart; unknown keys rejected.
  final Map<String, Object?> jsonSchema;

  /// True => House shows the confirm card; never auto-runs.
  final bool mutating;

  final Future<ToolResult> Function(Map<String, Object?> args) run;
}

/// Where legacy data is read from. `LegacyImporter` needs a `LegacyData`.
abstract interface class LegacySource {
  /// Human-readable origin, e.g. a directory path or `picker`.
  String get description;
}

/// Outcome of [HouseModule.importLegacy].
class LegacyImportReport {
  const LegacyImportReport({
    required this.source,
    required this.counts,
    this.error,
    this.alreadyImported = false,
  });

  final String source;
  final Map<String, int> counts;

  /// Non-null when the import failed; the room shows "Import failed: `error`".
  final String? error;

  /// True when nothing was copied because an earlier import left its marker.
  final bool alreadyImported;

  bool get ok => error == null;
}

/// Logging seam supplied by the host.
abstract interface class HouseLogger {
  void info(String message);
  void warn(String message);
  void error(String message, [Object? error, StackTrace? stackTrace]);
}
