import 'script.dart';

/// A line of sticker art that could not be read.
class StickerFormatException implements Exception {
  StickerFormatException(this.line, this.text, this.problem);

  /// Counted from 1.
  final int line;
  final String text, problem;
  @override
  String toString() => 'Sticker art, line $line: $problem\n  $text';
}

/// One corner or curve point of an [Outline].
class Knot {
  Knot(this.x, this.y, {this.corner = false, this.bulge = .3});
  double x, y;

  /// The curve turns sharply here instead of flowing through.
  bool corner;

  /// How far the bump that starts here swells, in a run of bumps.
  double bulge;
  Knot copy() => Knot(x, y, corner: corner, bulge: bulge);
}

/// A path as written: a letter and its numbers.
class Outline {
  Outline.through(this.kind, this.knots) : x = 0, y = 0, a = 0, b = 0, c = 0;
  Outline.ellipse(this.x, this.y, double rx, double ry, [double tilt = 0]) : kind = 'E', knots = [], a = rx, b = ry, c = tilt;
  Outline.box(this.x, this.y, double width, double height, [double radius = 0]) : kind = 'R', knots = [], a = width, b = height, c = radius;
  Outline._(this.kind, this.knots, this.x, this.y, this.a, this.b, this.c);

  /// S, C, P, L or B, through [knots]; or E or R.
  final String kind;
  final List<Knot> knots;

  /// The middle of an ellipse, or the top left of a rectangle.
  double x, y;

  /// Radii and tilt of an ellipse; width, height and corner radius of a rectangle.
  double a, b, c;

  bool get closed => kind != 'C' && kind != 'L';

  /// The fewest points that still make this kind of path.
  int get least => _least[kind] ?? 0;
  static const _least = {'S': 3, 'C': 2, 'P': 3, 'L': 2, 'B': 3};

  Outline copy() => Outline._(kind, [for (final k in knots) k.copy()], x, y, a, b, c);

  static Outline parse(String s) => _parse(s.trim().split(_space));

  static Outline _parse(List<String> t) {
    final k = t[0], rest = t.skip(1);
    if (k == 'E' || k == 'R') {
      final n = [for (final s in rest) ...s.split(',').map(_number)];
      if (n.length < 4) throw FormatException(k == 'E' ? 'an ellipse is: E x,y rx ry tilt' : 'a rectangle is: R x,y width height radius');
      return Outline._(k, [], n[0], n[1], n[2], n[3], n.length > 4 ? n[4] : 0);
    }
    final least = _least[k];
    if (least == null) throw FormatException('"$k" is not one of S, C, P, L, E, R, B');
    final knots = [
      for (final s in rest)
        if (s.replaceAll('!', '').split(':') case [final xy, ...final bulge])
          if (xy.split(',') case [final x, final y])
            Knot(_number(x), _number(y), corner: s.endsWith('!'), bulge: k == 'B' && bulge.isNotEmpty ? _number(bulge[0]) : .3)
          else
            throw const FormatException('write points as x,y'),
    ];
    if (knots.length < least) throw FormatException('$k needs at least $least points');
    return Outline.through(k, knots);
  }

  String write([int digits = 1]) {
    String n(double v) => _write(v, digits);
    return switch (kind) {
      'E' || 'R' => '$kind ${n(x)},${n(y)} ${n(a)} ${n(b)} ${n(c)}',
      _ => '$kind ${[for (final k in knots) '${n(k.x)},${n(k.y)}${kind == 'B' ? ':${_write(k.bulge, digits + 1)}' : ''}${k.corner && 'SC'.contains(kind) ? '!' : ''}'].join(' ')}',
    };
  }
}

enum ShapeKind { fill, line, dash, clip, eye }

/// One shape of an [Art].
class Shape {
  Shape(this.kind, this.outline, {this.mood, this.color = '111113', this.width = 8, this.on = 14, this.off = 14, this.pupil = 0, this.part, List<Shape>? inside})
    : inside = inside ?? [];

  ShapeKind kind;

