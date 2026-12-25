import 'dart:math' as m;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:wobbo_core/wobbo_core.dart';

/// One vector drawing in the sticker format, ready to paint. See FORMAT.md.
class Drawing {
  /// Makes [art] ready to paint. Later changes to [art] are not seen.
  Drawing(Art art)
    : name = art.name,
      width = art.width,
      height = art.height,
      moods = art.moods,
      states = art.states,
      script = art.script.copy(),
      _shapes = [for (final s in art.shapes) s.copy()];

  final String name;

  /// The drawing's own size; paths use these units.
  final double width, height;

  /// Every state its shapes know. [states] adds those that need no shapes of
  /// their own, like asleep.
  final Set<String> moods, states;

  /// What its states do, what moves, and what leads where.
  final Script script;
  final List<Shape> _shapes;

  late final List<_Op> _ops = [for (final s in _shapes) _Op(s)];

  /// Everything it covers, hats and earrings included, without a border.
  /// How far down its square box it ends: 1 is the lower edge. To stand a
  /// [Sticker] on something, put this part of its size there.
  late final double feet = (.5 + (bounds.bottom - height / 2) * m.min(1 / width, 1 / height)).clamp(.4, 1.0);

  late final Rect bounds = () {
    Rect? r;
    for (final o in _ops) {
      if (o.kind == ShapeKind.clip) continue;
      final b = o.path.getBounds().inflate(o.kind == ShapeKind.line || o.kind == ShapeKind.dash ? o.width / 2 : 0);
      r = r?.expandToInclude(b) ?? b;
    }
    return r ?? Rect.fromLTWH(0, 0, width, height);
  }();

  /// The white of every eye, back to front: where to zoom in for a portrait.
  late final List<Rect> eyes = [
    for (final o in _ops)
      if (o.kind == ShapeKind.eye) o.path.getBounds(),
  ];

  /// The colour round its eyes, which is its skin or its fur. Null without eyes.
  late final Color? skin = () {
    if (eyes.isEmpty) return null;
    Color? on;
    for (final o in _ops) {
      if (o.kind == ShapeKind.eye) break;
      if (o.kind == ShapeKind.fill && o.path.contains(eyes.first.center)) on = o.color;
    }
    return on;
  }();

  /// Reads every drawing in [source].
  ///
  /// Throws a [StickerFormatException] naming the line when something is wrong.
  static List<Drawing> parse(String source) => [for (final a in Art.parse(source)) Drawing(a)];

  static final _fill = Paint();
  static final _stroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  /// The shapes between two eyes or two parts are recorded once per look, so
  /// that a blink or a wave replays pictures instead of walking every shape.
  final Map<Object, List<_Layer>> _recorded = {};
  static const _kept = 8;

  /// Paints in the drawing's own units.
  ///
  /// [mood] is the state. The eyes look towards [gaze] (radians: 0 right, pi/2
  /// down), from [reach] 0, straight ahead, to 1, fully aside. [blink] goes from
  /// 0 open to 1 shut. [lids] says how open each eye is, as [StateRule.left]
  /// does; by default as the state wants. [poses] moves the parts.
  /// [border] is the white die-cut margin and [edge] the thin line round it.
  /// [tint] recolours the dark parts, for icons.
  void paint(
    Canvas canvas, {
    String? mood,
    double gaze = 0,
    double reach = 0,
    double blink = 0,
    (double left, double right)? lids,
    Map<String, Pose> poses = const {},
    double border = 0,
    Color borderColor = const Color(0xFFFFFFFF),
    Color? edge = const Color(0xFFE2E2E8),
    Color? tint,
  }) {
    border = (border * 4).round() / 4;
    final state = mood ?? script.start ?? 'calm', face = faceOf(state, moods, script);
    if (lids == null) {
      final rule = script.rule(state);
      lids = (rule.left ?? 1, rule.right ?? 1);
    }
    final key = (face, border, borderColor, edge, tint);
    final layers = _recorded.remove(key) ?? _record(face, border, borderColor, edge, tint);
    if (_recorded.length >= _kept) _free(_recorded.remove(_recorded.keys.first)!);
    _recorded[key] = layers;
    var eyes = 0;
    for (final l in layers) {
      final pose = poses[l.part], at = pose == null ? null : script.part(l.part);
      if (at != null) {
        canvas
          ..save()
          ..translate(at.x + pose!.x, at.y + pose.y)
          ..rotate(pose.turn)
          ..scale(pose.size * pose.wide, pose.size * pose.tall)
          ..translate(-at.x, -at.y);
      }
      if (l.eye case final eye?) {
        _eye(canvas, eye, gaze - (pose?.turn ?? 0), reach, m.min((eyes++).isEven ? lids.$1 : lids.$2, 1 - blink));
      } else {
        canvas.drawPicture(l.picture!);
      }
      if (at != null) canvas.restore();
    }
  }

