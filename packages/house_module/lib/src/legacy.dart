/// Legacy import (design 4.2): copy a standalone app's data into a module.
///
/// This package has no `dart:io`: House implements [LegacyData] (what is read)
/// and [ModuleFiles] (the module's data dir); [LegacyImporter] holds the rules.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'key_value_store.dart';
import 'module_host.dart';
import 'types.dart';

/// A [LegacySource] that can be read. It has no way to write: import copies,
/// never moves. Paths are relative and `/`-separated.
abstract interface class LegacyData implements LegacySource {
  Future<List<String>> listFiles();
  Future<Uint8List> readFile(String path);

  /// Preferences of the standalone app: strings, ints, bools or JSON values.
  Future<Map<String, Object>> readValues();
}

/// Store flavor: the data is whatever the owner picks in a native dialog. The
/// dialog opens on first read; a cancelled pick fails the import and the next
/// attempt asks again.
class PickerLegacySource implements LegacyData {
  PickerLegacySource(this._pick);

  final Future<LegacyData?> Function() _pick;
  LegacyData? _picked;

  @override
  String get description => _picked?.description ?? 'picker';

  Future<LegacyData> _data() async {
    final data = _picked ??= await _pick();
    if (data == null) throw const LegacyImportException('No export was chosen');
    return data;
  }

  @override
  Future<List<String>> listFiles() async => (await _data()).listFiles();

  @override
  Future<Uint8List> readFile(String path) async => (await _data()).readFile(path);

  @override
  Future<Map<String, Object>> readValues() async => (await _data()).readValues();
}

/// Files under one module's `dataDir`. Paths are relative and `/`-separated.
abstract interface class ModuleFiles {
  /// Every file, recursively.
  Future<List<String>> list();

  /// Null when there is no such file.
  Future<Uint8List?> read(String path);

  /// Creates parent directories. Should be atomic (temp file, then rename).
  Future<void> write(String path, List<int> bytes);
  Future<void> delete(String path);
}

/// A [ModuleStorage] that also offers file access. House's storage implements
/// this; it is separate so older hosts keep compiling.
abstract interface class FileModuleStorage implements ModuleStorage {
  ModuleFiles get files;
}

class LegacyImportException implements Exception {
  const LegacyImportException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// What a custom step found: items in the source, and how many of those are
/// confirmed present at the destination. They must be equal.
typedef LegacyCount = ({int source, int verified});

/// Module-specific import (e.g. database rows). Must be safe to run twice and
/// must not overwrite newer module data.
typedef LegacyStep = Future<LegacyCount> Function(LegacyData data);

/// Runs one module's import under the never-lose rules: copy only, snapshot
/// first, verify before writing the marker, run once unless asked again.
class LegacyImporter {
  LegacyImporter({required this.kv, required this.files, DateTime Function()? now})
    : _now = now ?? DateTime.now;

  static const markerPath = '.legacy-import.json';
  static const backupPrefix = '.backup-';

  final KeyValueStore kv;
  final ModuleFiles files;
  final DateTime Function() _now;

  /// The report of the import that wrote the marker, or null if none did.
  Future<LegacyImportReport?> previous() async {
    final bytes = await files.read(markerPath);
    if (bytes == null) return null;
    try {
      final j = jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;
      return LegacyImportReport(
        source: j['source']! as String,
        counts: (j['counts']! as Map).cast<String, int>(),
        alreadyImported: true,
      );
    } catch (_) {
      // Unreadable marker: importing again is safe, nothing gets overwritten.
      return null;
    }
  }

  /// Never throws: a failure comes back as a report with [LegacyImportReport.error]
  /// and leaves no marker.
  ///
  /// [fileTarget] and [keyTarget] map a source path or key to its destination,
  /// or null to leave it out; without them everything is copied under the same
  /// name. Existing files and keys are kept as they are. [again] ignores an
  /// earlier marker.
  ///
  /// Counts: `files` and `keys` are source items present at the destination,
  /// `filesKept` and `keysKept` the ones that already existed there, `bytes`
  /// the bytes copied, plus one entry per step name.
  Future<LegacyImportReport> run(
    LegacySource source, {
    String? Function(String path)? fileTarget,
    String? Function(String key)? keyTarget,
    Map<String, LegacyStep> steps = const {},
    bool again = false,
  }) async {
    final counts = <String, int>{};
    try {
      if (!again) {
        final done = await previous();
        if (done != null) return done;
      }
      if (source is! LegacyData) {
        throw const LegacyImportException('This source cannot be read');
      }

      final copies = <String, String>{};
      for (final from in await source.listFiles()) {
        final to = fileTarget == null ? from : fileTarget(from);
        if (to == null || _isOwn(to)) continue;
        _checkPath(from);
        _checkPath(to);
        if (copies.containsKey(to)) {
          throw LegacyImportException('Two source files map to $to');
        }
        copies[to] = from;
      }
      final values = <String, Object>{};
      for (final e in (await source.readValues()).entries) {
        final to = keyTarget == null ? e.key : keyTarget(e.key);
        if (to != null) values[to] = e.value;
      }
      if (copies.isEmpty && values.isEmpty && steps.isEmpty) {
        throw LegacyImportException(
          'Nothing to import found in ${source.description}',
        );
      }

      await files.delete(markerPath);
      await _snapshot();
      await _copyFiles(source, copies, counts);
      await _copyValues(values, counts);
      var found = copies.length + values.length;
      for (final step in steps.entries) {
        final c = await step.value(source);
        if (c.source != c.verified) {
          throw LegacyImportException(
            '${step.key}: ${c.source} in the source, ${c.verified} imported',
          );
        }
        counts[step.key] = c.verified;
        found += c.source;
      }
      if (found == 0) {
        throw LegacyImportException(
          'Nothing to import found in ${source.description}',
        );
      }

      await files.write(
        markerPath,
        utf8.encode(
          jsonEncode({
            'source': source.description,
            'at': _now().toUtc().toIso8601String(),
            'counts': counts,
          }),
        ),
      );
      return LegacyImportReport(source: source.description, counts: counts);
    } catch (e) {
      return LegacyImportReport(
        source: source.description,
        counts: counts,
        error: '$e',
      );
    }
  }