  /// Where it is. An eye's outline is its white.
  Outline outline;

  /// The state it belongs to, or null when it always shows. Several are
  /// written `happy,wink`; `!asleep` means in every state but that one.
  String? mood;

  /// The [Part] it moves with, or null. Shapes in a clip move with the clip.
  String? part;

  /// RRGGBB or RRGGBBAA, in lower case. Eyes and clips have none.
  String color;

  /// Of a line or a dashed line.
  double width;

  /// Of a dashed line: how much is drawn, then how much is left out.
  double on, off;
  double pupil;

  /// What shows only inside a clip.
  final List<Shape> inside;

  bool get stroked => kind == ShapeKind.line || kind == ShapeKind.dash;
  bool get coloured => kind == ShapeKind.fill || stroked;

  /// [now] is the state whose face is on: see [Art.face].
  bool shows(String? now) {
    final m = mood;
    if (m == null || m == now) return true;
    if (m.startsWith('!')) return !m.substring(1).split(',').contains(now);
    return m.contains(',') && m.split(',').contains(now);
  }

  Shape copy() => Shape(kind, outline.copy(), mood: mood, color: color, width: width, on: on, off: off, pupil: pupil, part: part, inside: [for (final s in inside) s.copy()]);

  static Shape? _parse(List<String> t) {
    String? mood, part;
    while (t[0].startsWith('?') || t[0].startsWith('~')) {
      final word = t[0].substring(1);
      if (t[0].startsWith('?')) {
        if (word.replaceFirst('!', '').split(',').any((w) => w.isEmpty)) throw const FormatException('name the state right after the ?');
        mood = word;
      } else {
        if (word.isEmpty) throw const FormatException('name the part right after the ~');
        part = word;
      }
      if (t.length == 1) throw const FormatException('a shape should follow');
      t = t.sublist(1);
    }
    return _shape(t, mood)?..part = part;
  }

  static Shape? _shape(List<String> t, String? mood) {
    switch (t[0]) {
      case 'f':
        return Shape(ShapeKind.fill, Outline._parse(t.sublist(2)), mood: mood, color: _color(t[1]));
      case 's':
        return Shape(ShapeKind.line, Outline._parse(t.sublist(3)), mood: mood, color: _color(t[1]), width: _number(t[2]));
      case 'd':
        final on = _number(t[3]), off = _number(t[4]);
        if (on <= 0 || off < 0) throw const FormatException('dashes need a length above 0');
        return Shape(ShapeKind.dash, Outline._parse(t.sublist(5)), mood: mood, color: _color(t[1]), width: _number(t[2]), on: on, off: off);
      case 'clip':
        if (mood != null) throw const FormatException('a clip cannot belong to a state');
        return Shape(ShapeKind.clip, Outline._parse(t.sublist(1)));
      case 'endclip':
        return null;
      case 'eye':
        final n = [for (final s in t.skip(1)) ...s.split(',').map(_number)];
        if (n.length != 6) throw const FormatException('an eye is: eye x,y rx,ry tilt pupil');
        return Shape(ShapeKind.eye, Outline.ellipse(n[0], n[1], n[2], n[3], n[4]), mood: mood, pupil: n[5]);
    }
    throw FormatException('"${t[0]}" is not one of f, s, d, clip, endclip, eye, part, move, state, on, start, input, tie, when');
  }

  /// The line, or lines, that draw it.
  String write([int digits = 1]) {
    String n(double v) => _write(v, digits);
    final tag = '${mood == null ? '' : '?$mood '}${part == null ? '' : '~$part '}', o = outline;
    return switch (kind) {
      ShapeKind.fill => '${tag}f $color ${o.write(digits)}',
      ShapeKind.line => '${tag}s $color ${n(width)} ${o.write(digits)}',
      ShapeKind.dash => '${tag}d $color ${n(width)} ${n(on)} ${n(off)} ${o.write(digits)}',
      ShapeKind.eye => '${tag}eye ${n(o.x)},${n(o.y)} ${n(o.a)},${n(o.b)} ${n(o.c)} ${n(pupil)}',
      ShapeKind.clip => ['${tag}clip ${o.write(digits)}', for (final s in inside) s.write(digits), 'endclip'].join('\n'),
    };
  }
}

