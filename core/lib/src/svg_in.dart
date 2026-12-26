import 'dart:math' as m;

import 'art.dart';
import 'geometry.dart';
import 'script.dart';

/// Turns the shapes of an SVG, as Figma, Illustrator and Inkscape save them,
/// into a drawing that fills the canvas. Every group with a name becomes a part.
///
/// [notes] says what had to be left out. Throws a [FormatException] when there
/// is nothing in it to draw.
({Art art, List<String> notes}) artFromSvg(String svg, {String name = 'drawing'}) {
  final notes = <String>{}, shapes = <Shape>[], names = <String>{}, stack = <_Level>[_Level(const _Grid(1, 0, 0, 1, 0, 0), const {}, null)];
  final text = svg.replaceAll(RegExp(r'<!--[\s\S]*?-->|<\?[\s\S]*?\?>|<!DOCTYPE[^>]*>'), '');
  final css = <String, Map<String, String>>{};
  for (final sheet in RegExp(r'<style[^>]*>([\s\S]*?)</style>').allMatches(text)) {
    for (final rule in RegExp(r'([^{}]+)\{([^}]*)\}').allMatches(sheet[1]!.replaceAll(RegExp(r'<!\[CDATA\[|\]\]>'), ''))) {
      for (final who in rule[1]!.split(',')) {
        if (who.trim().startsWith('.')) (css[who.trim().substring(1)] ??= {}).addAll(_style(rule[2]!));
      }
    }
  }
  final skipped = <String>[];
  for (final tag in RegExp(r'<(/?)([A-Za-z][\w:-]*)((?:[^>"\x27]|"[^"]*"|\x27[^\x27]*\x27)*?)(/?)>').allMatches(text)) {
    final what = tag[2]!.toLowerCase(), ends = tag[1] == '/', alone = tag[4] == '/';
    if (_unseen.contains(what)) {
      if (ends) {
        if (skipped.isNotEmpty) skipped.removeLast();
      } else if (!alone) {
        skipped.add(what);
      }
      if (!ends && what.endsWith('gradient')) notes.add('gradients became one colour each');
      if (!ends && (what == 'mask' || what == 'clippath')) notes.add('masks and clips were left out');
      continue;
    }
    if (skipped.isNotEmpty) continue;
    if (what == 'g' || what == 'svg' || what == 'a') {
      if (ends) {
        if (stack.length > 1) stack.removeLast();
        continue;
      }
    } else if (ends) {
      continue;
    }
    final own = {for (final a in RegExp(r'([\w:-]+)\s*=\s*(?:"([^"]*)"|\x27([^\x27]*)\x27)').allMatches(tag[3]!)) a[1]!: a[2] ?? a[3]!}, up = stack.last;
    final look = {...up.look};
    final mine = {...own, for (final c in (own['class'] ?? '').split(' ')) ...?css[c], ..._style(own['style'] ?? '')};
    for (final k in _passed) {
      if (mine[k] case final v? when v != 'inherit') look[k] = v;
    }
    look['opacity'] = '${_num(up.look['opacity'], 1) * _num(mine['opacity'], 1)}';
    if (mine['display'] == 'none' || mine['visibility'] == 'hidden') look['opacity'] = '0';
    final grid = up.grid * _Grid.read(own['transform'] ?? '');
    if (what == 'g' || what == 'svg' || what == 'a') {
      var part = up.part;
      final called = (own['id'] ?? own['inkscape:label'] ?? '').toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_').replaceAll(RegExp(r'^_+|_+$'), '');
      // The outermost groups are layers and frames, not parts of a body.
      if (what == 'g' && called.isNotEmpty && !RegExp(r'^(layer|group|frame|vector|svg|g|page|artboard)_?\d*$').hasMatch(called)) names.add(part = called);
      if (!alone) stack.add(_Level(grid, look, part));
      continue;
    }
    if (_num(look['opacity'], 1) == 0) continue;
    final runs = _runs(what, own);
    if (runs == null) {
      if (const {'text', 'image', 'use', 'foreignobject'}.contains(what)) {
        notes.add('${what == 'use' ? 'reused symbols' : '${what}s'} were left out${what == 'text' ? '; turn words into outlines first' : ''}');
      }
      continue;
    }
    final fill = _paint(look['fill'] ?? 'black', look, 'fill-opacity', text), stroke = _paint(look['stroke'] ?? 'none', look, 'stroke-opacity', text);
    if (runs.length > 1 && fill != null && (look['fill-rule'] == 'evenodd' || runs.length > 1)) {
      if (_holed(runs)) notes.add('holes were filled in; draw what shows through them on top');
    }
    // Only the outer runs of a shape with holes are filled.
    for (final (i, run) in runs.indexed) {
      final pts = [for (final p in run.points) (at: grid.at(p.x, p.y), corner: p.corner)];
      if (pts.length < 2) continue;
      if (fill != null && pts.length > 2 && !_inside(runs, i)) shapes.add(Shape(ShapeKind.fill, _outline(pts, true), color: fill, part: up.part));
      if (stroke != null) {
        final wide = _num(look['stroke-width'], 1) * grid.scale;
        if (run.closed && pts.length > 2) {
          shapes.add(Shape(ShapeKind.line, _outline(pts, true), color: stroke, width: wide, part: up.part));
        } else {
          shapes.add(Shape(ShapeKind.line, _outline(pts, false), color: stroke, width: wide, part: up.part));
        }
      }
    }
  }
  final box = boundsOf(shapes);
  if (box == null) throw const FormatException('there are no shapes in this SVG');
  final k = 260 / m.max(1e-6, m.max(box.w, box.h)), mid = box.middle;
  for (final s in shapes) {
    s.transform(sx: k, sy: k, about: mid, dx: 150 - mid.x, dy: 150 - mid.y);
  }
  // A shape that is the whole picture's background is not part of a sticker.
  final art = Art(name, shapes: shapes), script = art.script;
  for (final n in names) {
    final b = boundsOf(shapes.where((s) => s.part == n));
    if (b == null) continue;
    // It turns where it meets the rest: the end nearest the middle.
    double near(double lo, double hi) => 150 < lo + (hi - lo) * .3 ? lo + (hi - lo) * .12 : (150 > hi - (hi - lo) * .3 ? hi - (hi - lo) * .12 : (lo + hi) / 2);
    script.parts.add(Part(n, near(b.l, b.r), near(b.t, b.b)));
  }
  if (shapes.length > 80) notes.add('${shapes.length} shapes is a lot for a sticker; join some to keep it quick');
  return (art: art, notes: notes.toList());
}

