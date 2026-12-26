import 'dart:math' as m;

import 'art.dart';
import 'script.dart';

typedef Spot = ({double x, double y});

/// Left, top, right and bottom.
typedef Box = ({double l, double t, double r, double b});

extension BoxSize on Box {
  double get w => r - l;
  double get h => b - t;
  Spot get middle => (x: (l + r) / 2, y: (t + b) / 2);
}

/// How to draw a path: move, line, cubic or close.
sealed class Step {}

class MoveStep extends Step {
  MoveStep(this.x, this.y);
  final double x, y;
}

class LineStep extends Step {
  LineStep(this.x, this.y);
  final double x, y;
}

class CubicStep extends Step {
  CubicStep(this.x1, this.y1, this.x2, this.y2, this.x, this.y);
  final double x1, y1, x2, y2, x, y;
}

class CloseStep extends Step {}

extension Drawn on Outline {
  /// The path in the four steps every canvas knows.
  List<Step> get steps => switch (kind) {
    'E' => _ellipse(),
    'R' => _box(),
    'P' || 'L' => [MoveStep(knots[0].x, knots[0].y), for (final k in knots.skip(1)) LineStep(k.x, k.y), if (kind == 'P') CloseStep()],
    'B' => _bumps(),
    _ => _spline(),
  };

  List<Step> _ellipse() {
    const k = .5522847498;
    final cos = m.cos(c * m.pi / 180), sin = m.sin(c * m.pi / 180);
    Spot at(double u, double v) => (x: x + u * a * cos - v * b * sin, y: y + u * a * sin + v * b * cos);
    CubicStep arc(double x1, double y1, double x2, double y2, double x, double y) {
      final p = at(x1, y1), q = at(x2, y2), z = at(x, y);
      return CubicStep(p.x, p.y, q.x, q.y, z.x, z.y);
    }

    final from = at(1, 0);
    return [MoveStep(from.x, from.y), arc(1, k, k, 1, 0, 1), arc(-k, 1, -1, k, -1, 0), arc(-1, -k, -k, -1, 0, -1), arc(k, -1, 1, -k, 1, 0), CloseStep()];
  }

  List<Step> _box() {
    final r = c.clamp(0.0, m.max(0.0, m.min(a, b) / 2)).toDouble(), q = r * (1 - .5522847498), z = x + a, w = y + b;
    if (r == 0) return [MoveStep(x, y), LineStep(z, y), LineStep(z, w), LineStep(x, w), CloseStep()];
    return [
      MoveStep(x + r, y),
      LineStep(z - r, y),
      CubicStep(z - q, y, z, y + q, z, y + r),
      LineStep(z, w - r),
      CubicStep(z, w - q, z - q, w, z - r, w),
      LineStep(x + r, w),
      CubicStep(x + q, w, x, w - q, x, w - r),
      LineStep(x, y + r),
      CubicStep(x, y + q, x + q, y, x + r, y),
      CloseStep(),
    ];
  }

  List<Step> _bumps() => [
    MoveStep(knots[0].x, knots[0].y),
    for (final (i, a) in knots.indexed)
      if (knots[(i + 1) % knots.length] case final b)
        if ((dx: b.x - a.x, dy: b.y - a.y, g: a.bulge * 4 / 3) case (:final dx, :final dy, :final g))
          CubicStep(a.x + dy * g - dx * .05, a.y - dx * g - dy * .05, b.x + dy * g + dx * .05, b.y - dx * g + dy * .05, b.x, b.y),
    CloseStep(),
  ];

  List<Step> _spline() {
    final n = knots.length;
    final tan = [
      for (final (i, k) in knots.indexed)
        k.corner || (!closed && (i == 0 || i == n - 1))
            ? null
            : (x: (knots[(i + 1) % n].x - knots[(i - 1 + n) % n].x) / 6, y: (knots[(i + 1) % n].y - knots[(i - 1 + n) % n].y) / 6),
    ];
    final out = <Step>[MoveStep(knots[0].x, knots[0].y)];
    for (var i = 0; i < (closed ? n : n - 1); i++) {
      final a = knots[i], b = knots[(i + 1) % n], dx = b.x - a.x, dy = b.y - a.y, most = m.sqrt(dx * dx + dy * dy) * .4;
      Spot? held(Spot? t, Knot at, int way) {
        if (t == null) return null;
        final d = m.sqrt(t.x * t.x + t.y * t.y), k = way * (d <= most ? 1 : most / d);
        return (x: at.x + t.x * k, y: at.y + t.y * k);
      }

      var p = held(tan[i], a, 1), q = held(tan[(i + 1) % n], b, -1);
      if (p == null && q == null) {
        p = (x: a.x + dx / 3, y: a.y + dy / 3);
        q = (x: b.x - dx / 3, y: b.y - dy / 3);
      }
      p ??= (x: a.x + (q!.x - a.x) / 2, y: a.y + (q.y - a.y) / 2);
      q ??= (x: b.x + (p.x - b.x) / 2, y: b.y + (p.y - b.y) / 2);
      out.add(CubicStep(p.x, p.y, q.x, q.y, b.x, b.y));
    }
    return closed ? [...out, CloseStep()] : out;
  }

