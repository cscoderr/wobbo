import 'dart:io';
import 'dart:math' as m;
import 'dart:typed_data';

import 'package:wobbo_core/wobbo_core.dart';

/// Pixels to paint on, without Flutter. It paints the SVG that wobbo_core
/// writes, so that a PNG is the same picture.
class Picture {
  Picture(this.width, this.height, [int? background]) : _px = Float32List(width * height * 4) {
    if (background != null) fill(0, 0, width, height, background);
  }

  final int width, height;

  /// Red, green and blue from 0 to 255, already multiplied by the alpha.
  final Float32List _px;

  void fill(int x, int y, int w, int h, int rgb) {
    for (var j = y; j < m.min(height, y + h); j++) {
      for (var i = x; i < m.min(width, x + w); i++) {
        final o = (j * width + i) * 4;
        _px[o] = (rgb >> 16 & 255).toDouble();
        _px[o + 1] = (rgb >> 8 & 255).toDouble();
        _px[o + 2] = (rgb & 255).toDouble();
        _px[o + 3] = 1;
      }
    }
  }

  static final _tag = RegExp(r'<(/?)(\w+)([^>]*?)(/?)>'), _attribute = RegExp(r'([\w-]+)="([^"]*)"');

  /// Paints [svg] so that it fills the box at [x], [y], keeping its shape.
  void draw(String svg, double x, double y, double w, double h) {
    late _Matrix now;
    final groups = <({_Matrix was, bool clipped})>[], clips = <String, List<List<Spot>>>{}, masks = <_Cover>[];
    String? naming;
    for (final tag in _tag.allMatches(svg)) {
      final name = tag[2]!;
      if (tag[1] == '/') {
        if (name == 'clipPath') naming = null;
        if (name == 'g') {
          final g = groups.removeLast();
          now = g.was;
          if (g.clipped) masks.removeLast();
        }
        continue;
      }
      final a = {for (final t in _attribute.allMatches(tag[3]!)) t[1]!: t[2]!};
      double n(String key) => double.parse(a[key] ?? '0');
      switch (name) {
        case 'svg':
          final [l, t, vw, vh] = a['viewBox']!.split(' ').map(double.parse).toList();
          final k = m.min(w / vw, h / vh);
          now = (a: k, b: 0, c: 0, d: k, e: x + (w - vw * k) / 2 - l * k, f: y + (h - vh * k) / 2 - t * k);
        case 'clipPath':
          naming = a['id'];
        case 'g':
          final clip = a['clip-path'];
          groups.add((was: now, clipped: clip != null));
          if (a['transform'] case final t?) now = _transform(now, t);
          if (clip != null) masks.add(_cover(clips[clip.substring(5, clip.length - 1)]!, masks.lastOrNull));
        case 'path' || 'circle':
          final to = a.containsKey('transform') ? _transform(now, a['transform']!) : now;
          final lines = name == 'circle' ? [_ring(n('cx'), n('cy'), n('r'))] : _lines(a['d']!);
          List<Spot> placed(List<Spot> l) => [for (final p in l) (x: p.x * to.a + p.y * to.c + to.e, y: p.x * to.b + p.y * to.d + to.f)];
          if (naming != null) {
            clips[naming] = [for (final l in lines) placed(l)];
            continue;
          }
          if (a['fill'] case final color? when color != 'none') {
            _paint(_cover([for (final l in lines) placed(l)], masks.lastOrNull), color, double.parse(a['fill-opacity'] ?? '1'));
          }
          if (a['stroke'] case final color?) {
            final dash = a['stroke-dasharray']?.split(' ').map(double.parse).toList();
            final pieces = [
              for (final l in lines) ...dash == null ? [l] : _dashes(l, dash[0], dash[1]),
            ];
            _paint(
              _cover([
                for (final l in pieces)
                  for (final s in _thick(l, n('stroke-width') / 2)) placed(s),
              ], masks.lastOrNull),
              color,
              double.parse(a['stroke-opacity'] ?? '1'),
            );
          }
      }
    }
  }