const _unseen = {'defs', 'style', 'clippath', 'mask', 'lineargradient', 'radialgradient', 'pattern', 'filter', 'symbol', 'metadata', 'title', 'desc', 'marker'};
const _passed = ['fill', 'stroke', 'stroke-width', 'fill-opacity', 'stroke-opacity', 'fill-rule', 'color'];

class _Level {
  _Level(this.grid, this.look, this.part);
  final _Grid grid;
  final Map<String, String> look;
  final String? part;
}

Map<String, String> _style(String s) => {
  for (final p in s.split(';'))
    if (p.indexOf(':') case final i when i > 0) p.substring(0, i).trim().toLowerCase(): p.substring(i + 1).replaceAll('!important', '').trim(),
};

double _num(String? s, double or) =>
    s == null ? or : (double.tryParse(RegExp(r'[-+]?(\d+\.?\d*|\.\d+)([eE][-+]?\d+)?').firstMatch(s)?[0] ?? '') ?? or) / (s.trim().endsWith('%') ? 100 : 1);

/// A matrix as SVG writes it.
class _Grid {
  const _Grid(this.a, this.b, this.c, this.d, this.e, this.f);
  final double a, b, c, d, e, f;
  Spot at(double x, double y) => (x: a * x + c * y + e, y: b * x + d * y + f);
  double get scale => m.sqrt((a * d - b * c).abs());
  _Grid operator *(_Grid o) => _Grid(a * o.a + c * o.b, b * o.a + d * o.b, a * o.c + c * o.d, b * o.c + d * o.d, a * o.e + c * o.f + e, b * o.e + d * o.f + f);

