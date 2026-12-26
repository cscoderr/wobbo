import 'bits.dart';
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
  Shape(this.kind, this.outline, {this.mood, this.pick, this.color = '111113', this.width = 8, this.on = 14, this.off = 14, this.pupil = 0, this.part, List<Shape>? inside})
    : inside = inside ?? [];

  ShapeKind kind;

  /// Where it is. An eye's outline is its white.
  Outline outline;

  /// The state it belongs to, or null when it always shows. Several are
  /// written `happy,wink`; `!asleep` means in every state but that one.
  String? mood;

  /// The [Choice] it belongs to, as `hat=beret`, `hat=beret,cap` or `!hat=none`.
  /// Null when it is there whatever was chosen.
  String? pick;

  /// The [Part] it moves with, or null. Shapes in a clip move with the clip.
  String? part;

  /// RRGGBB or RRGGBBAA, in lower case, or the name of one of [Script.colors]:
  /// see [Script.hex]. Eyes and clips have none.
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
  bool shows(String? now) => inState(mood, now);

  /// Whether it is there when [chosen] says what was picked for each choice.
  bool worn(Map<String, String> chosen) {
    final p = pick;
    if (p == null) return true;
    final not = p.startsWith('!'), at = p.indexOf('=');
    return p.substring(at + 1).split(',').contains(chosen[p.substring(not ? 1 : 0, at)]) != not;
  }

  /// Whether [m], written as [mood] is, holds in the state [now].
  static bool inState(String? m, String? now) {
    if (m == null || m == now) return true;
    if (m.startsWith('!')) return !m.substring(1).split(',').contains(now);
    return m.contains(',') && m.split(',').contains(now);
  }

  Shape copy() =>
      Shape(kind, outline.copy(), mood: mood, pick: pick, color: color, width: width, on: on, off: off, pupil: pupil, part: part, inside: [for (final s in inside) s.copy()]);

  void _wear(List<Shape> all) => inside
    ..clear()
    ..addAll(all);

  static Shape? _parse(List<String> t) {
    String? mood, part, pick;
    while (t[0].startsWith('?') || t[0].startsWith('~')) {
      final word = t[0].substring(1);
      if (t[0].startsWith('?')) {
        if (word.replaceFirst('!', '').split(',').any((w) => w.isEmpty)) throw const FormatException('name the state right after the ?');
        if (word.contains('=')) {
          if (!_picks.hasMatch(word)) throw const FormatException('a choice is: ?hat=beret, ?hat=beret,cap or ?!hat=none');
          pick = word;
        } else {
          mood = word;
        }
      } else {
        if (word.isEmpty) throw const FormatException('name the part right after the ~');
        part = word;
      }
      if (t.length == 1) throw const FormatException('a shape should follow');
      t = t.sublist(1);
    }
    return _shape(t, mood)
      ?..part = part
      ..pick = pick;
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
    throw FormatException('"${t[0]}" is not one of f, s, d, clip, endclip, eye, ${_directives.join(', ')}');
  }

  /// The line, or lines, that draw it.
  String write([int digits = 1]) {
    String n(double v) => _write(v, digits);
    final tag = '${mood == null ? '' : '?$mood '}${pick == null ? '' : '?$pick '}${part == null ? '' : '~$part '}', o = outline;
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
  Set<String> get states => {
    ...moods,
    for (final s in script.states) s.name,
    for (final b in script.bits)
      if (b.mood case final m? when !m.startsWith('!')) ...m.split(','),
    for (final s in script.shows)
      for (final m in s.moments)
        if (m.state != 'calm') m.state,
    if (all.any((s) => s.kind == ShapeKind.eye)) ...standardStates.keys,
  };

  /// Which state's shapes to show in [state]: its own when some shape is tagged
  /// with it, and otherwise those of the state it is like.
  String face(String state) => faceOf(state, moods, script);

  /// It in one look: every colour as RRGGBB, and only what is worn. [colors]
  /// and [choices] say what an app wants; the rest is as the drawing has it.
  Art dressed({Map<String, String> colors = const {}, Map<String, String> choices = const {}}) {
    final on = {for (final c in script.choices) c.name: c.options.contains(choices[c.name]) ? choices[c.name]! : c.options.first};
    List<Shape> dress(List<Shape> all) => [
      for (final s in all)
        if (s.worn(on))
          s.copy()
            ..color = script.hex(s.color, colors)
            ..pick = null
            .._wear(dress(s.inside)),
    ];
    return Art(name, width: width, height: height, shapes: dress(shapes), script: script.copy());
  }

  /// Whether [dressed] would change anything.
  bool get dresses => script.colors.isNotEmpty || script.choices.isNotEmpty;

  /// The text it can be read back from. The usual one digit after the point is
  /// finer than anyone can see.
  String write([int digits = 1]) {
    String n(double v) => _write(v, digits < 2 ? 2 : digits);
    final Script(:start, :parts, :moves, :states, :triggers, :inputs, :ties, :whens) = script;
    // What a part sits on is written before it.
    final ordered = {for (final p in parts) ...script.chain(p.name)};
    return '${[
      '@$name${width == 300 && height == 300 ? '' : ' ${_write(width, digits)} ${_write(height, digits)}'}',
      if (start != null) 'start $start',
      for (final i in inputs) ['input', i.name, n(i.from), n(i.to), if (i.start != i.from) n(i.start)].join(' '),
      for (final c in script.colors) 'color ${c.name} ${c.of == null ? c.hex : '${c.of} ${n(c.by)}'}',
      for (final c in script.choices) 'choice ${c.name} ${c.options.join(' ')}',
      for (final p in ordered) 'part ${p.name} ${_write(p.x, digits)},${_write(p.y, digits)}${p.on == null ? '' : ' on ${p.on}'}',
      for (final s in shapes) s.write(digits),
      for (final m in moves) 'move ${m.move} ${n(m.seconds)} ${m.part} ${m.way.name} ${m.values.map(n).join(' ')}',
      for (final t in ties) 'tie ${t.input} ${t.part} ${t.way.name} ${t.values.map(n).join(' ')}',
      for (final f in script.follows) 'follow ${f.part} ${n(f.x)} ${n(f.y)}',
      for (final s in script.swings) 'swing ${s.part} ${n(s.degrees)}',
      for (final b in script.bits) 'bits ${b.kind.name} ${_write(b.x, digits)},${_write(b.y, digits)} ${n(b.size)}${b.mood == null ? '' : ' ${b.mood}'}${b.on == null ? '' : ' on ${b.on}'}',
      for (final s in states) ['state ${s.name}', if (s.left != null || s.right != null) 'eyes ${n(s.left ?? 1)}${s.left == s.right ? '' : ' ${n(s.right ?? 1)}'}', if (s.look case (:final x, :final y)) 'look ${n(x)},${n(y)}', if (s.like != null) 'like ${s.like}', if (s.plays.isNotEmpty) 'play ${s.plays.join(',')}', if (s.then != null) 'then ${s.then} ${n(s.after)}', if (s.then != null && s.act != null) 'do ${s.act!.name}'].join(' '),
      for (final w in whens) 'when ${w.input} ${w.sign} ${n(w.than)} ${w.to}',
      for (final s in script.shows) ['show ${s.name}', for (final m in s.moments) '${m.state} ${n(m.seconds)}${m.act == null ? '' : ' do ${m.act!.name}'}'].join(' '),
      for (final t in triggers) ['on', t.event, ?t.from, if (t.show == null) ?(t.to ?? t.from), if (t.show != null) 'show ${t.show}', if (t.show == null && t.act != null) 'do ${t.act!.name}'].join(' '),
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
          'choice' => script.choice(name) != null,
          'show' => script.show(name) != null,
          'colour' => script.colors.any((c) => c.name == name),
          _ => script.moves.any((m) => m.move == name),
        };
        if (!known) {
          throw StickerFormatException(
            where,
            text,
            what == 'colour' ? '"$name" is not a colour; write RRGGBB, or name it first: color $name RRGGBB' : 'there is no $what called "$name"',
          );
        }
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
        if (shape case Shape(coloured: true, :final color) when !_hex.hasMatch(color)) wanted.add((at, line, 'colour', color));
        if (shape?.pick case final p?) wanted.add((at, line, 'choice', p.substring(p.startsWith('!') ? 1 : 0, p.indexOf('='))));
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

const _directives = {'start', 'part', 'move', 'state', 'on', 'input', 'tie', 'when', 'color', 'choice', 'follow', 'swing', 'bits', 'show'};

Way? _way(String? s) => Way.values.where((w) => w.name == s).firstOrNull;

void _directive(List<String> t, Script s, void Function(String what, String name) want) {
  switch (t[0]) {
    case 'start':
      if (t.length != 2) throw const FormatException('the beginning is: start STATE');
      s.start = t[1];
    case 'part':
      final on = t.length == 5 && t[3] == 'on' ? t[4] : null, at = t.length == 3 || on != null ? t[2].split(',') : const <String>[];
      if (at.length != 2) throw const FormatException('a part is: part NAME x,y, and it may end with: on PART');
      if (s.part(t[1]) != null) throw FormatException('there are two parts called "${t[1]}"');
      if (on != null && s.part(on) == null) throw FormatException('there is no part called "$on" above this line');
      s.parts.add(Part(t[1], _number(at[0]), _number(at[1]), on: on));
    case 'color':
      if (t.length != 3 && t.length != 4) throw const FormatException('a colour is: color NAME RRGGBB, or: color NAME OTHER -15');
      if (!_word.hasMatch(t[1]) || _hex.hasMatch(t[1])) throw FormatException('"${t[1]}" cannot name a colour; use a word like fur or skin2');
      if (s.colors.any((c) => c.name == t[1])) throw FormatException('there are two colours called "${t[1]}"');
      if (t.length == 3) {
        final hex = t[2].toLowerCase();
        s.colors.add(_hex.hasMatch(hex) ? Dye(t[1], hex) : throw FormatException('"${t[2]}" is not a colour; write RRGGBB or RRGGBBAA'));
      } else {
        if (!s.colors.any((c) => c.name == t[2])) throw FormatException('there is no colour called "${t[2]}" above this line');
        s.colors.add(Dye.of(t[1], t[2], _number(t[3])));
      }
    case 'choice':
      if (t.length < 4 || t.skip(2).toSet().length != t.length - 2) throw const FormatException('a choice is: choice NAME ONE OTHER ..., and it begins with the first');
      if (t.skip(1).any((w) => !_word.hasMatch(w.toLowerCase()))) throw const FormatException('name a choice and its looks with letters and digits');
      if (s.choice(t[1]) != null) throw FormatException('there are two choices called "${t[1]}"');
      s.choices.add(Choice(t[1], t.sublist(2)));
    case 'follow':
      if (t.length != 4) throw const FormatException('a follow is: follow PART X Y, how far it leans towards what the eyes look at');
      if (s.follows.any((f) => f.part == t[1])) throw FormatException('the part "${t[1]}" follows twice');
      want('part', t[1]);
      s.follows.add(Follow(t[1], _number(t[2]), _number(t[3])));
    case 'swing':
      if (t.length != 3) throw const FormatException('a swing is: swing PART DEGREES');
      if (s.swings.any((w) => w.part == t[1])) throw FormatException('the part "${t[1]}" swings twice');
      want('part', t[1]);
      s.swings.add(Swing(t[1], _number(t[2])));
    case 'bits':
      final kind = BitKind.values.where((k) => k.name == t.elementAtOrNull(1)).firstOrNull, at = t.elementAtOrNull(2)?.split(',') ?? const [];
      if (kind == null) throw FormatException('bits are one of ${BitKind.values.map((k) => k.name).join(', ')}');
      final on = t.length > 5 && t[t.length - 2] == 'on' ? t.last : null, rest = t.length - (on == null ? 0 : 2);
      if (at.length != 2 || rest < 4 || rest > 5) throw const FormatException('bits are: bits KIND x,y SIZE STATE on PART, with or without the state and the part');
      final size = _number(t[3]);
      if (size <= 0) throw const FormatException('bits need a size above 0');
      if (on != null) want('part', on);
      s.bits.add(Bits(kind, _number(at[0]), _number(at[1]), size, mood: rest == 5 ? t[4] : null, on: on));
    case 'show':
      if (t.length < 4) throw const FormatException('a show is: show NAME STATE SECONDS STATE SECONDS ..., and each may end with: do ACTION');
      if (s.show(t[1]) != null) throw FormatException('there are two shows called "${t[1]}"');
      final moments = <Moment>[];
      for (var i = 2; i < t.length;) {
        if (i + 1 >= t.length) throw const FormatException('write the seconds after each state');
        final seconds = _number(t[i + 1]), does = t.elementAtOrNull(i + 2) == 'do';
        if (seconds < .05) throw const FormatException('each piece of a show needs a time above 0');
        if (does && i + 3 >= t.length) throw const FormatException('something should follow "do"');
        moments.add(Moment(t[i], seconds, does ? _act(t[i + 3]) : null));
        i += does ? 4 : 2;
      }
      s.shows.add(Show(t[1], moments));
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
    case 'on' when t.length > 3 && t.length < 6 && t[t.length - 2] == 'show':
      want('show', t.last);
      s.triggers.add(Trigger(t[1], null, from: t.length == 5 ? t[2] : null, show: t.last));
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
final _word = RegExp(r'^[a-z][a-z0-9_]*$'), _picks = RegExp(r'^!?[^=,!]+=[^=,!]+(,[^=,!]+)*$');
final _hex = RegExp(r'^([0-9a-f]{6}|[0-9a-f]{8})$');

double _number(String s) {
  final v = double.tryParse(s);
  return v != null && v.isFinite ? v : throw FormatException('"$s" is not a number');
}

String _color(String s) {
  final c = s.toLowerCase();
  return _hex.hasMatch(c) || _word.hasMatch(c) ? c : throw FormatException('"$s" is not a colour; write RRGGBB or RRGGBBAA');
}

String _write(double v, int digits) {
  var s = v.toStringAsFixed(digits);
  if (s.contains('.')) s = s.replaceFirst(RegExp(r'\.?0+$'), '');
  return s == '-0' ? '0' : s;
}
