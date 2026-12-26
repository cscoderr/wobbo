import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:wobbo_cli/src/check.dart';
import 'package:wobbo_cli/src/picture.dart';
import 'package:wobbo_cli/src/pose.dart';
import 'package:wobbo_cli/src/preview.dart';
import 'package:wobbo_cli/src/starter.dart';
import 'package:wobbo_cli/wobbo_cli.dart';
import 'package:wobbo_core/wobbo_core.dart';

const _pubspec = '''
name: demo
# mine
dependencies:
  flutter:
    sdk: flutter

flutter:
  uses-material-design: true # keep
''';

/// The colour at one place of a PNG, as RRGGBBAA. Reads only what [Picture] writes.
String _pixel(Uint8List png, int x, int y) {
  final data = ByteData.sublistView(png), width = data.getUint32(16);
  final raw = zlib.decode(png.sublist(41, 41 + data.getUint32(33))), at = y * (width * 4 + 1) + 1 + x * 4;
  return raw.sublist(at, at + 4).map((v) => v.toRadixString(16).padLeft(2, '0')).join();
}

void main() {
  late Directory app;
  late StringBuffer out, err;

  setUp(() {
    app = Directory.systemTemp.createTempSync('wobbo_cli');
    app = Directory(app.resolveSymbolicLinksSync());
    final wobbo = Directory(p.join(app.path, 'packages', 'wobbo', 'assets'))..createSync(recursive: true);
    File(p.join(wobbo.path, 'buddies.sticker')).writeAsStringSync(
      '# Buddies\n\n@dot\nf ff0000 E 150,150 100 100 0\n\n@gauge\npart bar 150,300\ninput charge 0 100 50\n~bar f 00ff00 R 0,0 300 300 0\ntie charge bar tall 0 100\n',
    );
    File(p.join(app.path, '.dart_tool', 'package_config.json'))
      ..createSync(recursive: true)
      ..writeAsStringSync(
        jsonEncode({
          'packages': [
            {'name': 'wobbo', 'rootUri': '../packages/wobbo'},
          ],
        }),
      );
    File(p.join(app.path, 'pubspec.yaml')).writeAsStringSync(_pubspec);
    out = StringBuffer();
    err = StringBuffer();
  });
  tearDown(() => app.deleteSync(recursive: true));

  Future<int> run(String line) => runWobbo(line.split(' '), folder: app.path, out: out, err: err);
  File file(String path) => File(p.join(app.path, path));

  test('new writes a good sticker and lists it, keeping the rest of pubspec.yaml', () async {
    expect(await run('new pip'), 0);
    expect(check(file('assets/pip.sticker').readAsStringSync()).remarks, isEmpty);
    final spec = file('pubspec.yaml').readAsStringSync();
    expect(spec, allOf(contains('- assets/pip.sticker'), contains('# mine'), contains('uses-material-design: true # keep')));
    expect('$out', contains("Stickers.load(['assets/pip.sticker'])"));

    expect(await run('new pop'), 0);
    expect(file('pubspec.yaml').readAsStringSync(), allOf(contains('- assets/pip.sticker'), contains('- assets/pop.sticker')));
  });

  test('new does not replace a file, or take a bad name, unless told to', () async {
    file('assets/pip.sticker')
      ..createSync(recursive: true)
      ..writeAsStringSync('mine');
    expect(await run('new pip'), 1);
    expect(file('assets/pip.sticker').readAsStringSync(), 'mine');
    expect(await run('new pip --force'), 0);
    expect(await run('new Pip'), 64);
    expect(await run('new ../pip'), 64);
  });

  test('a folder that is listed is not listed twice, and other projects are left alone', () async {
    file('pubspec.yaml').writeAsStringSync('$_pubspec  assets:\n    - assets/\n');
    final was = file('pubspec.yaml').readAsStringSync();
    expect(await run('new pip'), 0);
    expect(file('pubspec.yaml').readAsStringSync(), was);
    file('pubspec.yaml').writeAsStringSync('name: plain\n');
    expect(await run('new pop'), 0);
    expect(file('pubspec.yaml').readAsStringSync(), 'name: plain\n');
  });

  test('list and copy know the stickers of this app', () async {
    expect(await run('list'), 0);
    expect('$out', 'buddies: dot, gauge\n');
    expect(await run('copy dot spot'), 0);
    expect(Art.parse(file('assets/spot.sticker').readAsStringSync()).single.name, 'spot');
    expect(await run('copy dott'), 1);
    expect('$err', contains('Did you mean dot?'));
  });

  test('check names every mistake by its line in the file', () async {
    file('a.sticker').writeAsStringSync('# a\n\n@one\nf zzz E 1,1 1 1 0\n\n@two\nf ff0000 E 150,150 9 9 0\non tap dance\n\n@three\nclip E 1,1 1 1 0\n');
    expect(await run('check'), 1);
    expect('$out', allOf(contains('a.sticker:4: error'), contains('a.sticker:8: warning'), contains('a.sticker:11: error'), contains('2 errors, 1 warning')));
    out.clear();
    file('a.sticker').writeAsStringSync('@two\nf ff0000 E 150,150 9 9 0\non tap dance\nstate dance then calm 1\n');
    expect(await run('check a.sticker'), 0);
    expect('$out', '1 sticker in 1 file: all good\n');
    expect(await run('check b.sticker'), 1);
  });

  test('export paints what the file says', () async {
    expect(await run('export dot --size 300 --border 0 -o out/dot.png'), 0);
    final png = file('out/dot.png').readAsBytesSync();
    expect(_pixel(png, 150, 150), 'ff0000ff');
    expect(_pixel(png, 5, 5), '00000000');
    expect(await run('export dot --size 300 --border 0 --background 102030'), 0);
    expect(_pixel(file('dot.png').readAsBytesSync(), 5, 5), '102030ff');
    expect(await run('export dot -o dot.svg'), 0);
    expect(file('dot.svg').readAsStringSync(), startsWith('<svg'));
  });

  test('export follows a number', () async {
    expect(await run('export gauge --size 300 --border 0 --set charge=25'), 0);
    final png = file('gauge.png').readAsBytesSync();
    expect((_pixel(png, 150, 200), _pixel(png, 150, 250)), ('00000000', '00ff00ff'));
    expect(await run('export gauge --set speed=3'), 1);
    expect('$err', contains('It has charge.'));
    expect(await run('export gauge --set charge'), 64);
    expect(await run('export gauge --mood proud'), 1);
    expect(await run('export gauge --size big'), 64);
    expect(await run('export gauge -o gauge.gif'), 64);
  });

  test('sheet draws a sticker with everything in it', () async {
    expect(await run('new pip'), 0);
    expect(await run('sheet assets/pip.sticker'), 0);
    expect('$out', allOf(contains('calm, happy, sad'), contains('its moves')));
    expect(file('pip_sheet.png').lengthSync(), greaterThan(10000));
  });

  test('a pose moves a part round its point, and leaves the drawing alone', () {
    final art = Art.parse('@a\npart arm 100,100\n~arm s ff0000 4 L 100,100 200,100\nmove m 1 arm turn 0 90 0\n').single, was = art.write();
    final end = pose(art, at: .5).art.shapes.single.outline.knots.last;
    expect((end.x.round(), end.y.round()), (100, 200));
    expect(art.write(), was);
  });

  test('see-through colours mix with what is under them', () {
    final p = Picture(10, 10, 0xffffff)..draw('<svg viewBox="0 0 10 10"><path d="M0 0L10 0L10 10L0 10Z" fill="#000000" fill-opacity="0.5"/></svg>', 0, 0, 10, 10);
    expect(_pixel(p.png(), 5, 5), '808080ff');
  });

  test('preview shows a file, follows it, and answers this computer only', () async {
    var text = starter('pip');
    final page = await Preview.start(title: 'pip.sticker', read: () => text, port: 0), client = HttpClient();
    addTearDown(() async {
      client.close(force: true);
      await page.stop();
    });
    Future<HttpClientResponse> get(String path, [String? host]) async {
      final r = await client.getUrl(Uri.parse('${page.address.replaceFirst('localhost', '127.0.0.1')}$path'));
      if (host != null) r.headers.set('host', host);
      return r.close();
    }

    expect(await utf8.decodeStream(await get('/')), contains('preview.js'));
    expect((await utf8.decodeStream(await get('/preview.js'))).length, greaterThan(50000));
    expect((await get('/', 'evil.test')).statusCode, 403);
    expect((await get('/pubspec.yaml')).statusCode, 404);

    final news = StreamIterator(
      (await get('/changes')).transform(utf8.decoder).transform(const LineSplitter()).where((l) => l.startsWith('data: ')).map((l) => jsonDecode(l.substring(6)) as Map),
    );
    await news.moveNext();
    expect(news.current['text'], contains('@pip'));
    text = '@pip\nf nope E 1,1 1 1 0\n';
    do {
      await news.moveNext();
    } while ((news.current['remarks'] as List).isEmpty);
    expect(news.current['remarks'], [startsWith('Line 2: ')]);
  });

  test('new begins with an SVG when it is given one', () async {
    file(
      'pip.svg',
    ).writeAsStringSync('<svg viewBox="0 0 90 90"><g id="arm"><rect width="20" height="60" fill="#f00"/></g><circle cx="60" cy="50" r="30" fill="#0f0"/><text>x</text></svg>');
    expect(await run('new pip --from pip.svg'), 0);
    final art = Art.parse(file('assets/pip.sticker').readAsStringSync()).single;
    expect([art.shapes.length, art.script.parts.single.name], [2, 'arm']);
    expect('$out', allOf(contains('these parts: arm'), contains('Note: texts were left out')));
    expect(await run('new pop --from nothing.svg'), 1);
    file('empty.svg').writeAsStringSync('<svg/>');
    expect(await run('new pop --from empty.svg'), 1);
    expect('$err', contains('no shapes'));
  });

  test('init teaches agents, once, and keeps what somebody changed', () async {
    file('AGENTS.md').writeAsStringSync('# Mine\n');
    expect(await run('init'), 0);
    expect(file('AGENTS.md').readAsStringSync(), allOf(startsWith('# Mine\n\n## Stickers'), contains('.agents/skills/wobbo')));
    final skill = file('.claude/skills/wobbo/SKILL.md').readAsStringSync(), format = file('.agents/skills/wobbo/format.md').readAsStringSync();
    expect(skill, startsWith('---\nname: wobbo\n'));
    expect(format, allOf(contains('swing PART DEGREES'), isNot(contains('Reply with the drawing only'))));
    file('.claude/skills/wobbo/SKILL.md').writeAsStringSync('mine');
    final once = file('AGENTS.md').readAsStringSync();
    expect(await run('init'), 0);
    expect([file('AGENTS.md').readAsStringSync(), file('.claude/skills/wobbo/SKILL.md').readAsStringSync()], [once, 'mine']);
    expect(await run('init --force'), 0);
    expect(file('.claude/skills/wobbo/SKILL.md').readAsStringSync(), skill);
  });

  test('a pose takes along what sits on a part, and wears what was chosen', () async {
    final art = Art.parse(
      '@a\nchoice hat none cap\npart arm 100,100\npart hand 200,100 on arm\n~hand f ff0000 E 200,100 5 5 0\n?hat=cap f 00ff00 E 9,9 1 1 0\nfollow arm 10 0\nmove m 1 arm turn 0 90 0\nbits zzz 10,10 9 asleep\n',
    ).single;
    Outline hand(({Art art, String mood}) p) => p.art.shapes.first.outline;
    expect([hand(pose(art, at: .5)).x.round(), hand(pose(art, at: .5)).y.round()], [100, 200]);
    expect(hand(pose(art, look: (x: 1, y: 0))).x, 210);
    expect(
      [
        pose(art).art.shapes.length,
        pose(art, choices: {'hat': 'cap'}).art.shapes.length,
      ],
      [1, 2],
    );
    expect(pose(art, mood: 'asleep').art.shapes.length, greaterThan(1));
    file('a.sticker').writeAsStringSync(art.write());
    expect(await run('sheet a.sticker'), 0);
    expect('$out', allOf(contains('looking left'), contains('hat: none, cap')));
    expect(await run('export a.sticker --wear hat=cap'), 0);
    expect(await run('export a.sticker --wear hat=crown'), 1);
    expect('$err', contains('hat=none|cap'));
  });

  test('check gives advice about movement', () async {
    file('a.sticker').writeAsStringSync('@a\npart arm 1,1\n~arm f ff0000 E 150,150 9 9 0\nmove wave 2 arm turn 0 10\nshow go dance 1\n');
    expect(await run('check'), 0);
    expect('$out', allOf(contains('a.sticker:4: warning: it ends at 10'), contains('1 warning')));
  });

  test('help, the version and wrong commands', () async {
    expect(await run('--version'), 0);
    expect('$out', 'wobbo ${RegExp(r'version: (\S+)').firstMatch(File('pubspec.yaml').readAsStringSync())![1]}\n');
    expect(await run('help export'), 0);
    expect(await run('dance'), 64);
  });
}