  static _Matrix _transform(_Matrix at, String text) {
    for (final t in RegExp(r'(\w+)\(([^)]*)\)').allMatches(text)) {
      final v = t[2]!.split(' ').map(double.parse).toList();
      at = switch (t[1]) {
        'translate' => (a: at.a, b: at.b, c: at.c, d: at.d, e: at.e + at.a * v[0] + at.c * v[1], f: at.f + at.b * v[0] + at.d * v[1]),
        'scale' => (a: at.a * v[0], b: at.b * v[0], c: at.c * v[1], d: at.d * v[1], e: at.e, f: at.f),
        _ => () {
          final c = m.cos(v[0] * m.pi / 180), s = m.sin(v[0] * m.pi / 180);
          return (a: at.a * c + at.c * s, b: at.b * c + at.d * s, c: at.c * c - at.a * s, d: at.d * c - at.b * s, e: at.e, f: at.f);
        }(),
      };
    }
    return at;
  }

  static final _word = RegExp(r'[MLCQZ]|-?[\d.]+');

  static List<List<Spot>> _lines(String d) {
    final words = [for (final w in _word.allMatches(d)) w[0]!], out = <List<Spot>>[];
    var i = 0;
    Spot next() => (x: double.parse(words[i++]), y: double.parse(words[i++]));
    while (i < words.length) {
      switch (words[i++]) {
        case 'M':
          out.add([next()]);
        case 'L':
          out.last.add(next());
        case 'Q':
          final a = out.last.last, b = next(), c = next();
          for (var k = 1; k <= 20; k++) {
            final t = k / 20, u = 1 - t;
            out.last.add((x: u * u * a.x + 2 * u * t * b.x + t * t * c.x, y: u * u * a.y + 2 * u * t * b.y + t * t * c.y));
          }
        case 'C':
          final a = out.last.last, b = next(), c = next(), e = next();
          for (var k = 1; k <= 20; k++) {
            final t = k / 20, u = 1 - t, p = u * u * u, q = 3 * u * u * t, r = 3 * u * t * t, s = t * t * t;
            out.last.add((x: p * a.x + q * b.x + r * c.x + s * e.x, y: p * a.y + q * b.y + r * c.y + s * e.y));
          }
        default:
          out.last.add(out.last.first);
      }
    }
    return out;
  }

  static List<Spot> _ring(double x, double y, double r) => [for (var i = 0; i < 40; i++) (x: x + r * m.cos(i * m.pi / 20), y: y + r * m.sin(i * m.pi / 20))];

  /// A line as one box for each stretch and a circle at each corner, all
  /// running the same way round, so that together they are one shape.
  static Iterable<List<Spot>> _thick(List<Spot> line, double r) sync* {
    for (final (i, p) in line.indexed) {
      yield _ring(p.x, p.y, r);
      if (i == 0) continue;
      final o = line[i - 1], dx = p.x - o.x, dy = p.y - o.y, far = m.sqrt(dx * dx + dy * dy);
      if (far < 1e-6) continue;
      final u = -dy / far * r, v = dx / far * r;
      yield [(x: o.x - u, y: o.y - v), (x: p.x - u, y: p.y - v), (x: p.x + u, y: p.y + v), (x: o.x + u, y: o.y + v)];
    }
  }

  static List<List<Spot>> _dashes(List<Spot> line, double on, double off) {
    if (on + off < .01) return [line];
    final out = <List<Spot>>[
      [line.first],
    ];
    var ink = true, left = on;
    for (var i = 1; i < line.length; i++) {
      var a = line[i - 1];
      final b = line[i];
      for (;;) {
        final far = m.sqrt(m.pow(b.x - a.x, 2) + m.pow(b.y - a.y, 2));
        if (far <= left) {
          left -= far;
          if (ink) out.last.add(b);
          break;
        }
        a = (x: a.x + (b.x - a.x) * left / far, y: a.y + (b.y - a.y) * left / far);
        ink ? out.last.add(a) : out.add([a]);
        ink = !ink;
        left = ink ? on : off;
      }
    }
    return out;
  }

  static const _rows = 4;