  /// Copies the current data dir (if it has content) to `.backup-<time>/`.
  Future<void> _snapshot() async {
    final all = await files.list();
    final current = [
      for (final p in all)
        if (!_isOwn(p)) p,
    ];
    if (current.isEmpty) return;
    final stamp = _now().toUtc().toIso8601String().replaceAll(
      RegExp('[:.]'),
      '-',
    );
    var dir = '$backupPrefix$stamp';
    for (var n = 2; all.any((p) => p.startsWith('$dir/')); n++) {
      dir = '$backupPrefix$stamp-$n';
    }
    for (final path in current) {
      final bytes = await files.read(path);
      if (bytes == null) {
        throw LegacyImportException('Snapshot could not read $path');
      }
      await _writeChecked('$dir/$path', bytes);
    }
  }

  Future<void> _copyFiles(
    LegacyData source,
    Map<String, String> copies,
    Map<String, int> counts,
  ) async {
    if (copies.isEmpty) return;
    counts
      ..['files'] = 0
      ..['filesKept'] = 0
      ..['bytes'] = 0;
    final existing = (await files.list()).toSet();
    for (final MapEntry(key: to, value: from) in copies.entries) {
      if (existing.contains(to)) {
        counts['filesKept'] = counts['filesKept']! + 1;
      } else {
        final bytes = await source.readFile(from);
        await _writeChecked(to, bytes);
        counts['bytes'] = counts['bytes']! + bytes.length;
      }
      counts['files'] = counts['files']! + 1;
    }
  }

  /// Writes a new file and reads it back; a bad copy is removed so a retry
  /// does not mistake it for module data.
  Future<void> _writeChecked(String path, Uint8List bytes) async {
    try {
      await files.write(path, bytes);
      final back = await files.read(path);
      if (back == null || !_same(back, bytes)) {
        throw LegacyImportException(
          '$path: copy does not match the source '
          '(${bytes.length} bytes, ${back?.length ?? 0} written)',
        );
      }
    } catch (_) {
      await files.delete(path);
      rethrow;
    }
  }

  Future<void> _copyValues(
    Map<String, Object> values,
    Map<String, int> counts,
  ) async {
    if (values.isEmpty) return;
    counts
      ..['keys'] = 0
      ..['keysKept'] = 0;
    final existing = await kv.keys();
    for (final MapEntry(:key, :value) in values.entries) {
      if (existing.contains(key)) {
        counts['keysKept'] = counts['keysKept']! + 1;
      } else {
        try {
          final Object? back;
          switch (value) {
            case final String v:
              await kv.setString(key, v);
              back = await kv.getString(key);
            case final int v:
              await kv.setInt(key, v);
              back = await kv.getInt(key);
            case final bool v:
              await kv.setBool(key, v);
              back = await kv.getBool(key);
            default:
              await kv.setJson(key, value);
              back = await kv.getJson(key);
          }
          if (jsonEncode(back) != jsonEncode(value)) {
            throw LegacyImportException('Key $key did not read back');
          }
        } catch (_) {
          await kv.remove(key);
          rethrow;
        }
      }
      counts['keys'] = counts['keys']! + 1;
    }
  }
}

/// The importer's own files, never copied from a source or into a snapshot.
bool _isOwn(String path) =>
    path == LegacyImporter.markerPath ||
    path.startsWith(LegacyImporter.backupPrefix);

/// A picked folder is untrusted: nothing may escape the data dir.
void _checkPath(String path) {
  final bad =
      path.contains('\\') ||
      path.split('/').any((s) => s.isEmpty || s == '.' || s == '..');
  if (bad) throw LegacyImportException('Unsafe file path: $path');
}

bool _same(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
