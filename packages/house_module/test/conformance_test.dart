import 'package:flutter_test/flutter_test.dart';
import 'package:house_module/house_module.dart';
import 'package:house_module/testing.dart';

void main() {
  test('contractVersion is 1', () {
    expect(contractVersion, 1);
    expect(FakeModule().contractVersion, 1);
  });

  test('module id pattern', () {
    expect(moduleIdPattern.hasMatch('revenue'), isTrue);
    expect(moduleIdPattern.hasMatch('Revenue'), isFalse);
    expect(moduleIdPattern.hasMatch('a'), isFalse);
  });

  group('namespacing', () {
    test('two namespaces never collide', () async {
      final raw = InMemoryRawStore();
      final a = FakeModuleHost(moduleId: 'revenue', raw: raw).storage.kv;
      final b = FakeModuleHost(moduleId: 'products', raw: raw).storage.kv;
      await a.setString('selected', 'A');
      await b.setString('selected', 'B');
      expect(await a.getString('selected'), 'A');
      expect(await b.getString('selected'), 'B');
      expect(
        raw.data.keys,
        containsAll(['house.revenue.selected', 'house.products.selected']),
      );
    });

    test('prefix-sharing ids do not collide', () async {
      final raw = InMemoryRawStore();
      final a = PrefixedKeyValueStore(raw, 'rev');
      final b = PrefixedKeyValueStore(raw, 'revenue');
      await a.setInt('x', 1);
      await b.setInt('x', 2);
      await a.clear();
      expect(await b.getInt('x'), 2);
    });

    test('clear() on one namespace leaves foreign keys', () async {
      final raw = InMemoryRawStore();
      raw.data['other_app_key'] = 'keep';
      final a = PrefixedKeyValueStore(raw, 'revenue');
      final b = PrefixedKeyValueStore(raw, 'products');
      await a.setString('k', 'v');
      await a.setBool('flag', true);
      await b.setString('k', 'w');
      await a.clear();
      expect(await a.keys(), isEmpty);
      expect(await b.getString('k'), 'w');
      expect(raw.data['other_app_key'], 'keep');
    });

    test('typed values and json round-trip', () async {
      final kv = PrefixedKeyValueStore(InMemoryRawStore(), 'revenue');
      await kv.setInt('n', 7);
      await kv.setBool('b', false);
      await kv.setJson('j', {
        'a': [1, 2],
      });
      expect(await kv.getInt('n'), 7);
      expect(await kv.getBool('b'), false);
      expect(await kv.getJson('j'), {
        'a': [1, 2],
      });
      expect(await kv.getString('n'), isNull);
      await kv.remove('n');
      expect(await kv.getInt('n'), isNull);
    });
  });

  group('FakeModuleHost', () {
    test('attaches a fake module', () async {
      final module = FakeModule(id: 'ledgerose');
      final host = FakeModuleHost(moduleId: module.id);
      await module.attach(host);
      expect(module.attached, isTrue);
      expect(module.host, same(host));
      await module.detach();
      expect(module.detached, isTrue);
    });

    test('attach error propagates for Failed state', () async {
      final module = FakeModule(attachError: StateError('boom'));
      expect(module.attach(FakeModuleHost(moduleId: 'fake')), throwsStateError);
    });

    test('theme and visible are listenable', () {
      final host = FakeModuleHost(moduleId: 'fake');
      var seen = 0;
      host.visible.addListener(() => seen++);
      host.visible.value = false;
      expect(seen, 1);
      host.theme.value = ModuleTheme.light.copyWith(radius: 2);
      expect(host.theme.value.radius, 2);
    });
  });
}
