import 'package:flutter_test/flutter_test.dart';
import 'package:house_ai/house_ai.dart';

final _haiku = ChatEngine.claude('haiku');
final _sonnet = ChatEngine.claude('sonnet');
final _hunter = ChatEngine.opencode('hunter');
const _router = HouseRouter();

String? _id(String p, List<ChatEngine> av) => _router.route(p, av)?.engine?.id;

void main() {
  final all = [_haiku, _sonnet, _hunter];

  test('explore verb with hunter available -> hunter', () {
    final d = _router.route('list the files', all)!;
    expect(d.engine!.id, 'opencode-hunter');
    expect(d.rule, 'explore-verb');
    expect(d.why, contains('"list"'));
  });

  test('same prompt, hunter missing -> Haiku', () {
    final d = _router.route('list the files', [_haiku, _sonnet])!;
    expect(d.engine!.id, 'claude-haiku');
    expect(d.rule, 'fallback-haiku');
  });

  test('a disabled hunter counts as missing', () {
    expect(
      _id('list the files', [_haiku, _sonnet, _hunter.disabled('off')]),
      'claude-haiku',
    );
  });

  test('hunter and Haiku missing -> Sonnet', () {
    expect(_id('list the files', [_sonnet]), 'claude-sonnet');
  });

  test('"where is T471" -> hunter', () => expect(_id('where is T471', all), 'opencode-hunter'));
  test('"show card T12" -> hunter', () => expect(_id('show card T12', all), 'opencode-hunter'));
  test('"find PRODUCT.md files" -> hunter', () => expect(_id('find PRODUCT.md files', all), 'opencode-hunter'));
  test('"list approved cards" -> hunter', () => expect(_id('list approved cards', all), 'opencode-hunter'));

  test('"list the cards and approve T12" -> Sonnet (rule 2 beats 4)', () {
    expect(_id('list the cards and approve T12', all), 'claude-sonnet');
  });

  test('"listing" and "findings" do not match (whole word)', () {
    expect(_id('listing of findings', all), 'claude-sonnet');
  });

  test('uppercase "LIST cards" matches', () {
    expect(_id('LIST cards', all), 'opencode-hunter');
  });

  test('plain "what should I build next" -> Sonnet', () {
    expect(_id('what should I build next', all), 'claude-sonnet');
  });

  test('281-char prompt with an explore verb -> Sonnet', () {
    final p = 'list ${'x' * 276}';
    expect(p.length, 281);
    expect(_id(p, all), 'claude-sonnet');
    expect(_id('list ${'x' * 275}', all), 'opencode-hunter');
  });

  test('multi-line prompt -> Sonnet', () {
    expect(_id('list the cards\nplease', all), 'claude-sonnet');
  });

  test('"ask opus about this" -> Sonnet, never Opus', () {
    final d = _router.route('ask opus about this', all)!;
    expect(d.engine!.id, 'claude-sonnet');
    expect(d.engine!.name, isNot('opus'));
  });

  test('available without Sonnet -> Haiku', () {
    final d = _router.route('what next', [_haiku, _hunter])!;
    expect(d.engine!.id, 'claude-haiku');
    expect(d.rule, 'fallback-haiku');
  });

  test('available empty -> fallback-none', () {
    final d = _router.route('what next', const [])!;
    expect(d.rule, 'fallback-none');
    expect(d.engine, isNull);
  });

  test('empty or whitespace prompt -> no decision', () {
    expect(_router.route('', all), isNull);
    expect(_router.route('  \n ', all), isNull);
  });

  test('forced(sonnet) is rule forced; route() never returns it', () {
    expect(_router.forced(_sonnet).rule, 'forced');
    expect(_router.forced(_sonnet).engine, _sonnet);
    for (final p in [
      'list the files', 'where is T471', 'show card T12', 'find PRODUCT.md files',
      'list approved cards', 'list the cards and approve T12', 'listing of findings',
      'LIST cards', 'what should I build next', 'list ${'x' * 276}',
      'list the cards\nplease', 'ask opus about this',
    ]) {
      expect(_router.route(p, all)!.rule, isNot('forced'), reason: p);
    }
  });

  test('claudeTiers still contains no Opus', () {
    expect(ChatEngine.claudeTiers, isNot(contains('opus')));
  });
}
