import 'dart:convert';

/// Async string-keyed store. Values are string, int, bool or JSON.
abstract interface class KeyValueStore {
  Future<String?> getString(String key);
  Future<void> setString(String key, String value);

  Future<int?> getInt(String key);
  Future<void> setInt(String key, int value);

  Future<bool?> getBool(String key);
  Future<void> setBool(String key, bool value);

  /// JSON-encodable value (maps, lists, scalars).
  Future<Object?> getJson(String key);
  Future<void> setJson(String key, Object? value);

  Future<void> remove(String key);

  /// All keys held by this store (unprefixed for a namespaced store).
  Future<Set<String>> keys();

  /// Removes every key of this store. A namespaced store removes only its own.
  Future<void> clear();
}

/// Raw backing store shared by all modules (House implements it over
/// SharedPreferences). Modules never see it; they get a [PrefixedKeyValueStore].
abstract interface class RawKeyValueStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
  Future<Set<String>> allKeys();
}

/// Wraps a [RawKeyValueStore] so keys are stored as `house.<moduleId>.<key>`.
/// `clear()` deletes only keys with this module's prefix.
///
/// Values are stored as a one-letter type tag plus payload (`s:`, `i:`, `b:`,
/// `j:`) so a raw backing store of strings is enough.
class PrefixedKeyValueStore implements KeyValueStore {
  PrefixedKeyValueStore(this._raw, this.moduleId);

  final RawKeyValueStore _raw;
  final String moduleId;

  String get prefix => 'house.$moduleId.';

  String _k(String key) => '$prefix$key';

  Future<String?> _read(String key, String tag) async {
    final v = await _raw.read(_k(key));
    if (v == null || !v.startsWith('$tag:')) return null;
    return v.substring(2);
  }

  @override
  Future<String?> getString(String key) => _read(key, 's');

  @override
  Future<void> setString(String key, String value) =>
      _raw.write(_k(key), 's:$value');

  @override
  Future<int?> getInt(String key) async {
    final v = await _read(key, 'i');
    return v == null ? null : int.tryParse(v);
  }

  @override
  Future<void> setInt(String key, int value) => _raw.write(_k(key), 'i:$value');

  @override
  Future<bool?> getBool(String key) async {
    final v = await _read(key, 'b');
    return v == null ? null : v == 'true';
  }

  @override
  Future<void> setBool(String key, bool value) =>
      _raw.write(_k(key), 'b:$value');

  @override
  Future<Object?> getJson(String key) async {
    final v = await _read(key, 'j');
    return v == null ? null : _decode(v);
  }

  @override
  Future<void> setJson(String key, Object? value) =>
      _raw.write(_k(key), 'j:${_encode(value)}');

  @override
  Future<void> remove(String key) => _raw.delete(_k(key));

  @override
  Future<Set<String>> keys() async => {
    for (final k in await _raw.allKeys())
      if (k.startsWith(prefix)) k.substring(prefix.length),
  };

  @override
  Future<void> clear() async {
    for (final k in await _raw.allKeys()) {
      if (k.startsWith(prefix)) await _raw.delete(k);
    }
  }
}

String _encode(Object? v) => jsonEncode(v);
Object? _decode(String s) => jsonDecode(s);