  /// How much of each pixel the closed [shapes] cover, from 0 to 1.
  _Cover _cover(List<List<Spot>> shapes, _Cover? within) {
    var l = double.infinity, t = double.infinity, r = -double.infinity, b = -double.infinity;
    for (final p in shapes.expand((s) => s)) {
      l = m.min(l, p.x);
      r = m.max(r, p.x);
      t = m.min(t, p.y);
      b = m.max(b, p.y);
    }
    final left = m.max(within?.left ?? 0, l.isFinite ? l.floor() : 0), top = m.max(within?.top ?? 0, t.isFinite ? t.floor() : 0);
    final right = m.min(within == null ? width : within.left + within.wide, r.isFinite ? r.ceil() : 0);
    final bottom = m.min(within == null ? height : within.top + within.tall, b.isFinite ? b.ceil() : 0);
    final wide = m.max(0, right - left), tall = m.max(0, bottom - top), out = Float32List(wide * tall);
    final crossings = List.generate(tall * _rows, (_) => <({double x, int way})>[]);
    for (final s in shapes) {
      for (var i = 0; i < s.length; i++) {
        var a = s[i], b = s[(i + 1) % s.length];
        if (a.y == b.y) continue;
        final way = a.y < b.y ? 1 : -1;
        if (way < 0) (a, b) = (b, a);
        final last = m.min(crossings.length - 1, ((b.y - top) * _rows - .5).ceil() - 1);
        for (var row = m.max(0, ((a.y - top) * _rows - .5).ceil()); row <= last; row++) {
          final y = top + (row + .5) / _rows;
          crossings[row].add((x: a.x + (b.x - a.x) * (y - a.y) / (b.y - a.y) - left, way: way));
        }
      }
    }
    for (final (row, at) in crossings.indexed) {
      at.sort((a, b) => a.x.compareTo(b.x));
      final line = row ~/ _rows * wide;
      var round = 0;
      for (var i = 0; i < at.length - 1; i++) {
        round += at[i].way;
        if (round == 0) continue;
        final from = at[i].x.clamp(0.0, wide.toDouble()), to = at[i + 1].x.clamp(0.0, wide.toDouble());
        for (var x = from.floor(); x < to; x++) {
          out[line + x] += (m.min(to, x + 1) - m.max(from, x)) / _rows;
        }
      }
    }
    if (within != null) {
      for (var i = 0; i < out.length; i++) {
        out[i] *= within.much[(top - within.top + i ~/ wide) * within.wide + left - within.left + i % wide];
      }
    }
    return (left: left, top: top, wide: wide, tall: tall, much: out);
  }

  void _paint(_Cover cover, String color, double opacity) {
    var hex = color.substring(1);
    if (hex.length == 3) hex = hex.split('').map((c) => c + c).join();
    final v = int.parse(hex, radix: 16), r = v >> 16 & 255, g = v >> 8 & 255, b = v & 255, much = cover.much;
    for (var i = 0; i < much.length; i++) {
      if (much[i] == 0) continue;
      final k = m.min(1, much[i]) * opacity, o = ((cover.top + i ~/ cover.wide) * width + cover.left + i % cover.wide) * 4, u = 1 - k;
      _px[o] = _px[o] * u + r * k;
      _px[o + 1] = _px[o + 1] * u + g * k;
      _px[o + 2] = _px[o + 2] * u + b * k;
      _px[o + 3] = _px[o + 3] * u + k;
    }
  }

  Uint8List png() {
    final raw = Uint8List(height * (width * 4 + 1));
    var at = 0;
    for (var i = 0; i < width * height; i++) {
      if (i % width == 0) raw[at++] = 0;
      final a = _px[i * 4 + 3];
      for (var c = 0; c < 3; c++) {
        raw[at++] = a <= 0 ? 0 : (_px[i * 4 + c] / a).round().clamp(0, 255);
      }
      raw[at++] = (a * 255).round().clamp(0, 255);
    }
    final out = BytesBuilder()..add([137, 80, 78, 71, 13, 10, 26, 10]);
    void chunk(String kind, List<int> data) {
      final body = [...kind.codeUnits, ...data];
      out
        ..add(_four(data.length))
        ..add(body)
        ..add(_four(_crc(body)));
    }

    chunk('IHDR', [..._four(width), ..._four(height), 8, 6, 0, 0, 0]);
    chunk('IDAT', zlib.encode(raw));
    chunk('IEND', const []);
    return out.takeBytes();
  }

  static List<int> _four(int v) => [v >> 24 & 255, v >> 16 & 255, v >> 8 & 255, v & 255];

  static final _table = [
    for (var n = 0; n < 256; n++) [for (var k = 0; k < 8; k++) k].fold(n, (c, _) => c.isOdd ? 0xEDB88320 ^ (c >> 1) : c >> 1),
  ];

  static int _crc(List<int> bytes) => bytes.fold(0xFFFFFFFF, (c, b) => _table[(c ^ b) & 255] ^ (c >> 8)) ^ 0xFFFFFFFF;
}

typedef _Matrix = ({double a, double b, double c, double d, double e, double f});

typedef _Cover = ({int left, int top, int wide, int tall, Float32List much});
