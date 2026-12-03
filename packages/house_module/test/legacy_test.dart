import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:house_module/house_module.dart';
import 'package:house_module/testing.dart';

/// Silently loses the last byte of anything written outside the marker.
class TruncatingFiles extends InMemoryModuleFiles {
  bool broken = true;

  @override
  Future<void> write(String path, List<int> bytes) => super.write(
    path,
    broken && path != LegacyImporter.markerPath
        ? bytes.sublist(0, bytes.length - 1)
        : bytes,
  );
}

class OpaqueSource implements LegacySource {
  @override
  String get description => 'opaque';
}

void main() {
  late FakeModuleStorage storage;
  late InMemoryModuleFiles files;
  var clock = DateTime.utc(2026, 12, 3, 10);

  setUp(() {
    storage = FakeModuleStorage(InMemoryRawStore(), 'products');
    files = storage.files;
    clock = DateTime.utc(2026, 12, 3, 10);
  });

  LegacyImporter importer([ModuleFiles? target]) =>
      LegacyImporter(kv: storage.kv, files: target ?? files, now: () => clock);

  FakeLegacyData source() => FakeLegacyData(
    files: {'chat.json': '{"a":1}', 'products/x.png': 'png'},
    values: {
      'turf': 't1',
      'n': 3,
      'on': true,
      'list': [1, 2],
    },
  );

  String text(String path) => utf8.decode(files.data[path]!);

  test('copy, not move: the source is unchanged and a marker is written', () async {
    final data = source();
    final before = Map.of(data.files);
    final report = await importer().run(data);

    expect(report.error, isNull);
    expect(report.counts, {
      'files': 2,
      'filesKept': 0,
      'bytes': 10,
      'keys': 4,
      'keysKept': 0,
    });
    expect(data.files, before);
    expect(text('chat.json'), '{"a":1}');
    expect(await storage.kv.getString('turf'), 't1');
    expect(await storage.kv.getInt('n'), 3);
    expect(await storage.kv.getBool('on'), true);
    expect(await storage.kv.getJson('list'), [1, 2]);
    final marker = jsonDecode(text(LegacyImporter.markerPath)) as Map;
    expect(marker['source'], '/fake/legacy');
    expect(marker['at'], '2026-12-03T10:00:00.000Z');
    expect(marker['counts']['files'], 2);
  });

  test('a second run does nothing; again keeps newer module data', () async {
    final data = source();
    await importer().run(data);
    files.data['chat.json'] = utf8.encode('newer');
    await storage.kv.setString('turf', 'newer');
    data.files['extra.json'] = 'e';

    final second = await importer().run(data);
    expect(second.alreadyImported, isTrue);
    expect(second.ok, isTrue);
    expect(files.data.containsKey('extra.json'), isFalse);

    clock = clock.add(const Duration(hours: 1));
    final again = await importer().run(data, again: true);
    expect(again.error, isNull);
    expect(again.counts['filesKept'], 2);
    expect(again.counts['keysKept'], 4);
    expect(text('extra.json'), 'e');
    expect(text('chat.json'), 'newer');
    expect(await storage.kv.getString('turf'), 'newer');
    expect(text('.backup-2026-12-03T11-00-00-000Z/chat.json'), 'newer');
  });

  test('existing module data is snapshotted first', () async {
    files.data['db/net.sqlite'] = utf8.encode('old');
    await importer().run(source());
    expect(text('.backup-2026-12-03T10-00-00-000Z/db/net.sqlite'), 'old');

    // Same instant: the earlier backup is neither overwritten nor nested.
    await importer().run(source(), again: true);
    final backups = files.data.keys.where((p) => p.startsWith('.backup-'));
    expect(backups.any((p) => p.startsWith('.backup-2026-12-03T10-00-00-000Z-2/')), isTrue);
    expect(backups.any((p) => p.substring(1).contains('.backup-')), isFalse);
  });

  test('an empty data dir gets no snapshot', () async {
    await importer().run(source());
    expect(files.data.keys.where((p) => p.startsWith('.backup-')), isEmpty);
  });

  test('a copy that does not match leaves no marker and can be retried', () async {
    final broken = TruncatingFiles();
    final report = await importer(broken).run(source());
    expect(report.ok, isFalse);
    expect(report.error, contains('does not match'));
    expect(broken.data, isEmpty);

    broken.broken = false;
    expect((await importer(broken).run(source())).ok, isTrue);
  });

  test('a step count mismatch yields no marker', () async {
    final report = await importer().run(
      FakeLegacyData(),
      steps: {'assets': (_) async => (source: 5, verified: 4)},
    );
    expect(report.error, 'assets: 5 in the source, 4 imported');
    expect(files.data.containsKey(LegacyImporter.markerPath), isFalse);
  });

  test('a matching step is counted', () async {
    final report = await importer().run(
      FakeLegacyData(),
      steps: {'assets': (_) async => (source: 5, verified: 5)},
    );
    expect(report.counts, {'assets': 5});
  });

  test('targets rename and leave out', () async {
    final report = await importer().run(
      source(),
      fileTarget: (p) => p == 'chat.json' ? 'history/chat.json' : null,
      keyTarget: (k) => k == 'turf' ? 'selected_turf_id' : null,
    );
    expect(report.counts['files'], 1);
    expect(files.data.keys, contains('history/chat.json'));
    expect(await storage.kv.keys(), {'selected_turf_id'});
  });

  test('an empty source is an error, not a silent success', () async {
    for (final report in [
      await importer().run(FakeLegacyData()),
      await importer().run(
        FakeLegacyData(),
        steps: {'rows': (_) async => (source: 0, verified: 0)},
      ),
    ]) {
      expect(report.error, contains('Nothing to import'));
    }
    expect(files.data, isEmpty);
  });

  test('paths cannot leave the data dir', () async {
    for (final path in ['../x', '/etc/x', 'a//b', r'a\b']) {
      final report = await importer().run(FakeLegacyData(files: {path: 'x'}));
      expect(report.error, contains('Unsafe file path'), reason: path);
    }
    expect(files.data, isEmpty);
  });

  test('a source cannot plant a marker or a backup', () async {
    await importer().run(
      FakeLegacyData(
        files: {LegacyImporter.markerPath: 'x', '.backup-1/y': 'y', 'ok': 'o'},
      ),
    );
    expect(files.data.keys, unorderedEquals(['ok', LegacyImporter.markerPath]));
    expect(text(LegacyImporter.markerPath), contains('/fake/legacy'));
  });

  test('store flavor: the picker is asked on use, and again after cancel', () async {
    var asked = 0;
    LegacyData? answer;
    final picker = PickerLegacySource(() async {
      asked++;
      return answer;
    });
    final cancelled = await importer().run(picker);
    expect(cancelled.error, 'No export was chosen');
    expect(files.data, isEmpty);

    answer = FakeLegacyData(files: {'a': 'b'}, description: 'x.house-export');
    final done = await importer().run(picker);
    expect(done.source, 'x.house-export');
    expect(asked, 2);

    expect((await importer().run(picker)).alreadyImported, isTrue);
    expect(asked, 2);
  });

  test('read errors and unreadable sources come back as reports', () async {
    expect(
      (await importer().run(OpaqueSource())).error,
      'This source cannot be read',
    );
    final report = await importer().run(_Vanishing());
    expect(report.error, contains('gone'));
    expect(files.data, isEmpty);
  });

  test('a corrupt marker does not block import', () async {
    files.data[LegacyImporter.markerPath] = Uint8List.fromList([0xff]);
    expect(await importer().previous(), isNull);
    expect((await importer().run(source())).ok, isTrue);
  });
}

class _Vanishing extends FakeLegacyData {
  _Vanishing() : super(files: {'a': 'b'});

  @override
  Future<Uint8List> readFile(String path) async => throw StateError('gone');
}