  static _Grid read(String s) {
    var g = const _Grid(1, 0, 0, 1, 0, 0);
    for (final t in RegExp(r'(\w+)\s*\(([^)]*)\)').allMatches(s)) {
      final v = _numbers(t[2]!);
      double n(int i, [double or = 0]) => i < v.length ? v[i] : or;
      _Grid turn(double deg) => _Grid(m.cos(deg * m.pi / 180), m.sin(deg * m.pi / 180), -m.sin(deg * m.pi / 180), m.cos(deg * m.pi / 180), 0, 0);
      g *= switch (t[1]) {
        'matrix' => _Grid(n(0, 1), n(1), n(2), n(3, 1), n(4), n(5)),
        'translate' => _Grid(1, 0, 0, 1, n(0), n(1)),
        'scale' => _Grid(n(0, 1), 0, 0, n(1, n(0, 1)), 0, 0),
        'rotate' => _Grid(1, 0, 0, 1, n(1), n(2)) * turn(n(0)) * _Grid(1, 0, 0, 1, -n(1), -n(2)),
        'skewX' => _Grid(1, 0, m.tan(n(0) * m.pi / 180), 1, 0, 0),
        'skewY' => _Grid(1, m.tan(n(0) * m.pi / 180), 0, 1, 0, 0),
        _ => const _Grid(1, 0, 0, 1, 0, 0),
      };
    }
    return g;
  }
}

List<double> _numbers(String s) => [for (final n in RegExp(r'[-+]?(\d+\.?\d*|\.\d+)([eE][-+]?\d+)?').allMatches(s)) double.parse(n[0]!)];

String? _paint(String s, Map<String, String> look, String alpha, String all, [int deep = 0]) {
  s = s.trim();
  if (s == 'none' || s == 'transparent' || deep > 3) return null;
  if (s == 'currentColor') return _paint(look['color'] ?? 'black', look, alpha, all, deep + 1);
  if (RegExp(r'^url\(["\x27]?#([^)"\x27]+)').firstMatch(s) case final url?) {
    // The middle one of its colours stands for a gradient.
    final id = RegExp.escape(url[1]!), body = RegExp('<(\\w+Gradient)[^>]*id=["\']$id["\'][^>]*?(?:/>|>([\\s\\S]*?)</\\1>)').firstMatch(all);
    if (body == null) return null;
    final stops = [for (final c in RegExp(r'stop-color\s*[:=]\s*["\x27]?([^;"\x27/>]+)').allMatches(body[2] ?? '')) c[1]!.trim()];
    if (stops.isEmpty) {
      final other = RegExp(r'href=["\x27](#[^"\x27]+)').firstMatch(body[0]!);
      return other == null ? null : _paint('url(${other[1]})', look, alpha, all, deep + 1);
    }
    return _paint(stops[stops.length ~/ 2], look, alpha, all, deep + 1);
  }
  String two(num v) => v.round().clamp(0, 255).toRadixString(16).padLeft(2, '0');
  var clear = 1.0;
  final String hex;
  if (s.startsWith('#')) {
    final h = s.substring(1).toLowerCase(), long = h.length < 6 ? h.split('').map((c) => c + c).join() : h;
    if (!RegExp(r'^[0-9a-f]{6}([0-9a-f]{2})?$').hasMatch(long)) return '111113';
    hex = long.substring(0, 6);
    if (long.length == 8) clear = int.parse(long.substring(6), radix: 16) / 255;
  } else if (s.startsWith('rgb')) {
    final v = [for (final p in s.substring(s.indexOf('(') + 1).split(RegExp(r'[\s,/)]+')).where((p) => p.isNotEmpty)) p];
    if (v.length < 3) return '111113';
    hex = [for (final p in v.take(3)) two(p.endsWith('%') ? _num(p, 0) * 255 : _num(p, 0))].join();
    if (v.length > 3) clear = _num(v[3], 1);
  } else {
    hex = _named[s.toLowerCase()] ?? '111113';
  }
  final a = (clear * _num(look[alpha], 1) * _num(look['opacity'], 1)).clamp(0, 1);
  return a == 0 ? null : hex + (a > .995 ? '' : two(a * 255));
}