/// See [Art.face].
String faceOf(String state, Set<String> drawn, Script script) => drawn.contains(state)
    ? state
    : (script.rule(state).like ??
          (state == 'calm'
              ? 'calm'
              : drawn.contains('calm')
              ? 'calm'
              : state));

/// One drawing, as data that can be changed. See FORMAT.md.
class Art {
  Art(this.name, {this.width = 300, this.height = 300, List<Shape>? shapes, Script? script}) : shapes = shapes ?? [], script = script ?? Script();

  String name;
  final double width, height;

  /// Back to front.
  final List<Shape> shapes;

  /// Its states, moves and triggers.
  final Script script;

  Art copy() => Art(name, width: width, height: height, shapes: [for (final s in shapes) s.copy()], script: script.copy());

  /// Every shape, those inside clips too, back to front.
  Iterable<Shape> get all => shapes.expand((s) => [s, ...s.inside]);

  /// Every state its shapes know, in the order first met.
  Set<String> get moods => {
    for (final s in all)
      if (s.mood case final m? when !m.startsWith('!')) ...m.split(','),
  };

  /// Every state worth offering: its own, and with eyes the standard ones too.
  Set<String> get states => {...moods, for (final s in script.states) s.name, if (all.any((s) => s.kind == ShapeKind.eye)) ...standardStates.keys};

  /// Which state's shapes to show in [state]: its own when some shape is tagged
  /// with it, and otherwise those of the state it is like.
  String face(String state) => faceOf(state, moods, script);

