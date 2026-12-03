/// What a tool run returns. [text] reaches the model as untrusted data.
class ApiToolResult {
  const ApiToolResult(this.text, {this.isError = false});
  final String text;
  final bool isError;
}

/// A tool the Claude API may ask for. House maps its built-ins and every
/// module's tools onto this (module tools named `<id>__<tool>`).
class ApiTool {
  const ApiTool({
    required this.name,
    required this.description,
    required this.inputSchema,
    required this.run,
    this.mutating = false,
  });

  /// Must match [namePattern]; the API rejects anything else.
  final String name;
  final String description;

  /// JSON Schema of the arguments. Arguments are checked against `type`,
  /// `properties`, `required`, `enum`, `items` and `additionalProperties`;
  /// keys not listed are rejected unless `additionalProperties` allows them.
  final Map<String, Object?> inputSchema;

  /// A mutating tool runs only after [ApiToolConfirm] returns true.
  final bool mutating;
  final Future<ApiToolResult> Function(Map<String, Object?> args) run;

  static final namePattern = RegExp(r'^[a-zA-Z0-9_-]{1,64}$');
}

/// Asks the owner before a mutating tool runs.
typedef ApiToolConfirm =
    Future<bool> Function(ApiTool tool, Map<String, Object?> args);

/// Null when [value] satisfies [schema], else what is wrong.
String? checkToolArgs(
  Map<String, Object?> schema,
  Object? value, [
  String path = 'arguments',
]) {
  final type = schema['type'];
  final types = type is String
      ? [type]
      : type is List
      ? type.whereType<String>().toList()
      : <String>[];
  if (types.isNotEmpty && !types.any((t) => _isType(t, value))) {
    return '$path must be ${types.join(' or ')}';
  }
  final allowed = schema['enum'];
  if (allowed is List && !allowed.contains(value)) {
    return '$path must be one of ${allowed.join(', ')}';
  }
  if (value is Map) {
    final props = schema['properties'];
    final required = schema['required'];
    if (required is List) {
      for (final k in required) {
        if (!value.containsKey(k)) return '$path.$k is required';
      }
    }
    final extra = schema['additionalProperties'];
    for (final entry in value.entries) {
      final sub = props is Map ? props[entry.key] : null;
      final at = '$path.${entry.key}';
      if (sub is Map) {
        final bad = checkToolArgs(sub.cast<String, Object?>(), entry.value, at);
        if (bad != null) return bad;
      } else if (extra is Map) {
        final bad = checkToolArgs(
          extra.cast<String, Object?>(),
          entry.value,
          at,
        );
        if (bad != null) return bad;
      } else if (extra != true) {
        return '$at is not a known argument';
      }
    }
  }
  final items = schema['items'];
  if (value is List && items is Map) {
    for (var i = 0; i < value.length; i++) {
      final bad = checkToolArgs(
        items.cast<String, Object?>(),
        value[i],
        '$path[$i]',
      );
      if (bad != null) return bad;
    }
  }
  return null;
}

bool _isType(String type, Object? v) => switch (type) {
  'object' => v is Map,
  'array' => v is List,
  'string' => v is String,
  'integer' => v is int || (v is double && v == v.roundToDouble()),
  'number' => v is num,
  'boolean' => v is bool,
  'null' => v == null,
  _ => false,
};
