import 'dart:js_interop';
import 'dart:math' as m;

import 'package:web/web.dart';
import 'package:wobbo_core/wobbo_core.dart';

/// package:web says these are whole numbers, but browsers send fractions.
extension Exact on PointerEvent {
  @JS('clientX')
  external double get atX;
  @JS('clientY')
  external double get atY;
}

double get now => window.performance.now() / 1000;
bool get calm => window.matchMedia('(prefers-reduced-motion: reduce)').matches;

/// The spring of the wobbo package.
class Spring {
  Spring(this.x, this.response, this.damping) : target = x;
  double response, damping;
  double x, target, v = 0;

  bool get settled => x == target && v == 0;

  void step(double dt) {
    if (settled) return;
    final d = x - target;
    if (d.abs() < 1e-4 && v.abs() < 1e-3) {
      x = target;
      v = 0;
      return;
    }
    final z = calm ? 1.0 : damping, w = 2 * m.pi / response;
    final double off;
    if (z < .9999) {
      final wd = w * m.sqrt(1 - z * z), e = m.exp(-z * w * dt), b = (v + z * w * d) / wd, c = m.cos(wd * dt), s = m.sin(wd * dt);
      off = e * (d * c + b * s);
      v = -z * w * off + e * wd * (b * c - d * s);
    } else {
      final e = m.exp(-w * dt), b = v + w * d;
      off = (d + b * dt) * e;
      v = b * e - w * off;
    }
    x = target + off;
  }
}

class _Fly {
  _Fly(this.bits, this.since) : weight = Spring(1, .3, 1);
  final Bits bits;
  final double since;
  final Spring weight;
}

typedef _Pose = ({double turn, double x, double y, double wide, double tall});

class _Play {
  _Play(this.move, this.since, double weight) : weight = Spring(weight, .35, 1)..target = 1;
  final String move;
  double since;
  final Spring weight;
}

/// One sticker on its own canvas: `StickerLife` and `Drawing` of the wobbo
/// package, for a web page. Keep its numbers the same as theirs.
class Life {
  Life(this.host, Art art) : _art = art {
    canvas = HTMLCanvasElement()..setAttribute('aria-hidden', 'true');
    host.append(canvas);
    show(art);
    _blinkLater();
  }

  static final all = <Life>[];
  static var _frame = 0;
  static var _last = 0.0;

  static void wake() {
    if (_frame != 0) return;
    _last = now;
    _frame = window.requestAnimationFrame(_tick.toJS);
  }

  static void _tick(double _) {
    _frame = 0;
    final t = now, dt = m.min(.05, t - _last);
    _last = t;
    var more = false;
    for (final l in all) {
      if (l._step(dt)) more = true;
    }
    if (more) _frame = window.requestAnimationFrame(_tick.toJS);
  }

  final HTMLElement host;
  late final HTMLCanvasElement canvas;
  void Function(String state)? onState;

  Art _art;
  Art get art => _art;
  String state = 'calm';
  int _visit = 0;
  bool _dirty = true;
  double _gaze = 0;
  final _chance = m.Random();
  final _playing = <_Play>[];
  final _paths = <Shape, Path2D>{};
  final _hop = Spring(0, .36, .42), _tilt = Spring(0, .3, .3), _spin = Spring(0, .8, .72), _flip = Spring(0, .8, .8);
  final _grow = Spring(0, .45, .35), _squash = Spring(0, .36, .3), _blink = Spring(0, .11, 1), _reach = Spring(0, .3, .85);
  final _aimX = Spring(0, .42, .72), _aimY = Spring(0, .42, .72);
  final _left = Spring(1, .18, .8), _right = Spring(1, .18, .8);
  late final _springs = [_hop, _tilt, _spin, _flip, _grow, _squash, _blink, _reach, _aimX, _aimY, _left, _right];

  /// What it was given, before it put on what was chosen.
  late Art _bare = _art;
  final _chosen = <String, String>{};
  final _loose = <String, Spring>{};
  final _arms = <String, Spot>{};
  final _afloat = <_Fly>[];

  void _dress() {
    _art = _bare.dressed(choices: _chosen);
    _paths.clear();
    _arms.clear();
    _dirty = true;
  }

  String? chosen(String choice) => _chosen[choice];

  /// Picks a look for one of the drawing's choices.
  void choose(String choice, String option) {
    _chosen[choice] = option;
    _dress();
    wake();
  }

  void show(Art art) {
    _bare = art;
    _chosen.removeWhere((k, v) => !(art.script.choice(k)?.options.contains(v) ?? false));
    _dress();
    _loose.clear();
    _afloat.clear();
    _playing.clear();
    _values.clear();
    _inputs
      ..clear()
      ..addAll({for (final i in art.script.inputs) i.name: Spring(i.start, .5, .8)});
    _called = art.script.called(_values);
    _enter(home, first: true);
    size();
  }