const _named = {
  ...{'black': '000000', 'white': 'ffffff', 'red': 'ff0000', 'green': '008000', 'blue': '0000ff', 'yellow': 'ffff00', 'orange': 'ffa500', 'purple': '800080', 'pink': 'ffc0cb'},
  ...{'gray': '808080', 'grey': '808080', 'brown': 'a52a2a', 'gold': 'ffd700', 'silver': 'c0c0c0', 'navy': '000080', 'teal': '008080', 'cyan': '00ffff', 'magenta': 'ff00ff'},
  ...{
    'lime': '00ff00',
    'maroon': '800000',
    'olive': '808000',
    'coral': 'ff7f50',
    'salmon': 'fa8072',
    'tomato': 'ff6347',
    'skyblue': '87ceeb',
    'violet': 'ee82ee',
    'beige': 'f5f5dc',
  },
};

typedef _Dot = ({double x, double y, bool corner});
typedef _Run = ({List<_Dot> points, bool closed});

/// The points of any SVG shape, or null when [what] is none.
List<_Run>? _runs(String what, Map<String, String> a) {
  double n(String k) => _num(a[k], 0);
  switch (what) {
    case 'path':
      return _path(a['d'] ?? '');
    case 'rect':
      final x = n('x'), y = n('y'), w = n('width'), h = n('height'), r = m.min(m.max(n('rx'), n('ry')), m.min(w, h) / 2);
      if (w <= 0 || h <= 0) return const [];
      if (r <= 0) return _path('M$x ${y}h${w}v${h}h${-w}Z');
      return _path(
        'M${x + r} ${y}H${x + w - r}A$r $r 0 0 1 ${x + w} ${y + r}V${y + h - r}A$r $r 0 0 1 ${x + w - r} ${y + h}H${x + r}A$r $r 0 0 1 $x ${y + h - r}V${y + r}A$r $r 0 0 1 ${x + r} ${y}Z',
      );
    case 'circle' || 'ellipse':
      final x = n('cx'), y = n('cy'), rx = what == 'circle' ? n('r') : n('rx'), ry = what == 'circle' ? n('r') : n('ry');
      if (rx <= 0 || ry <= 0) return const [];
      return [
        (points: [for (var i = 0; i < 12; i++) (x: x + rx * m.cos(i * m.pi / 6), y: y + ry * m.sin(i * m.pi / 6), corner: false)], closed: true),
      ];
    case 'line':
      return [
        (points: [(x: n('x1'), y: n('y1'), corner: true), (x: n('x2'), y: n('y2'), corner: true)], closed: false),
      ];
    case 'polygon' || 'polyline':
      final v = _numbers(a['points'] ?? '');
      return [
        (points: [for (var i = 0; i + 1 < v.length; i += 2) (x: v[i], y: v[i + 1], corner: true)], closed: what == 'polygon'),
      ];
  }
  return null;
}

