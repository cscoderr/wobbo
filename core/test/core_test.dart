import 'dart:io';
import 'dart:math' as m;

import 'package:wobbo_core/wobbo_core.dart';
import 'package:test/test.dart';

Shape shape(String line) => Art.parse('@a\n$line').single.shapes.single;

void main() {
  final files = [
    for (final f in ['characters', 'things', 'people', 'moments', 'buddies', 'status', 'crypto', 'games', 'learning', 'anime', 'fruit', 'festive'])
      File('../assets/$f.sticker').readAsStringSync(),
  ];

  test('writing and reading again changes nothing', () {
    for (final a in files.expand(Art.parse)) {
      final once = a.write();
      expect(Art.parse(once).single.write(), once, reason: a.name);
    }
    const odd = '@a 120 60.5\n?sad d 11223380 3 4 5 C 1,2 3,4! 5,6\nclip R 1,2 3 4 5\nf ffffff B 1,2:0.25 3,4:0.3 5,6:-0.1\nendclip\n?glad eye 1,2 3,4 5 6\n';
    expect(Art.parse(odd).single.write(), odd);
  });

  test('numbers must be real numbers', () {
    for (final bad in ['NaN', 'Infinity', '1,2,3', '']) {
      expect(() => shape('f ff0000 E $bad,1 1 1'), bad == '1,2,3' ? returnsNormally : throwsA(isA<StickerFormatException>()));
    }
    expect(() => Art.parse('@a NaN 3'), throwsA(isA<StickerFormatException>()));
  });

  test('a copy is its own', () {
    final a = Art.parse('@a\nclip E 1,1 1 1\nf ff0000 P 1,1 2,2 3,3\nendclip').single, b = a.copy();
    b.shapes[0].inside[0].outline.knots[0].x = 9;
    expect(a.shapes[0].inside[0].outline.knots[0].x, 1);
  });

  test('moves, sizes, mirrors and turns', () {
    final box = shape('f ff0000 R 10,20 30 40 5')..transform(sx: -1, about: (x: 50, y: 0), dy: 1);
    expect(box.write(), 'f ff0000 R 60,21 30 40 5');
    final eye = shape('eye 110,150 20,25 4 15')..transform(sx: -1, about: (x: 150, y: 0));
    expect(eye.write(), 'eye 190,150 20,25 -4 15');
    final hair = shape('f ff0000 B 0,0:0.1 10,0:0.2 10,10:0.3')..transform(sx: -1);
    expect(hair.write(), 'f ff0000 B -10,10:0.2 -10,0:0.1 0,0:0.3');
    final before = boundsOf([shape('f ff0000 R 100,100 100 50 10')])!, after = boundsOf([shape('f ff0000 R 100,100 100 50 10')..transform(turn: 90, about: (x: 150, y: 125))])!;
    expect((after.w - before.h).abs() + (after.h - before.w).abs(), lessThan(.5));
    expect((shape('f ff0000 E 0,0 10 5 90')..transform(sx: 2)).write(), 'f ff0000 E 0,0 10 10 90');
    expect((shape('f ff0000 E 0,0 10 5 180')..transform(sx: 2)).write(), 'f ff0000 E 0,0 20 5 180');
  });

  test('a hand-drawn loop becomes a few points', () {
    final loop = [for (var i = 0; i < 90; i++) (x: 150 + 80 * m.cos(i / 90 * 2 * m.pi) + i % 3, y: 150 + 60 * m.sin(i / 90 * 2 * m.pi))];
    final o = tidy(loop)!;
    expect(o.kind, 'S');
    expect(o.knots.length, inInclusiveRange(5, 14));
    expect(tidy([(x: 1, y: 1), (x: 2, y: 2)]), null);
    expect(tidy([(x: 0, y: 0), (x: 50, y: 1), (x: 100, y: 0)], open: true)!.knots.length, 2);
  });

  test('the guide shows the real characters', () {
    final all = files.expand(Art.parse).toList();
    for (final a in Art.parse(guideExamples)) {
      expect(a.write(), all.firstWhere((b) => b.name == a.name).write());
      expect(drawingGuide, contains('@${a.name}\n'));
    }
  });

  test('finds the nearest place on a path', () {
    final n = Outline.parse('P 0,0 100,0 100,100').nearest((x: 90, y: 40));
    expect((n.far, n.at, n.after), (10, (x: 100.0, y: 40.0), 1));
    expect(Outline.parse('P 0,0 100,0 100,100').nearest((x: 40, y: 60)).after, 2);
    expect(Outline.parse('C 0,0 50,0 100,0').nearest((x: 100, y: 5)).after, 1);
  });

  test('SVG', () {
    final svg = Art.parse(files[0]).first.toSvg(border: 6);
    expect(svg, startsWith('<svg xmlns'));
    expect(svg, isNot(contains('NaN')));
    expect('<g '.allMatches(svg).length, '</g>'.allMatches(svg).length);
  });

  test('finds the drawing in an answer, whole or half-written', () {
    const goat = '@goat\nf ffffff E 150,150 90 90 0\nclip E 150,150 90 90 0\nf dddddd E 150,230 90 30 0\nendclip\n';
    expect(drawingIn('Here:\r\n```\r\n$goat```\nEnjoy'), goat);
    expect(drawingIn('# no thanks'), '');
    final counts = [for (var i = 0; i <= goat.length; i++) drawingSoFar(goat.substring(0, i))?.all.length];
    expect(counts.nonNulls.toSet(), {0, 1, 2, 3});
    expect(drawingSoFar('@goat\nf white E 1,1 1 1\nf ffffff E 1,1 1 1\n')!.shapes.length, 1);
  });

  group('script', () {
    const bot = '''
@bot
start asleep
part arm 200,140
?happy,wink f ff0000 E 150,150 90 90 0
?!asleep ~arm f 00ff00 E 220,120 20 20 0
eye 120,140 20,24 0 12
eye 180,140 20,24 0 12
move wave 2 arm turn -10 20 -10
move wave 2 arm size 100 110 100
move breathe 3 arm y 0 -4 0
state awake eyes 1.1 0.5 look 0.5,-1 like happy play wave then asleep 4
state calm then calm 3 do grow
on tap asleep awake
on tap calm
on poke awake awake do spin
on shout do flip
on sing happy do hop
''';

    test('comes back as it was written', () => expect(Art.parse(bot).single.write(), bot));

    test('states, faces and shapes', () {
      final a = Art.parse(bot).single, red = a.shapes[0], arm = a.shapes[1];
      expect(a.states, containsAll(['happy', 'wink', 'awake', 'asleep', 'laugh']));
      expect([a.face('awake'), a.face('wink'), a.face('surprised')], ['happy', 'wink', 'calm']);
      expect([red.shows('happy'), red.shows('wink'), red.shows('calm')], [true, true, false]);
      expect([arm.shows('asleep'), arm.shows('calm')], [false, true]);
      expect([a.script.rule('asleep').left, a.script.rule('laugh').left, a.script.rule('awake').right], [0, -1, .5]);
    });

    test('moves play where they belong, and triggers know where they are', () {
      final s = Art.parse(bot).single.script;
      expect(s.playing('awake'), {'wave', 'breathe'});
      expect(s.playing('calm'), {'breathe'});
      expect([s.next('tap', 'asleep'), s.next('tap', 'awake'), s.next('shout', 'calm')], ['awake', 'calm', null]);
      expect([s.answer('shout', 'calm')?.act, s.answer('sing', 'sad')?.act, s.answer('poke', 'awake')?.act, s.answer('poke', 'calm')], [Act.flip, Act.hop, Act.spin, null]);
      expect((s.rule('calm').then, s.rule('calm').act), ('calm', Act.grow));
      final turn = s.moves[0];
      expect([turn.at(0), turn.at(.5), turn.at(1), turn.at(3)], [-10, closeTo(5, 1e-9), 20, 20]);
    });

    test('numbers from the app move parts and call for states', () {
      const cell =
          '@cell\ninput charge 0 100 60\ninput heat 40 -10\npart level 150,262\n~level f 00ff00 R 80,60 140 202 12\ntie charge level tall 0 100\ntie heat level x 0 5 20\nwhen charge < 20 sad\nwhen heat >= 38 angry\n';
      final art = Art.parse(cell).single, s = art.script;
      expect(art.write(), cell);
      expect(art.copy().write(), cell);
      expect([s.input('charge')!.start, s.input('heat')!.start], [60, 40]);
      expect([s.input('heat')!.along(15), s.input('heat')!.clamp(90), s.input('charge')!.along(-5)], [.5, 40, 0]);
      expect([s.ties[1].at(0), s.ties[1].at(.25), s.ties[1].at(1)], [0, 2.5, 20]);
      expect(
        [
          s.called({'heat': 0}),
          s.called({}),
          s.called({'charge': 5}),
        ],
        [null, 'angry', 'sad'],
      );
      expect([Way.tall.rest, Way.turn.rest], [100, 0]);
    });

    test('says what is wrong', () {
      String wrong(String line) {
        try {
          Art.parse('@a\npart arm 1,1\n$line');
        } on StickerFormatException catch (e) {
          return '${e.line} ${e.problem}';
        }
        return 'fine';
      }

      expect(wrong('~leg f ff0000 E 1,1 1 1'), contains('no part called "leg"'));
      expect(wrong('move wave 2 leg turn 0 1'), contains('no part called "leg"'));
      expect(wrong('move wave 0 arm turn 0 1'), contains('time above 0'));
      expect(wrong('move wave 2 arm spin 0 1'), startsWith('3 a move is'));
      expect(wrong('state happy play jump'), contains('no move called "jump"'));
      expect(wrong('part arm 2,2'), contains('two parts'));
      expect(wrong('on tap'), startsWith('3 a trigger is'));
      expect(wrong('input charge 5 5'), contains('two different ends'));
      expect(wrong('input charge 0 9 10'), contains('between its ends'));
      expect(wrong('input a 0 1\ninput a 0 1'), contains('two inputs'));
      expect(wrong('tie charge arm turn 0 1'), contains('no input called "charge"'));
      expect(wrong('input a 0 1\ntie a leg turn 0 1'), contains('no part called "leg"'));
      expect(wrong('input a 0 1\ntie a arm bend 0 1'), startsWith('4 a tie is'));
      expect(wrong('input a 0 1\nwhen a ~ 1 sad'), startsWith('4 a when is'));
      expect(wrong('on tap do dance'), contains('"dance" is not one of hop, spin'));
      expect(wrong('on tap a b c'), startsWith('3 a trigger is'));
      expect(wrong('state calm do spin'), contains('say when'));
      expect(wrong('? f ff0000 E 1,1 1 1'), startsWith('3 '));
    });
  });
}