  void size() {
    final w = host.clientWidth.toDouble(), dpr = m.min(2.0, window.devicePixelRatio), h = w * _art.height / _art.width;
    canvas.width = (w * dpr).round();
    canvas.height = (h * dpr).round();
    _dirty = true;
    wake();
  }

  final _values = <String, double>{};
  final _inputs = <String, Spring>{};
  String? _called;
  String get home => _called ?? _art.script.start ?? 'calm';
  String _rest(String to) => to == (_art.script.start ?? 'calm') ? home : to;

  void set(String input, double value) {
    _inputs[input]!.target = _values[input] = value;
    final called = _art.script.called(_values);
    if (called != _called) {
      _called = called;
      go(home);
    }
    wake();
  }

  void go(String to) {
    if (to != state || _before != null) _enter(to);
  }

  /// Where a show goes back to, while one is on.
  String? _before;

  void perform(String name) {
    final show = _art.script.show(name);
    if (show == null) return;
    final before = _before ?? state;
    void moment(int i) {
      if (i == show.moments.length) return _enter(before);
      _before = before;
      final now = show.moments[i];
      _enter(now.state, during: true);
      if (now.act case final act?) play(act);
      final visit = _visit;
      _after(now.seconds, () {
        if (visit == _visit) moment(i + 1);
      });
    }

    moment(0);
  }

  void _aim() {
    final r = _reach.target, look = r == 0 ? _art.script.rule(state).look : null;
    _aimX.target = look?.x ?? m.cos(_gaze) * r;
    _aimY.target = look?.y ?? m.sin(_gaze) * r;
  }

  void fire(String event) {
    final t = _art.script.answer(event, state);
    if (t == null) return event == 'tap' ? play(Act.hop) : null;
    if (t.show case final name?) return perform(name);
    if (t.to case final to?) _enter(_rest(to));
    if (t.act case final act?) play(act);
  }

  void _enter(String to, {bool first = false, bool during = false}) {
    if (!during) _before = null;
    final visit = ++_visit, rule = _art.script.rule(to);
    state = to;
    _left.target = rule.left ?? 1;
    _right.target = rule.right ?? 1;
    if (first) {
      _left.x = _left.target;
      _right.x = _right.target;
    }
    final on = _art.script.playing(to),
        was = {
          for (final p in _playing)
            if (p.weight.target == 1) p.move,
        };
    for (final p in _playing) {
      p.weight.target = on.contains(p.move) ? 1 : 0;
    }
    for (final move in on) {
      if (_playing.where((p) => p.move == move).firstOrNull case final p?) {
        // A show begins each of its moves at the beginning.
        if (during && !was.contains(move)) p.since = now;
      } else {
        _playing.add(_Play(move, now, first ? 1 : 0));
      }
    }
    for (final a in _afloat) {
      a.weight.target = a.bits.shows(to) ? 1 : 0;
    }
    for (final b in _art.script.bits) {
      if (b.shows(to) && !_afloat.any((a) => a.bits == b && a.weight.target == 1)) _afloat.add(_Fly(b, now));
    }
    _aim();
    if (rule.then case final next? when !during) {
      _after(rule.after, () {
        if (visit != _visit) return;
        _enter(_rest(next));
        if (rule.act case final act?) play(act);
      });
    }
    if (!first) onState?.call(to);
    _dirty = true;
    wake();
  }

  void play(Act act) {
    if (calm) return;
    switch (act) {
      case Act.hop:
        _hop.v += 5;
      case Act.shake:
        _tilt.v += 6;
      case Act.spin:
        _spin.x = m.max(_spin.x - 1, -3);
      case Act.flip:
        _flip.x = m.max(_flip.x - 1, -3);
      case Act.grow:
        _grow.v = 6;
      case Act.squash:
        _squash.v = 7;
    }
    wake();
  }

  void look(double x, double y) {
    final r = canvas.getBoundingClientRect(), dx = x - r.left - r.width / 2, dy = y - r.top - r.height * .45;
    _gaze = m.atan2(dy, dx);
    _reach.target = m.min(1, m.sqrt(dx * dx + dy * dy) / 120);
    _aim();
    _dirty = true;
  }

  void lookAhead() {
    _reach.target = 0;
    _aim();
  }

  static void _after(double seconds, void Function() then) => window.setTimeout(then.toJS, (seconds * 1000).round().toJS);

  void _blinkLater() => _after(1.5 + _chance.nextDouble() * 6, () {
    _blink.target = 1;
    wake();
    _after(.1, () {
      _blink.target = 0;
      wake();
    });
    _blinkLater();
  });