  static void _free(List<_Layer> layers) {
    for (final l in layers) {
      l.picture?.dispose();
    }
  }

  /// Frees the recordings now rather than when the garbage collector finds
  /// them. Only worth calling when drawings come and go by the hundred, as in an
  /// editor. The drawing can still be painted afterwards.
  void dispose() {
    _recorded.values.forEach(_free);
    _recorded.clear();
  }

  List<_Layer> _record(String mood, double border, Color white, Color? edge, Color? tint) {
    final layers = <_Layer>[];
    ui.PictureRecorder? rec;
    late Canvas c;
    String? part;
    void cut() {
      if (rec != null) layers.add(_Layer(part, picture: rec!.endRecording()));
      rec = null;
    }

    /// Starts a new recording whenever another part begins.
    void on(String? p) {
      if (rec != null && p == part) return;
      cut();
      part = p;
      c = Canvas(rec = ui.PictureRecorder());
    }

    if (border > 0) {
      final outlines = [
        for (final p in {null, ..._ops.map((o) => o.part)}) (p, _outline(mood, p)),
      ];
      for (final (w, col) in [if (edge != null) (border * 2 + 3.2, edge), (border * 2, white)]) {
        for (final (p, (body, lines)) in outlines) {
          if (body == null && lines.isEmpty) continue;
          on(p);
          _stroke
            ..color = col
            ..strokeWidth = w;
          if (body != null) c.drawPath(body, _stroke);
          for (final o in lines) {
            _stroke.strokeWidth = w + o.width;
            c.drawPath(o.path, _stroke);
          }
        }
      }
    }
    void draw(_Op o) {
      if (!o.shows(mood)) return;
      switch (o.kind) {
        case ShapeKind.fill:
          _fill.color = tint != null && o.color.computeLuminance() < .5 ? tint : o.color;
          c.drawPath(o.path, _fill);
        case ShapeKind.line || ShapeKind.dash:
          _stroke
            ..color = tint ?? o.color
            ..strokeWidth = o.width;
          c.drawPath(o.path, _stroke);
        case ShapeKind.clip:
          c.save();
          c.clipPath(o.path);
          o.inside.forEach(draw);
          c.restore();
        case ShapeKind.eye:
      }
    }

    for (final o in _ops) {
      if (!o.shows(mood)) continue;
      if (o.kind == ShapeKind.eye) {
        cut();
        layers.add(_Layer(o.part, eye: o));
      } else {
        on(o.part);
        draw(o);
      }
    }
    cut();
    return layers;
  }

  /// The outer edge of all the filled shapes of a part as one path, and the
  /// strokes. One line round the whole costs the GPU far less than one round
  /// every shape.
  (Path?, List<_Op>) _outline(String mood, String? part) {
    Path? join(Path? body, bool Function(_Op) which) {
      for (final o in _ops) {
        if (o.outlined && o.part == part && o.kind != ShapeKind.line && which(o)) body = Path.combine(PathOperation.union, body ?? Path(), o.path);
      }
      return body;
    }

    final (always, looks) = _bodies[part] ??= (join(null, (o) => o.always), {});
    return (
      looks[mood] ??= join(always, (o) => !o.always && o.shows(mood)),
      [
        for (final o in _ops)
          if (o.outlined && o.part == part && o.kind == ShapeKind.line && o.shows(mood)) o,
      ],
    );
  }

