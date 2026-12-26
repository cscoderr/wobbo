import 'dart:math' as m;

import 'art.dart';
import 'geometry.dart';

/// The little things that can fly off a drawing.
enum BitKind {
  /// Rise and grow, over somebody asleep.
  zzz(3, 2.7),
  hearts(4, 2.4),

  /// Roll down and away. Put them at an eye.
  tears(3, 1.1),

  /// Thrown up, and falling.
  confetti(14, 2.4),

  /// Go round, over somebody dizzy.
  stars(3, 2),
  notes(3, 2.6),

  /// Twinkle here and there.
  sparkles(5, 1.6);

  const BitKind(this.count, this.seconds);

  /// How many there are at once, and how long each one lives.
  final int count;
  final double seconds;

  /// What they look like, each on a canvas of 100 by 100.
  List<Art> get looks => _looks[this]!;
}

/// A line of `bits`: where they come from, how large they are, and when.
class Bits {
  Bits(this.kind, this.x, this.y, this.size, {this.mood, this.on});
  BitKind kind;
  double x, y, size;

  /// The states it belongs to, written as [Shape.mood] is. Null is always.
  String? mood;

  /// The part it goes along with.
  String? on;

  bool shows(String state) => Shape.inState(mood, state);
  Bits copy() => Bits(kind, x, y, size, mood: mood, on: on);

  /// What there is to see [t] seconds in, as ordinary shapes.
  List<Shape> shapes(double t) => [
    for (final b in bitsAt(kind, t))
      for (final s in kind.looks[b.look].shapes)
        s.copy()
          ..part = on
          ..color = s.color + (255 * b.alpha).round().toRadixString(16).padLeft(2, '0')
          ..transform(dx: x + b.x * size - 50, dy: y + b.y * size - 50, sx: b.size * size / 100, sy: b.size * size / 100, turn: b.turn, about: (x: 50, y: 50)),
  ];
}

/// One of them at one moment. [x], [y] and [size] are in sizes of its [Bits],
/// [turn] is in degrees, and [look] says which of [BitKind.looks] it is.
typedef Bit = ({int look, double x, double y, double turn, double size, double alpha});

/// Where they all are, [t] seconds after they began. The same time always gives
/// the same picture.
List<Bit> bitsAt(BitKind kind, double t) {
  final n = kind.count, out = <Bit>[];
  for (var i = 0; i < n; i++) {
    final age = t - (kind == BitKind.stars ? 0 : i * kind.seconds / n * (kind == BitKind.confetti ? .12 : 1));
    if (age < 0) continue;
    final round = age ~/ kind.seconds, u = age / kind.seconds - round, side = i.isEven ? 1.0 : -1.0;
    final chance = _chance(i + round * n), other = _chance(i * 7 + round * n + 3), fade = m.min(1.0, m.min(u / .12, (1 - u) / .3));
    final look = i % kind.looks.length;
    out.add(switch (kind) {
      BitKind.zzz => (look: look, x: u * .9 + .14 * m.sin(u * 7), y: -2.1 * u, turn: -8 + 14 * m.sin(u * 5), size: .5 + .6 * u, alpha: fade),
      BitKind.hearts => (
        look: look,
        x: side * (.25 + chance * .9) * m.sqrt(u) + .1 * m.sin(u * 9),
        y: -2.3 * u,
        turn: side * 14 * m.sin(u * 6),
        size: (.55 + chance * .45) * m.min(1, u * 6),
        alpha: fade,
      ),
      BitKind.tears => (look: look, x: side * .25 * u * (.4 + chance), y: 2.4 * u * u + .2 * u, turn: 0, size: .6 + .4 * m.min(1, u * 4), alpha: fade),
      BitKind.confetti => (
        look: look,
        x: (chance - .5) * 6.4 * (1 - (1 - u) * (1 - u)),
        y: -(2.4 + other * 2.6) * 7 * u * (.62 - u) - .2,
        turn: side * (200 + chance * 500) * u,
        size: .5 + other * .5,
        alpha: m.min(1, (1 - u) / .25),
      ),
      BitKind.stars => (
        look: look,
        x: 1.7 * m.cos((u + i / n) * 2 * m.pi),
        y: .42 * m.sin((u + i / n) * 2 * m.pi),
        turn: 0,
        size: .82 + .22 * m.sin((u + i / n) * 2 * m.pi),
        alpha: 1,
      ),
      BitKind.notes => (look: look, x: side * (.3 + .8 * u) + .16 * m.sin(u * 8), y: -2 * u, turn: 16 * m.sin(u * 8), size: .6 + .35 * m.min(1, u * 5), alpha: fade),
      BitKind.sparkles => (look: look, x: (chance - .5) * 4, y: (other - .5) * 3, turn: 0, size: m.sin(u * m.pi) * (.5 + chance * .5), alpha: 1),
    });
  }
  return out;
}

/// A number from 0 to 1 that looks like chance and is always the same.
double _chance(int i) {
  final v = m.sin(i * 12.9898 + 4.1) * 43758.5453;
  return v - v.floorToDouble();
}

/// The moment to show to somebody who asked for less motion.
double restingTime(BitKind kind) => kind.seconds * (kind == BitKind.confetti ? .3 : .9);

final Map<BitKind, List<Art>> _looks = () {
  final all = Art.parse(_drawn);
  return {for (final k in BitKind.values) k: all.where((a) => a.name == k.name).toList()};
}();

final _drawn = [
  '@zzz 100 100\ns ffffff 16 P 22,18 80,18 80,34 46,68 80,68 80,84 20,84 20,68 54,34 22,34\nf 6c7bd9 P 22,18 80,18 80,34 46,68 80,68 80,84 20,84 20,68 54,34 22,34',
  '@hearts 100 100\nf ff5a7a S 50,90! 12,50 14,22 33,14 50,28! 67,14 86,22 88,50\nf ffa3b5 E 30,32 9 6 -40',
  '@tears 100 100\nf 5ab8ff S 50,8! 76,56 50,90 24,56\nf d3edff E 40,62 6 10 0',
  for (final c in ['ff5a4e', 'ffb020', '19c3a6', '4a9bff', '9b6bff']) '@confetti 100 100\nf $c R 32,16 36 68 8',
  '@stars 100 100\nf ffb020 P 50,4 64,36 98,39 72,61 80,95 50,77 20,95 28,61 2,39 36,36\nf ffd86b P 50,20 59,41 81,43 64,58 70,80 50,68 30,80 36,58 19,43 41,41',
  for (final c in ['6d4aff', 'ff5a8a']) '@notes 100 100\ns $c 10 L 50,74 50,16 80,26\nf $c E 35,76 20 14 -18',
  '@sparkles 100 100\nf ffd166 S 50,4! 58,42 96,50! 58,58 50,96! 42,58 4,50! 42,42',
].join('\n');