  bool get _moving => !calm && (_playing.isNotEmpty || _afloat.isNotEmpty);

  /// Whether it wants another frame.
  bool _step(double dt) {
    var busy = false;
    for (final s in [..._springs, ..._inputs.values, ..._loose.values, for (final a in _afloat) a.weight, for (final p in _playing) p.weight]) {
      if (s.settled) continue;
      s.step(dt);
      busy = true;
    }
    _playing.removeWhere((p) => p.weight.settled && p.weight.x == 0);
    _afloat.removeWhere((a) => a.weight.settled && a.weight.x == 0);
    if (busy || _dirty || _moving) _paint();
    _dirty = false;
    return busy || _moving;
  }

  Map<String, _Pose> _poses() {
    final to = <String, _Pose>{};
    void add(String part, Way way, double v) {
      final o = to[part] ?? (turn: 0.0, x: 0.0, y: 0.0, wide: 1.0, tall: 1.0), k = m.max(0.0, 1 + v / 100);
      to[part] = (
        turn: o.turn + (way == Way.turn ? v * m.pi / 180 : 0),
        x: o.x + (way == Way.x ? v : 0),
        y: o.y + (way == Way.y ? v : 0),
        wide: o.wide * (way == Way.size || way == Way.wide ? k : 1),
        tall: o.tall * (way == Way.size || way == Way.tall ? k : 1),
      );
    }

    for (final t in _art.script.ties) {
      add(t.part, t.way, t.at(_art.script.input(t.input)!.along(_inputs[t.input]!.x)) - t.way.rest);
    }
    for (final p in _moving ? _playing : const <_Play>[]) {
      for (final t in _art.script.moves) {
        if (t.move == p.move) add(t.part, t.way, (t.at(now - p.since) - t.rest) * p.weight.x);
      }
    }
    if (calm) return to;
    for (final f in _art.script.follows) {
      add(f.part, Way.x, f.x * _aimX.x);
      add(f.part, Way.y, f.y * _aimY.x);
    }
    final script = _art.script, hanging = [...script.swings]..sort((a, b) => script.chain(a.part).length - script.chain(b.part).length);
    for (final s in hanging) {
      final part = script.part(s.part)!, arm = _arms[s.part] ??= armOf(_art.shapes, part), lean = _tilt.x;
      var x = part.x, y = part.y, turn = lean;
      for (final at in script.chain(s.part).reversed.skip(1)) {
        final p = to[at.name];
        if (p == null) continue;
        final u = (x - at.x) * p.wide, v = (y - at.y) * p.tall, cos = m.cos(p.turn), sin = m.sin(p.turn);
        x = at.x + p.x + u * cos - v * sin;
        y = at.y + p.y + u * sin + v * cos;
        turn += p.turn;
      }
      final u = x - _art.width / 2, v = y - _art.height;
      x = _art.width / 2 + u * m.cos(lean) - v * m.sin(lean);
      y = _art.height + u * m.sin(lean) + v * m.cos(lean) - _hop.x * .28 * _art.height;
      final pull = Swing.pull(arm, x - part.x, y - part.y, turn), spring = _loose[s.part] ??= Spring(pull, Swing.response, Swing.damping);
      spring.target = pull;
      add(s.part, Way.turn, s.angle(pull - spring.x));
    }
    return to;
  }

  Path2D _path(Shape s) => _paths[s] ??= Path2D(s.outline.svg.toJS);

  static String _css(String c) => '#$c';

  /// Room round the drawing for its border, hats and hops.
  static const _room = .13;