  /// The joined outlines of each part: what always shows, then by state.
  final Map<String?, (Path?, Map<String, Path?>)> _bodies = {};

  static void _eye(Canvas c, _Op o, double gaze, double reach, double open) {
    final Outline(:x, :y, a: rx, b: ry, c: tilt) = o.outline;
    final pupil = o.pupil;
    c.save();
    c.translate(x, y);
    c.rotate(tilt * m.pi / 180);
    if (open < .08) {
      final h = ry * .84 * (open < 0 ? m.max(-1, 1 + 2 * open) : 1);
      _stroke
        ..color = const Color(0xFF241A1C)
        ..strokeWidth = rx * .34;
      c
        ..drawPath(
          Path()
            ..moveTo(-rx, 0)
            ..quadraticBezierTo(0, h, rx, 0),
          _stroke,
        )
        ..restore();
      return;
    }
    c.scale(1, open);
    final white = Rect.fromCenter(center: Offset.zero, width: rx * 2, height: ry * 2);
    _fill.color = const Color(0xFFFFFFFF);
    c.drawOval(white, _fill);
    c.clipPath(Path()..addOval(white));
    final a = gaze - tilt * m.pi / 180;
    final at = Offset(m.cos(a) * (rx - pupil * .7), m.sin(a) * (ry - pupil * .7)) * reach;
    _fill.color = const Color(0xFF241A1C);
    c.drawCircle(at, pupil, _fill);
    _fill.color = const Color(0xFFFFFFFF);
    c.drawCircle(at + Offset(pupil * .32, -pupil * .36), pupil * .26, _fill);
    c.restore();
  }

  /// A path written in the format, for shapes used straight from code.
  static Path path(String s) => pathOf(Outline.parse(s));

  /// The path an [Outline] draws.
  static Path pathOf(Outline o) {
    switch (o.kind) {
      case 'E':
        final oval = Path()..addOval(Rect.fromCenter(center: Offset.zero, width: o.a * 2, height: o.b * 2)), t = o.c * m.pi / 180, c = m.cos(t), s = m.sin(t);
        return oval.transform(Float64List.fromList([c, s, 0, 0, -s, c, 0, 0, 0, 0, 1, 0, o.x, o.y, 0, 1]));
      case 'R':
        return Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(o.x, o.y, o.a, o.b), Radius.circular(o.c)));
    }
    final p = Path();
    for (final s in o.steps) {
      switch (s) {
        case MoveStep():
          p.moveTo(s.x, s.y);
        case LineStep():
          p.lineTo(s.x, s.y);
        case CubicStep():
          p.cubicTo(s.x1, s.y1, s.x2, s.y2, s.x, s.y);
        case CloseStep():
          p.close();
      }
    }
    return p;
  }
}

/// How far a part is from where it was drawn.
class Pose {
  const Pose({this.turn = 0, this.x = 0, this.y = 0, this.size = 1, this.wide = 1, this.tall = 1});

  /// In radians, round the part's own point.
  final double turn;
  final double x, y, size, wide, tall;
}

class _Layer {
  _Layer(this.part, {this.picture, this.eye});
  final String? part;
  final ui.Picture? picture;
  final _Op? eye;
}

class _Op {
  _Op(Shape s, {bool clipped = false})
    : kind = s.kind,
      _shape = Shape(s.kind, s.outline, mood: s.mood),
      part = s.part,
      color = _color(s.color),
      width = s.width,
      pupil = s.pupil,
      outline = s.outline.copy(),
      path = s.kind == ShapeKind.dash ? _dashed(Drawing.pathOf(s.outline), s.on, s.off) : Drawing.pathOf(s.outline),
      inside = [for (final i in s.inside) _Op(i, clipped: true)],
      outlined = !clipped && (s.kind == ShapeKind.fill || s.kind == ShapeKind.line);