  /// The text it can be read back from. The usual one digit after the point is
  /// finer than anyone can see.
  String write([int digits = 1]) {
    String n(double v) => _write(v, digits < 2 ? 2 : digits);
    final Script(:start, :parts, :moves, :states, :triggers, :inputs, :ties, :whens) = script;
    return '${[
      '@$name${width == 300 && height == 300 ? '' : ' ${_write(width, digits)} ${_write(height, digits)}'}',
      if (start != null) 'start $start',
      for (final i in inputs) ['input', i.name, n(i.from), n(i.to), if (i.start != i.from) n(i.start)].join(' '),
      for (final p in parts) 'part ${p.name} ${_write(p.x, digits)},${_write(p.y, digits)}',
      for (final s in shapes) s.write(digits),
      for (final m in moves) 'move ${m.move} ${n(m.seconds)} ${m.part} ${m.way.name} ${m.values.map(n).join(' ')}',
      for (final t in ties) 'tie ${t.input} ${t.part} ${t.way.name} ${t.values.map(n).join(' ')}',
      for (final s in states) ['state ${s.name}', if (s.left != null || s.right != null) 'eyes ${n(s.left ?? 1)}${s.left == s.right ? '' : ' ${n(s.right ?? 1)}'}', if (s.look case (:final x, :final y)) 'look ${n(x)},${n(y)}', if (s.like != null) 'like ${s.like}', if (s.plays.isNotEmpty) 'play ${s.plays.join(',')}', if (s.then != null) 'then ${s.then} ${n(s.after)}', if (s.then != null && s.act != null) 'do ${s.act!.name}'].join(' '),
      for (final w in whens) 'when ${w.input} ${w.sign} ${n(w.than)} ${w.to}',
      for (final t in triggers) ['on', t.event, ?t.from, ?(t.to ?? t.from), if (t.act != null) 'do ${t.act!.name}'].join(' '),
    ].join('\n')}\n';
  }

  /// Reads every drawing in [source].
  ///
  /// Throws a [StickerFormatException] naming the line when something is wrong.
  static List<Art> parse(String source) {
    final all = <Art>[];
    Shape? clip;
    var at = 0;
    Never bad(String line, String why) => throw StickerFormatException(at, line, why);
    final wanted = <(int, String, String, String)>[];
    void close(String line) {
      if (clip != null) bad(line, 'a clip above is missing its endclip');
      if (all.isEmpty) return;
      final script = all.last.script;
      for (final (where, text, what, name) in wanted) {
        final known = switch (what) {
          'part' => script.part(name) != null,
          'input' => script.input(name) != null,
          _ => script.moves.any((m) => m.move == name),
        };
        if (!known) throw StickerFormatException(where, text, 'there is no $what called "$name"');
      }
      wanted.clear();
    }

    for (final raw in source.split('\n')) {
      at++;
      final line = raw.trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      if (line.startsWith('@')) {
        close(line);
        final t = line.substring(1).split(_space);
        if (t[0].isEmpty) bad(line, 'a drawing needs a name after @');
        final size = [for (final v in t.skip(1)) double.tryParse(v) ?? 0];
        if (size.isNotEmpty && (size.length != 2 || size.any((v) => !(v > 0 && v.isFinite)))) bad(line, 'write the size as two numbers, like @${t[0]} 300 300');
        all.add(size.isEmpty ? Art(t[0]) : Art(t[0], width: size[0], height: size[1]));
        continue;
      }
      if (all.isEmpty) bad(line, 'start a drawing with @name first');
      final Shape? shape;
      try {
        final t = line.split(_space);
        if (_directives.contains(t[0])) {
          if (clip != null) bad(line, 'put this after endclip');
          _directive(t, all.last.script, (what, name) => wanted.add((at, line, what, name)));
          continue;
        }
        shape = Shape._parse(t);
        if (shape?.part case final p?) {
          if (clip != null) bad(line, 'put the ~ on the clip; what is inside moves with it');
          wanted.add((at, line, 'part', p));
        }
      } on FormatException catch (e) {
        bad(line, e.message);
      } on RangeError {
        bad(line, 'some numbers are missing');
      }
      if (shape == null) {
        if (clip == null) bad(line, 'endclip without a clip');
        clip = null;
        continue;
      }
      if (clip != null) {
        if (shape.kind == ShapeKind.clip) bad(line, 'clips cannot be nested');
        if (shape.kind == ShapeKind.eye) bad(line, 'put eyes after endclip; they cannot be clipped');
      }
      (clip?.inside ?? all.last.shapes).add(shape);
      if (shape.kind == ShapeKind.clip) clip = shape;
    }
    close('(end)');
    return all;
  }
}

const _directives = {'start', 'part', 'move', 'state', 'on', 'input', 'tie', 'when'};

Way? _way(String? s) => Way.values.where((w) => w.name == s).firstOrNull;