/// Follows a path, keeping the ends of its pieces and a few points between.
List<_Run> _path(String d) {
  final out = <_Run>[], words = RegExp(r'[MmLlHhVvCcSsQqTtAaZz]|[-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?').allMatches(_flags(d)).map((w) => w[0]!).toList();
  var x = 0.0, y = 0.0, sx = 0.0, sy = 0.0, cx = 0.0, cy = 0.0, last = '', i = 0;
  var pts = <_Dot>[];
  // Which way the last piece was heading, to tell a corner from a bend.
  double? heading;
  void end(bool closed) {
    if (pts.length > 1) {
      if (closed && (pts.first.x - pts.last.x).abs() + (pts.first.y - pts.last.y).abs() < 1e-3 * (1 + pts.first.x.abs() + pts.first.y.abs())) {
        final z = pts.removeLast();
        if (!z.corner) pts[0] = z;
      }
      out.add((points: pts, closed: closed));
    }
    pts = [];
    heading = null;
  }

  void leave(double way) {
    if (pts.isEmpty) return;
    final h = heading, off = h == null ? m.pi : ((way - h + 3 * m.pi) % (2 * m.pi) - m.pi).abs();
    if (off < .3) pts.last = (x: pts.last.x, y: pts.last.y, corner: false);
  }

  void line(double tx, double ty) {
    if (tx == x && ty == y) return;
    final way = m.atan2(ty - y, tx - x);
    leave(way);
    // A straight side stays straight only between corners.
    if (pts.isNotEmpty) pts.last = (x: pts.last.x, y: pts.last.y, corner: true);
    pts.add((x: tx, y: ty, corner: true));
    heading = null;
    (x, y) = (tx, ty);
  }

  void cubic(double x1, double y1, double x2, double y2, double tx, double ty) {
    final fx = x, fy = y;
    double out0(double a, double b, double c, double d) => a != 0 || b != 0 ? m.atan2(b, a) : m.atan2(d, c);
    leave(out0(x1 - fx, y1 - fy, x2 - fx, y2 - fy));
    double at(double a, double b, double c, double d, double t) => (1 - t) * (1 - t) * (1 - t) * a + 3 * (1 - t) * (1 - t) * t * b + 3 * (1 - t) * t * t * c + t * t * t * d;
    for (final t in const [.25, .5, .75]) {
      pts.add((x: at(fx, x1, x2, tx, t), y: at(fy, y1, y2, ty, t), corner: false));
    }
    pts.add((x: tx, y: ty, corner: true));
    heading = out0(tx - x2, ty - y2, tx - x1, ty - y1);
    (x, y, cx, cy) = (tx, ty, x2, y2);
  }

  while (i < words.length) {
    var c = words[i];
    if (RegExp(r'[A-Za-z]').hasMatch(c)) {
      i++;
    } else {
      c = last == 'M' ? 'L' : (last == 'm' ? 'l' : last);
      if (c.isEmpty || c == 'Z' || c == 'z') break;
    }
    final rel = c == c.toLowerCase(), was = last.toUpperCase();
    double n() => i < words.length ? double.tryParse(words[i++]) ?? 0 : 0;
    double nx() => n() + (rel ? x : 0);
    double ny() => n() + (rel ? y : 0);
    last = c;
    switch (c.toUpperCase()) {
      case 'M':
        end(false);
        final tx = nx(), ty = ny();
        (x, y, sx, sy) = (tx, ty, tx, ty);
        pts = [(x: x, y: y, corner: true)];
      case 'L':
        final tx = nx(), ty = ny();
        line(tx, ty);
      case 'H':
        line(nx(), y);
      case 'V':
        line(x, ny());
      case 'C':
        final x1 = nx(), y1 = ny(), x2 = nx(), y2 = ny(), tx = nx(), ty = ny();
        cubic(x1, y1, x2, y2, tx, ty);
      case 'S':
        final x1 = 'CS'.contains(was) && was.isNotEmpty ? 2 * x - cx : x, y1 = 'CS'.contains(was) && was.isNotEmpty ? 2 * y - cy : y, x2 = nx(), y2 = ny(), tx = nx(), ty = ny();
        cubic(x1, y1, x2, y2, tx, ty);
      case 'Q' || 'T':
        final more = c.toUpperCase() == 'T', smooth = was == 'Q' || was == 'T';
        final qx = more ? (smooth ? 2 * x - cx : x) : nx(), qy = more ? (smooth ? 2 * y - cy : y) : ny(), tx = nx(), ty = ny();
        cubic(x + (qx - x) * 2 / 3, y + (qy - y) * 2 / 3, tx + (qx - tx) * 2 / 3, ty + (qy - ty) * 2 / 3, tx, ty);
        (cx, cy) = (qx, qy);
      case 'A':
        final rx = n().abs(), ry = n().abs(), tilt = n() * m.pi / 180, large = n() != 0, sweep = n() != 0, tx = nx(), ty = ny();
        _arc(x, y, rx, ry, tilt, large, sweep, tx, ty, cubic, line);
      case 'Z':
        if ((x - sx).abs() + (y - sy).abs() > 1e-6) line(sx, sy);
        end(true);
        (x, y) = (sx, sy);
        // Drawing may go on from here without a new M.
        if (i < words.length && words[i].toUpperCase() != 'M') pts = [(x: x, y: y, corner: true)];
    }
  }
  end(false);
  return out;
}