  /// The path as short straight pieces, [each] to a curve.
  List<Spot> flat([int each = 10]) {
    final out = <Spot>[];
    for (final s in steps) {
      switch (s) {
        case MoveStep(:final x, :final y) || LineStep(:final x, :final y):
          out.add((x: x, y: y));
        case CloseStep():
          out.add(out.first);
        case CubicStep c:
          final from = out.last;
          for (var i = 1; i <= each; i++) {
            final t = i / each, u = 1 - t;
            double mix(double a, double b, double c, double d) => u * u * u * a + 3 * u * u * t * b + 3 * u * t * t * c + t * t * t * d;
            out.add((x: mix(from.x, c.x1, c.x2, c.x), y: mix(from.y, c.y1, c.y2, c.y)));
          }
      }
    }
    return out;
  }
}

extension Near on Outline {
  /// The place on the path closest to [p], how far away it is, and the knot it
  /// comes after.
  ({double far, Spot at, int after}) nearest(Spot p) {
    final per = kind == 'P' || kind == 'L' ? 1 : 10, line = flat(per);
    var best = (far: double.infinity, at: p, after: 0);
    for (var i = 0; i < line.length - 1; i++) {
      final a = line[i], b = line[i + 1], dx = b.x - a.x, dy = b.y - a.y, len = dx * dx + dy * dy;
      final t = len == 0 ? 0.0 : (((p.x - a.x) * dx + (p.y - a.y) * dy) / len).clamp(0.0, 1.0);
      final at = (x: a.x + dx * t, y: a.y + dy * t), far = m.sqrt((at.x - p.x) * (at.x - p.x) + (at.y - p.y) * (at.y - p.y));
      if (far < best.far) best = (far: far, at: at, after: m.min(i ~/ per, m.max(0, knots.length - (closed ? 1 : 2))));
    }
    return best;
  }
}

/// The box round some shapes, or null when there are none.
Box? boundsOf(Iterable<Shape> shapes) {
  var l = double.infinity, t = double.infinity, r = -double.infinity, b = -double.infinity;
  for (final s in shapes) {
    final w = s.stroked ? s.width / 2 : 0;
    for (final p in s.outline.flat(8)) {
      l = m.min(l, p.x - w);
      r = m.max(r, p.x + w);
      t = m.min(t, p.y - w);
      b = m.max(b, p.y + w);
    }
  }
  return l > r ? null : (l: l, t: t, r: r, b: b);
}

/// How [part] hangs: the way from its point to the middle of what it draws,
/// sized for [Swing.pull]. The further it reaches, the slower it is to swing.
Spot armOf(Iterable<Shape> shapes, Part part) {
  final at = boundsOf(shapes.where((s) => s.part == part.name))?.middle, x = (at?.x ?? part.x) - part.x, y = (at?.y ?? part.y) - part.y, far = m.sqrt(x * x + y * y);
  if (far < 1) return (x: 0, y: 1 / 30);
  final k = far * m.max(30, far);
  return (x: x / k, y: y / k);
}

/// The part of the plane a picture needs: the canvas, plus any hat that sticks
/// out, plus the white border.
Box frameOf(Art a, String mood, [double border = 0]) {
  mood = a.face(mood);
  final pad = border > 0 ? border + 2 : 0, b = boundsOf(a.shapes.where((s) => s.kind != ShapeKind.clip && s.shows(mood))) ?? (l: 0, t: 0, r: a.width, b: a.height);
  return (
    l: (m.min(0, b.l) - pad).floorToDouble(),
    t: (m.min(0, b.t) - pad).floorToDouble(),
    r: (m.max(a.width, b.r) + pad).ceilToDouble(),
    b: (m.max(a.height, b.b) + pad).ceilToDouble(),
  );
}