  void _paint() {
    final c = canvas.getContext('2d') as CanvasRenderingContext2D, w = canvas.width.toDouble(), h = canvas.height.toDouble();
    if (w == 0) return;
    final aw = _art.width, ah = _art.height, k = w * (1 - 2 * _room) / aw, up = _hop.x, poses = _poses();
    c
      ..setTransform(1.toJS, 0, 0, 1, 0, 0)
      ..clearRect(0, 0, w, h)
      ..lineCap = 'round'
      ..lineJoin = 'round'
      ..translate(w / 2, h * (1 - _room) - ah * k * up * .28)
      ..rotate(_tilt.x)
      ..scale(k * (1 - up * .1), k * (1 + up * .16))
      ..scale(1 + _squash.x * .7, 1 - _squash.x)
      ..translate(0, -ah / 2)
      ..rotate(_spin.x * 2 * m.pi)
      ..scale((1 + _grow.x) * m.cos(_flip.x * 2 * m.pi), 1 + _grow.x)
      ..translate(-aw / 2, -ah / 2);

    void posed(String? part, void Function(double turn) draw) {
      if (part == null || poses.isEmpty) return draw(0);
      var turn = 0.0;
      c.save();
      for (final at in _art.script.chain(part)) {
        final p = poses[at.name];
        if (p == null) continue;
        turn += p.turn;
        c
          ..translate(at.x + p.x, at.y + p.y)
          ..rotate(p.turn)
          ..scale(p.wide, p.tall)
          ..translate(-at.x, -at.y);
      }
      draw(turn);
      c.restore();
    }

    final face = _art.face(state), border = (host.clientWidth * .02).clamp(1.5, 5) * w / host.clientWidth / k;
    for (final (wide, color) in [(border * 2 + 3.2, '#e2e2e8'), (border * 2, '#ffffff')]) {
      c.strokeStyle = color.toJS;
      for (final s in _art.shapes) {
        if ((s.kind != ShapeKind.fill && s.kind != ShapeKind.line) || !s.shows(face)) continue;
        posed(s.part, (_) {
          c
            ..lineWidth = wide + (s.stroked ? s.width : 0)
            ..stroke(_path(s));
        });
      }
    }

    void draw(Shape s) {
      if (!s.shows(face)) return;
      switch (s.kind) {
        case ShapeKind.fill:
          c
            ..fillStyle = _css(s.color).toJS
            ..fill(_path(s));
        case ShapeKind.line || ShapeKind.dash:
          c
            ..strokeStyle = _css(s.color).toJS
            ..lineWidth = s.width
            ..setLineDash(
              [
                if (s.kind == ShapeKind.dash) ...[s.on.toJS, s.off.toJS],
              ].toJS,
            )
            ..stroke(_path(s))
            ..setLineDash(<JSNumber>[].toJS);
        case ShapeKind.clip:
          c
            ..save()
            ..clip(_path(s));
          s.inside.forEach(draw);
          c.restore();
        case ShapeKind.eye:
      }
    }

    var eyes = 0;
    final rule = _art.script.rule(state), aside = _reach.x < .02 ? rule.look : null;
    final gaze = aside == null ? _gaze : m.atan2(aside.y, aside.x), reach = aside == null ? _reach.x : m.min(1.0, m.sqrt(aside.x * aside.x + aside.y * aside.y));
    for (final s in _art.shapes) {
      if (!s.shows(face)) continue;
      posed(s.part, (turn) {
        if (s.kind != ShapeKind.eye) return draw(s);
        _eye(c, s, gaze - turn, reach, m.min((eyes++).isEven ? _left.x : _right.x, 1 - _blink.x));
      });
    }
    for (final a in _afloat) {
      final b = a.bits;
      posed(b.on, (_) {
        for (final o in bitsAt(b.kind, calm ? restingTime(b.kind) : now - a.since)) {
          c
            ..save()
            ..globalAlpha = o.alpha * a.weight.x
            ..translate(b.x + o.x * b.size, b.y + o.y * b.size)
            ..rotate(o.turn * m.pi / 180)
            ..scale(o.size * b.size / 100, o.size * b.size / 100)
            ..translate(-50, -50);
          b.kind.looks[o.look].shapes.forEach(draw);
          c.restore();
        }
      });
    }
  }

  static void _eye(CanvasRenderingContext2D c, Shape s, double gaze, double reach, double open) {
    final Outline(:x, :y, a: rx, b: ry, c: tilt) = s.outline;
    final pupil = s.pupil, a = gaze - tilt * m.pi / 180;
    void dot(double x, double y, double r, String color) => c
      ..beginPath()
      ..arc(x, y, r, 0, 2 * m.pi)
      ..fillStyle = color.toJS
      ..fill();
    c
      ..save()
      ..translate(x, y)
      ..rotate(tilt * m.pi / 180);
    if (open < .08) {
      c
        ..beginPath()
        ..moveTo(-rx, 0)
        ..quadraticCurveTo(0, ry * .84 * (open < 0 ? m.max(-1, 1 + 2 * open) : 1), rx, 0)
        ..strokeStyle = '#241a1c'.toJS
        ..lineWidth = rx * .34
        ..stroke()
        ..restore();
      return;
    }
    final ex = m.cos(a) * (rx - pupil * .7) * reach, ey = m.sin(a) * (ry - pupil * .7) * reach;
    c
      ..scale(1, open)
      ..beginPath()
      ..ellipse(0, 0, rx, ry, 0, 0, 2 * m.pi)
      ..fillStyle = '#ffffff'.toJS
      ..fill()
      ..clip();
    dot(ex, ey, pupil, '#241a1c');
    dot(ex + pupil * .32, ey - pupil * .36, pupil * .26, '#ffffff');
    c.restore();
  }
}