/// The two flags of an arc may be glued to what follows: `a5 5 0 0110 10`.
String _flags(String d) => d.replaceAllMapped(RegExp(r'([Aa])([^A-Za-z]*(?:[eE][-+]?\d+[^A-Za-z]*)*)'), (a) {
  final s = a[2]!, out = StringBuffer(a[1]!), number = RegExp(r'[\s,]*([-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?)'), flag = RegExp(r'[\s,]*([01])');
  for (var at = 0, k = 0; at < s.length; k++) {
    final hit = (k % 7 == 3 || k % 7 == 4 ? flag : number).matchAsPrefix(s, at);
    if (hit == null) break;
    out.write(' ${hit[1]}');
    at = hit.end;
  }
  return '$out ';
});

void _arc(
  double x,
  double y,
  double rx,
  double ry,
  double tilt,
  bool large,
  bool sweep,
  double tx,
  double ty,
  void Function(double, double, double, double, double, double) cubic,
  void Function(double, double) line,
) {
  if (rx == 0 || ry == 0) return line(tx, ty);
  if (x == tx && y == ty) return;
  final cos = m.cos(tilt), sin = m.sin(tilt), dx = (x - tx) / 2, dy = (y - ty) / 2, u = cos * dx + sin * dy, v = -sin * dx + cos * dy;
  final grow = m.sqrt(m.max(1, u * u / (rx * rx) + v * v / (ry * ry)));
  rx *= grow;
  ry *= grow;
  final under = rx * rx * v * v + ry * ry * u * u, k = m.sqrt(m.max(0, (rx * rx * ry * ry - under) / under)) * (large == sweep ? -1 : 1);
  final cu = k * rx * v / ry, cv = -k * ry * u / rx, cx = cos * cu - sin * cv + (x + tx) / 2, cy = sin * cu + cos * cv + (y + ty) / 2;
  final from = m.atan2((v - cv) / ry, (u - cu) / rx);
  var by = m.atan2((-v - cv) / ry, (-u - cu) / rx) - from;
  if (sweep && by < 0) by += 2 * m.pi;
  if (!sweep && by > 0) by -= 2 * m.pi;
  final n = m.max(1, (by.abs() / (m.pi / 2) - 1e-6).ceil()), step = by / n, h = 4 / 3 * m.tan(step / 4);
  Spot at(double p, double q) => (x: cx + rx * p * cos - ry * q * sin, y: cy + rx * p * sin + ry * q * cos);
  for (var i = 0; i < n; i++) {
    final a = from + step * i,
        b = a + step,
        p = at(m.cos(a) - h * m.sin(a), m.sin(a) + h * m.cos(a)),
        q = at(m.cos(b) + h * m.sin(b), m.sin(b) - h * m.cos(b)),
        z = at(m.cos(b), m.sin(b));
    cubic(p.x, p.y, q.x, q.y, i == n - 1 ? tx : z.x, i == n - 1 ? ty : z.y);
  }
}

Outline _outline(List<({Spot at, bool corner})> pts, bool closed) {
  if (pts.every((p) => p.corner)) return Outline.through(closed ? 'P' : 'L', [for (final p in pts) Knot(p.at.x, p.at.y)]);
  return Outline.through(closed ? 'S' : 'C', [for (final p in pts) Knot(p.at.x, p.at.y, corner: p.corner)]);
}

/// Whether run [i] lies in another one, and so is a hole in it.
bool _inside(List<_Run> runs, int i) {
  final p = runs[i].points.first;
  var within = 0;
  for (final (j, r) in runs.indexed) {
    if (j == i) continue;
    var odd = false;
    final q = r.points;
    for (var a = 0, b = q.length - 1; a < q.length; b = a++) {
      if ((q[a].y > p.y) != (q[b].y > p.y) && p.x < (q[b].x - q[a].x) * (p.y - q[a].y) / (q[b].y - q[a].y) + q[a].x) odd = !odd;
    }
    if (odd) within++;
  }
  return within.isOdd;
}

bool _holed(List<_Run> runs) => [for (var i = 0; i < runs.length; i++) _inside(runs, i)].contains(true);