  final ShapeKind kind;
  final Shape _shape;
  final String? part;
  final Color color;
  final double width, pupil;
  final Outline outline;
  final Path path;
  final List<_Op> inside;

  final bool outlined;

  bool shows(String now) => _shape.shows(now);
  bool get always => _shape.mood == null;

  static Color _color(String s) {
    final v = int.parse(s, radix: 16);
    return s.length == 6 ? Color(0xFF000000 | v) : Color((v >> 8) | ((v & 0xFF) << 24));
  }

  static Path _dashed(Path p, double on, double off) {
    final out = Path();
    for (final k in p.computeMetrics()) {
      for (var s = 0.0; s < k.length; s += on + off) {
        out.addPath(k.extractPath(s, m.min(s + on, k.length)), Offset.zero);
      }
    }
    return out;
  }
}

/// Every drawing the app knows, by name.
///
/// The drawings that come with the package load by themselves the first time a
/// sticker needs one. Await [load] before `runApp` to have them on the first
/// frame, and to add your own.
abstract final class Stickers {
  /// Drawings by name. One that comes with the package stays text until it is
  /// first wanted: an app shows ten of them, not all.
  static final Map<String, Object> _all = {};
  static Future<void>? _builtIn;
  static final _Changes _changes = _Changes();

  /// Told when drawings are added.
  static Listenable get changes => _changes;
  static Iterable<String> get names => _all.keys;
  static Drawing? find(String name) => switch (_all[name]) {
    final String text => _all[name] = Drawing.parse(text).single,
    final d => d as Drawing?,
  };

  /// True once the drawings that come with the package have arrived.
  static bool get ready => _ready;
  static bool _ready = false;

  /// Whether a [Sticker] with a name nobody knows stops the app with an error.
  /// By default only while debugging. In a released app it leaves its space empty
  /// and tells [FlutterError.onError], and so your crash reports, once.
  static bool strict = kDebugMode;

  /// Loads the package's own drawings, and any `.sticker` files in [assets].
  static Future<void> load([List<String> assets = const [], AssetBundle? bundle]) async {
    await (_builtIn ??= _loadBuiltIn());
    for (final a in assets) {
      add(await (bundle ?? rootBundle).loadString(a));
    }
  }

  /// The files that come with the package.
  static const files = ['people', 'moments', 'buddies', 'characters', 'things', 'status', 'crypto', 'games', 'learning', 'anime', 'fruit', 'festive'];

  static final _start = RegExp(r'^@(\S+)', multiLine: true);

  static Future<void> _loadBuiltIn() async {
    final texts = await Future.wait([for (final f in files) rootBundle.loadString('packages/wobbo/assets/$f.sticker')]);
    for (final t in texts) {
      final starts = [..._start.allMatches(t)];
      for (final (i, at) in starts.indexed) {
        _all.putIfAbsent(at[1]!, () => t.substring(at.start, i + 1 < starts.length ? starts[i + 1].start : null));
      }
    }
    _ready = true;
    _changes.tell();
  }

  /// Adds drawings from text: a file, an editor export, a download.
  static void add(String source) {
    for (final d in Drawing.parse(source)) {
      _all[d.name] = d;
    }
    _changes.tell();
  }
}

/// The one of [known] that [word] was probably meant to be, if any is near.
String? closest(String word, Iterable<String> known) {
  int apart(String a, String b) {
    var row = [for (var i = 0; i <= b.length; i++) i];
    for (var i = 1; i <= a.length; i++) {
      final next = [i];
      for (var j = 1; j <= b.length; j++) {
        next.add(m.min(m.min(next[j - 1], row[j]) + 1, row[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1)));
      }
      row = next;
    }
    return row.last;
  }

  String? best;
  var least = m.max(1, word.length ~/ 3) + 1;
  for (final k in known) {
    final d = apart(word.toLowerCase(), k);
    if (d < least) (best, least) = (k, d);
  }
  return best;
}

class _Changes extends ChangeNotifier {
  void tell() => notifyListeners();
}