void _directive(List<String> t, Script s, void Function(String what, String name) want) {
  switch (t[0]) {
    case 'start':
      if (t.length != 2) throw const FormatException('the beginning is: start STATE');
      s.start = t[1];
    case 'part':
      final at = t.length == 3 ? t[2].split(',') : const <String>[];
      if (at.length != 2) throw const FormatException('a part is: part NAME x,y');
      if (s.part(t[1]) != null) throw FormatException('there are two parts called "${t[1]}"');
      s.parts.add(Part(t[1], _number(at[0]), _number(at[1])));
    case 'move':
      final way = _way(t.elementAtOrNull(4));
      if (way == null || t.length < 7) throw const FormatException('a move is: move NAME seconds PART turn|x|y|size|wide|tall value value ...');
      final seconds = _number(t[2]);
      if (seconds < .05) throw const FormatException('a move needs a time above 0');
      want('part', t[3]);
      s.moves.add(Track(t[1], seconds, t[3], way, [for (final v in t.skip(5)) _number(v)]));
    case 'input':
      if (t.length != 4 && t.length != 5) throw const FormatException('an input is: input NAME FROM TO, and it may end with where it begins');
      if (s.input(t[1]) != null) throw FormatException('there are two inputs called "${t[1]}"');
      final from = _number(t[2]), to = _number(t[3]), start = t.length == 5 ? _number(t[4]) : from;
      if (from == to) throw const FormatException('an input needs two different ends');
      final input = Input(t[1], from, to, start);
      if (input.clamp(start) != start) throw const FormatException('an input should begin between its ends');
      s.inputs.add(input);
    case 'tie':
      final way = _way(t.elementAtOrNull(3));
      if (way == null || t.length < 6) throw const FormatException('a tie is: tie INPUT PART turn|x|y|size|wide|tall value value ...');
      want('input', t[1]);
      want('part', t[2]);
      s.ties.add(Tie(t[1], t[2], way, [for (final v in t.skip(4)) _number(v)]));
    case 'when':
      if (t.length != 5 || !When.signs.contains(t[2])) throw const FormatException('a when is: when INPUT < NUMBER STATE, with one of < <= > >= =');
      want('input', t[1]);
      s.whens.add(When(t[1], t[2], _number(t[3]), t[4]));
    case 'on':
      final does = t.length > 3 && t[t.length - 2] == 'do', to = t.sublist(t.length < 2 ? t.length : 2, does ? t.length - 2 : t.length);
      if (to.length > 2 || to.isEmpty && !does) throw const FormatException('a trigger is: on EVENT STATE, or on EVENT FROM TO, and it may end with: do ACTION');
      s.triggers.add(Trigger(t[1], to.lastOrNull, from: to.length == 2 ? to[0] : null, act: does ? _act(t.last) : null));
    case 'state':
      if (t.length < 2) throw const FormatException('name the state');
      if (s.states.any((r) => r.name == t[1])) throw FormatException('the state "${t[1]}" is described twice');
      double? left, right;
      ({double x, double y})? look;
      String? like, then;
      Act? act;
      var after = 0.0, plays = <String>[];
      for (var i = 2; i < t.length;) {
        final word = t[i++];
        String next() => i < t.length ? t[i++] : throw FormatException('something should follow "$word"');
        switch (word) {
          case 'eyes':
            left = right = _open(next());
            if (i < t.length && double.tryParse(t[i]) != null) right = _open(t[i++]);
          case 'look':
            final at = next().split(',');
            if (at.length != 2) throw const FormatException('look is: look x,y with both from -1 to 1');
            look = (x: _number(at[0]).clamp(-1, 1), y: _number(at[1]).clamp(-1, 1));
          case 'like':
            like = next();
          case 'play':
            plays = next().split(',').where((m) => m.isNotEmpty).toList();
            for (final m in plays) {
              want('move', m);
            }
          case 'then':
            then = next();
            after = _number(next());
            if (after < .05) throw const FormatException('write the seconds after the state: then calm 2');
          case 'do':
            act = _act(next());
          default:
            throw FormatException('"$word" is not one of eyes, look, like, play, then, do');
        }
      }
      if (act != null && then == null) throw const FormatException('say when to do it: then calm 2 do spin');
      s.states.add(StateRule(t[1], left: left, right: right, look: look, like: like, plays: plays, then: then, after: after, act: act));
  }
}

Act _act(String s) => Act.values.where((a) => a.name == s).firstOrNull ?? (throw FormatException('"$s" is not one of ${Act.values.map((a) => a.name).join(', ')}'));

double _open(String s) => _number(s).clamp(-1, 1.3);

final _space = RegExp(r'\s+');
final _hex = RegExp(r'^([0-9a-f]{6}|[0-9a-f]{8})$');

double _number(String s) {
  final v = double.tryParse(s);
  return v != null && v.isFinite ? v : throw FormatException('"$s" is not a number');
}

String _color(String s) {
  final c = s.toLowerCase();
  return _hex.hasMatch(c) ? c : throw FormatException('"$s" is not a colour; write RRGGBB or RRGGBBAA');
}

String _write(double v, int digits) {
  var s = v.toStringAsFixed(digits);
  if (s.contains('.')) s = s.replaceFirst(RegExp(r'\.?0+$'), '');
  return s == '-0' ? '0' : s;
}