extension Moved on Shape {
  /// Sizes, mirrors, turns (in degrees) and then moves the shape, in place.
  void transform({double dx = 0, double dy = 0, double sx = 1, double sy = 1, double turn = 0, Spot about = (x: 0, y: 0)}) {
    final cos = m.cos(turn * m.pi / 180), sin = m.sin(turn * m.pi / 180), mean = m.sqrt((sx * sy).abs()), flip = sx * sy < 0;
    Spot go(double x, double y) {
      final u = (x - about.x) * sx, v = (y - about.y) * sy;
      return (x: about.x + u * cos - v * sin + dx, y: about.y + u * sin + v * cos + dy);
    }

    for (final s in inside) {
      s.transform(dx: dx, dy: dy, sx: sx, sy: sy, turn: turn, about: about);
    }
    width *= mean;
    on *= mean;
    off *= mean;
    pupil *= mean;
    if (outline.kind == 'R' && turn != 0) outline = _asKnots(outline);
    final o = outline;
    switch (o.kind) {
      case 'E':
        // A tilted ellipse cannot be squashed and stay one; it grows evenly.
        final even = o.c.remainder(90).abs() > .01, lying = o.c.remainder(180).abs() > 45;
        final at = go(o.x, o.y);
        o
          ..x = at.x
          ..y = at.y
          ..a *= even ? mean : (lying ? sy : sx).abs()
          ..b *= even ? mean : (lying ? sx : sy).abs()
          ..c = (flip ? -o.c : o.c) + turn;
        if (o.c.abs() > 180) o.c -= 360 * o.c.sign;
      case 'R':
        final p = go(o.x, o.y), q = go(o.x + o.a, o.y + o.b);
        o
          ..x = m.min(p.x, q.x)
          ..y = m.min(p.y, q.y)
          ..a = (q.x - p.x).abs()
          ..b = (q.y - p.y).abs()
          ..c *= mean;
      default:
        for (final k in o.knots) {
          final p = go(k.x, k.y);
          k
            ..x = p.x
            ..y = p.y;
        }
        // Hair bulges outwards only while its points run clockwise.
        if (o.kind == 'B' && flip) {
          final n = o.knots.length, was = [for (final k in o.knots) k.bulge];
          for (final (i, k) in o.knots.indexed) {
            k.bulge = was[(i - 1 + n) % n];
          }
          o.knots.setAll(0, o.knots.reversed.toList());
        }
    }
  }
}

Outline _asKnots(Outline o) {
  final x = o.x, y = o.y, r = m.min(o.c, m.min(o.a, o.b) / 2), z = x + o.a, w = y + o.b;
  if (r < .5) return Outline.through('P', [Knot(x, y), Knot(z, y), Knot(z, w), Knot(x, w)]);
  final q = r * (1 - m.sqrt1_2);
  Knot c(double x, double y) => Knot(x, y, corner: true);
  return Outline.through('S', [
    ...[c(x + r, y), c(z - r, y), Knot(z - q, y + q), c(z, y + r)],
    ...[c(z, w - r), Knot(z - q, w - q), c(z - r, w), c(x + r, w)],
    ...[Knot(x + q, w - q), c(x, w - r), c(x, y + r), Knot(x + q, y + q)],
  ]);
}

/// Turns a wobbly hand-drawn line into a clean outline with few points, or null
/// when it is too small to be meant. [open] gives a line, otherwise a shape.
Outline? tidy(List<Spot> line, {bool open = false}) {
  double far(Spot a, Spot b) => m.sqrt((a.x - b.x) * (a.x - b.x) + (a.y - b.y) * (a.y - b.y));
  if (line.isEmpty) return null;
  final xs = line.map((p) => p.x), ys = line.map((p) => p.y);
  if (far((x: xs.reduce(m.min), y: ys.reduce(m.min)), (x: xs.reduce(m.max), y: ys.reduce(m.max))) < 6) return null;

  List<Spot> simple(List<Spot> q, double slack) {
    if (q.length < 3) return q;
    final a = q.first, z = q.last, len = far(a, z);
    var most = 0.0, at = 0;
    for (var i = 1; i < q.length - 1; i++) {
      final d = len < .01 ? far(q[i], a) : ((z.x - a.x) * (a.y - q[i].y) - (a.x - q[i].x) * (z.y - a.y)).abs() / len;
      if (d > most) (most, at) = (d, i);
    }
    if (most <= slack) return [a, z];
    return [...simple(q.sublist(0, at + 1), slack)..removeLast(), ...simple(q.sublist(at), slack)];
  }

  var p = <Spot>[];
  for (var slack = 2.0; slack < 40; slack *= 1.35) {
    if (open) {
      p = simple(line, slack);
    } else {
      var cut = 0;
      for (var i = 1; i < line.length; i++) {
        if (far(line[i], line[0]) > far(line[cut], line[0])) cut = i;
      }
      p = [
        ...simple(line.sublist(0, cut + 1), slack)..removeLast(),
        ...simple([...line.sublist(cut), line[0]], slack)..removeLast(),
      ];
    }
    if (p.length <= 14) break;
  }
  if (!open && p.length < 3) return null;
  return Outline.through(open ? 'C' : 'S', [for (final q in p) Knot(q.x, q.y)]);
}
