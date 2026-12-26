import 'package:test/test.dart';
import 'package:wobbo_core/wobbo_core.dart';

const puppet = '''
@puppet
color fur f2a44f
color dark fur -20
choice hat none beret cap
part head 150,160
part ear 90,80 on head
part tip 90,40 on ear
~head f fur E 150,120 80 70 0
~ear f dark R 80,40 20 60 4
~tip f fur E 90,20 10 10 0
?hat=beret,cap ~head f 3355ff E 150,60 60 20 0
?happy ?!hat=none f ff0000 E 150,250 5 5 0
follow head 6 4
swing ear 20
swing tip -12.5
bits zzz 210,60 28 asleep on head
bits stars 150,40 30
state happy then calm 2
show drop calm 1 happy 2.5 do spin asleep 1
on tap show drop
on tap happy show drop
''';

void main() {
  String wrong(String line) {
    try {
      Art.parse('@a\npart arm 1,1\n$line');
    } on StickerFormatException catch (e) {
      return '${e.line} ${e.problem}';
    }
    return 'fine';
  }

  test('comes back as it was written, and so does its copy', () {
    final a = Art.parse(puppet).single;
    expect(a.write(), puppet);
    expect(a.copy().write(), puppet);
  });

  test('says what is wrong with the new lines', () {
    expect(wrong('part hand 2,2 on leg'), contains('no part called "leg" above'));
    expect(wrong('part hand 2,2 at arm'), startsWith('3 a part is'));
    expect(wrong('f fur E 1,1 1 1'), contains('"fur" is not a colour'));
    expect(wrong('f #ff E 1,1 1 1'), contains('not a colour'));
    expect(wrong('color facade ff0000'), contains('cannot name'));
    expect(wrong('color fur red'), contains('not a colour'));
    expect(wrong('color dark fur -10'), contains('no colour called "fur" above'));
    expect(wrong('choice hat none'), startsWith('3 a choice is'));
    expect(wrong('?hat=cap f ff0000 E 1,1 1 1'), contains('no choice called "hat"'));
    expect(wrong('?hat= f ff0000 E 1,1 1 1'), startsWith('3 a choice is'));
    expect(wrong('follow leg 1 1'), contains('no part called "leg"'));
    expect(wrong('swing arm'), startsWith('3 a swing is'));
    expect(wrong('swing arm 3\nswing arm 4'), contains('swings twice'));
    expect(wrong('bits snow 1,1 4'), contains('zzz, hearts'));
    expect(wrong('bits zzz 1,1 4 asleep on leg'), contains('no part called "leg"'));
    expect(wrong('show go calm'), startsWith('3 a show is'));
    expect(wrong('show go calm 1 happy'), contains('seconds after each'));
    expect(wrong('on tap show go'), contains('no show called "go"'));
  });

  test('puts on colours and clothes', () {
    final a = Art.parse(puppet).single;
    final plain = a.dressed(), blue = a.dressed(colors: {'fur': '0000ff'}, choices: {'hat': 'cap'});
    expect([for (final s in plain.shapes) s.color], ['f2a44f', 'c2833f', 'f2a44f']);
    expect([for (final s in blue.shapes) s.color], ['0000ff', '0000cc', '0000ff', '3355ff', 'ff0000']);
    expect(a.dressed(choices: {'hat': 'crown'}).shapes.length, 3);
    expect(a.write(), puppet);
    expect(a.toSvg(), allOf(contains('#c2833f'), isNot(contains('3355ff'))));
    expect(Art.parse('@c\ncolor a ff0000\nclip R 0,0 9 9 0\nf a R 0,0 5 5 0\nendclip\n').single.dressed().shapes.single.inside.single.color, 'ff0000');
    expect([shade('808080', 100), shade('80808040', -100), shade('102030', 0)], ['ffffff', '00000040', '102030']);
  });

  test('parts know what they sit on, whatever order they are in', () {
    final a = Art.parse(puppet).single;
    expect([for (final p in a.script.chain('tip')) p.name], ['head', 'ear', 'tip']);
    a.script.parts.sort((x, y) => y.name.compareTo(x.name));
    expect(Art.parse(a.write()).single.script.parts.length, 3);
    a.script.part('head')!.on = 'tip';
    expect(a.script.chain('tip').length, 3);
  });

  test('a loose part hangs back', () {
    final part = Part('a', 0, 0),
        down = armOf([Shape(ShapeKind.fill, Outline.ellipse(0, 40, 5, 5), part: 'a')], part),
        side = armOf([Shape(ShapeKind.fill, Outline.ellipse(40, 0, 5, 5), part: 'a')], part);
    final s = Swing('a', 20);
    // To the right, and one that hangs down trails to the left: clockwise.
    expect(s.angle(Swing.pull(down, 10, 0, 0)), greaterThan(3));
    expect(s.angle(Swing.pull(down, 0, -10, 0)), closeTo(0, 1e-9));
    // Up, and one that points right drops: clockwise.
    expect(s.angle(Swing.pull(side, 0, -10, 0)), greaterThan(3));
    expect(s.angle(Swing.pull(down, 0, 0, .2)), lessThan(-3));
    expect(s.angle(99), closeTo(20, .01));
    expect(armOf([], part), (x: 0, y: 1 / 30));
  });

  test('every kind of bits can be drawn at any time', () {
    for (final k in BitKind.values) {
      expect(k.looks, isNotEmpty);
      for (var t = 0.0; t < 9; t += .13) {
        for (final b in bitsAt(k, t)) {
          expect(b.alpha, inInclusiveRange(0, 1), reason: '$k at $t');
          expect(b.size, inInclusiveRange(0, 1.3), reason: '$k at $t');
          expect(b.x.abs() + b.y.abs(), lessThan(18), reason: '$k at $t');
        }
      }
      expect(bitsAt(k, 3.3), bitsAt(k, 3.3));
      expect(bitsAt(k, restingTime(k)), isNotEmpty);
    }
    expect(Bits(BitKind.hearts, 10, 20, 30).shapes(1).first.color.length, 8);
    expect(Bits(BitKind.zzz, 0, 0, 1, mood: '!calm').shows('calm'), false);
  });

  test('ready-made moves are smooth, and are known again after a change of size', () {
    for (final r in ReadyMove.values) {
      final a = Art(
        'a',
        script: Script(parts: [Part('p', 0, 0)], moves: r.on('p')),
      );
      expect(adviceFor(a), isEmpty, reason: r.name);
      expect(ReadyMove.of(Art.parse(a.write()).single.script.moves), r);
      for (final t in a.script.moves) {
        t.values = [for (final v in t.values) t.rest + (v - t.rest) * 1.7];
      }
      expect(ReadyMove.of(a.script.moves), r);
    }
    expect(
      ReadyMove.of([
        Track('x', 1, 'p', Way.turn, [0, 5, 1]),
      ]),
      null,
    );
  });

  test('advice names what jumps, rushes, never rests or moves as one', () {
    List<String> of(String moves) => [for (final a in adviceFor(Art.parse('@a\npart a 0,0\npart b 0,0\npart c 0,0\n$moves').single)) a.says];
    expect(of('move x 2 a turn 0 10').single, contains('will jump'));
    expect(of('move x 2 a turn 0 360'), isEmpty);
    expect(of('move x 2 a y 30 0\nstate open play x then calm 2'), isEmpty);
    expect(of('move x 2 a y 30 0\nstate open play x then calm 6').single, contains('will jump'));
    expect(of('move x 2 a turn 0 30 -30 30 -30 0').single, contains('never holds'));
    expect(of('move x .4 a turn 0 40 40 0 0').single, contains('too quick'));
    expect(of('move x 2 a y 0 5 0\nmove x 2 b y 0 5 0\nmove x 2 c y 0 5 0').single, contains('a, b, c all peak'));
  });

  group('SVG', () {
    Art of(String s) => artFromSvg('<svg viewBox="0 0 100 100">$s</svg>').art;

    test('shapes, groups, styles and transforms', () {
      final a = of(
        '''
        <style>.k{fill:#0f0}</style><defs><linearGradient id="g"><stop stop-color="#111"/><stop stop-color="#abc"/></linearGradient></defs>
        <g id="Layer_1"><g id="Left Arm" transform="translate(10 0) scale(2)"><rect class="k" width="10" height="20"/></g>
        <circle cx="50" cy="50" r="40" style="fill:rgb(255, 0, 0);opacity:.5"/><path d="M0 0L10 10" stroke="blue" stroke-width="3" fill="none"/><path fill="url(#g)" d="M0 0h5v5z"/></g>''',
      );
      expect([for (final s in a.shapes) s.color], ['00ff00', 'ff000080', '0000ff', 'aabbcc']);
      expect([for (final p in a.script.parts) p.name], ['left_arm']);
      expect([for (final s in a.shapes) s.part], ['left_arm', null, null, null]);
      final b = boundsOf(a.shapes)!;
      expect([b.w > b.h ? b.w : b.h, b.middle.x, b.middle.y], [closeTo(260, 1), closeTo(150, 1), closeTo(150, 1)]);
      expect(Art.parse(a.write()).single.shapes.length, 4);
    });

    test('a curve stays where it was', () {
      // A circle in every way a tool may write it, all the same size.
      for (final d in [
        'M100 50C100 77.6 77.6 100 50 100S0 77.6 0 50 22.4 0 50 0s50 22.4 50 50z',
        'M100 50A50 50 0 0 1 0 50A50 50 0 1 1 100 50Z',
        'M100 50a50 50 0 01-100 0a50 50 0 01100 0z',
        'M 0,50 a 50,50 0 1,0 100,0 a 50,50 0 1,0 -100,0',
      ]) {
        for (final p in of('<path d="$d"/>').shapes.single.outline.flat()) {
          final far = (p.x - 150) * (p.x - 150) + (p.y - 150) * (p.y - 150);
          expect(far, closeTo(130 * 130, 260 * 3), reason: '$d at $p');
        }
      }
    });

    test('straight sides stay straight, and round corners round', () {
      final box = of('<rect width="100" height="50" rx="10"/>').shapes.single.outline;
      expect(boundsOf([Shape(ShapeKind.fill, box)])!.h, closeTo(130, 1));
      expect(of('<path d="M0 0H10V10H0Z"/>').shapes.single.outline.kind, 'P');
      expect(of('<polygon points="0,0 10,0 5,9"/>').shapes.single.outline.knots.length, 3);
    });

    test('says what it left out', () {
      final r = artFromSvg('<svg><text>hi</text><mask id="m"><rect width="9" height="9"/></mask><path fill-rule="evenodd" d="M0 0h90v90h-90zM20 20h9v9h-9z"/></svg>');
      expect(r.art.shapes.length, 1);
      expect(r.notes.join(), allOf(contains('outlines first'), contains('masks'), contains('holes')));
      expect(() => artFromSvg('<svg></svg>'), throwsFormatException);
      expect(() => artFromSvg('not a picture'), throwsFormatException);
    });
  });
}
