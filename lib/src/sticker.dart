import 'dart:async';
import 'dart:math' as m;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:wobbo_core/wobbo_core.dart' show Act, Bits, Script, Show, Swing, Way, restingTime;

import 'drawing.dart';
import 'motion.dart';

/// The states that every character knows. Your own art can use any word.
abstract final class Mood {
  static const calm = 'calm', happy = 'happy', sad = 'sad', angry = 'angry', surprised = 'surprised';

  /// Eyes half shut, shut, one shut, and shut from laughing.
  static const sleepy = 'sleepy', asleep = 'asleep', wink = 'wink', laugh = 'laugh';
  static const _all = [calm, happy, sad, angry, surprised, sleepy, asleep, wink, laugh];
}

/// What makes a drawing seem alive: it blinks, looks, hops and cheers, goes from
/// state to state and plays its moves.
///
/// [Sticker] does all of this for you. Use this class to put a character inside
/// a painter of your own.
class StickerLife {
  StickerLife(this.clock, {int? seed, bool blinks = true}) : _chance = m.Random(seed), _blinks = blinks {
    if (blinks) _blinkLater();
  }

  final Clock clock;
  final m.Random _chance;

  /// Upwards and back: 0 at rest.
  late final Spring hop = Spring(clock, 0, response: .36, damping: .42);

  /// Leans to one side and wobbles back.
  late final Spring tilt = Spring(clock, 0, response: .3, damping: .3);

  late final Spring _spin = Spring(clock, 0, response: .8, damping: .72), _flip = Spring(clock, 0, response: .8, damping: .8);
  late final Spring _grow = Spring(clock, 0, response: .45, damping: .35), _squash = Spring(clock, 0, response: .36, damping: .3);

  /// Holds the eyes shut at 1.
  late final Spring shut = Spring(clock, 0, response: .2, damping: .8);
  late final Spring _blink = Spring(clock, 0, response: .11, damping: 1);
  late final Spring _reach = Spring(clock, 0, response: .3, damping: .85);
  double _gaze = 0, _glad = -1;
  bool _gone = false;

  /// Whether a cheer is still going on.
  bool get glad => _glad > clock.now;

  late final Spring _left = Spring(clock, 1, response: .18, damping: .8), _right = Spring(clock, 1, response: .18, damping: .8);

  Script _script = Script();

  Drawing? _of;
  String _state = Mood.calm;
  int _visit = 0;
  final List<_Playing> _playing = [];

  /// Told of every new state.
  void Function(String state)? onState;

  static int _crowd = 0;
  bool _blinkDue = true;

  /// Whether anyone can see it. Out of sight it does not blink, and moves that
  /// go on for ever stand still. [Sticker] keeps this up to date by itself.
  bool get seen => _seen;
  bool _seen = true;
  set seen(bool yes) {
    if (yes == _seen) return;
    _seen = yes;
    _keepMoving();
    if (yes && _blinks && _blinkDue) _blinkLater();
  }

  /// Whether it blinks by itself.
  bool get blinks => _blinks;
  bool _blinks;
  set blinks(bool yes) {
    _blinks = yes;
    if (yes && _seen && _blinkDue) _blinkLater();
  }

  /// Whether the drawing's moves play. Blinking is separate. Switched off, they
  /// ease back to rest; switched on, they begin again from there.
  bool get moves => _moves;
  bool _moves = true;
  late final Spring _lively = Spring(clock, 1, response: .35, damping: 1);
  set moves(bool yes) {
    if (yes == _moves) return;
    _moves = yes;
    if (yes && _lively.x == 0) {
      for (final p in _playing) {
        p.since = clock.now;
      }
    }
    _playing.isEmpty && _afloat.isEmpty && _script.follows.isEmpty && _script.swings.isEmpty ? _lively.snap(yes ? 1 : 0) : _lively.to(yes ? 1 : 0);
    _keepMoving();
  }

  String get state => _state;

  /// Where the parts that follow the eyes are leaning, from -1 to 1.
  late final Spring _aimX = Spring(clock, 0, response: .42, damping: .72), _aimY = Spring(clock, 0, response: .42, damping: .72);

  void _aim() {
    if (_script.follows.isEmpty) return;
    final r = _reach.target, look = r == 0 ? _script.rule(_state).look : null, x = look?.x ?? m.cos(_gaze) * r, y = look?.y ?? m.sin(_gaze) * r;
    if (_aimX.target != x) _aimX.to(x);
    if (_aimY.target != y) _aimY.to(y);
  }

  /// Where each loose part would come to rest, on its way there.
  final Map<String, Spring> _loose = {};

  final List<_Afloat> _afloat = [];

  /// What the app wants instead of the drawing's own colours, by their names.
  Map<String, Color> get colors => _colors;
  Map<String, Color> _colors = const {};
  set colors(Map<String, Color> to) {
    _colors = to;
    _dressed = null;
  }

  /// The drawing it was last asked to paint, and that one dressed.
  Drawing? _bare, _dressed;

  final Map<String, String> _chosen = {};

  /// Picks a look for one of the drawing's choices: `choose('hat', 'beret')`.
  void choose(String choice, String option) {
    assert(() {
      final d = _of, known = d?.script.choice(choice);
      if (d == null || known != null && known.options.contains(option) || !_warned.add('${d.name} $choice=$option')) return true;
      final names = known?.options ?? [for (final c in d.script.choices) c.name], near = closest(known == null ? choice : option, names);
      debugPrint(
        'Wobbo: "${d.name}" has no ${known == null ? 'choice called "$choice"' : '$choice called "$option"'}.${near != null
            ? ' Did you mean "$near"?'
            : names.isEmpty
            ? ''
            : ' It has ${names.join(', ')}.'}',
      );
      return true;
    }());
    if (_chosen[choice] == option) return;
    _chosen[choice] = option;
    _dressed = null;
    clock.wake();
  }

  /// What was picked for [choice], or its first look. Null when there is none.
  String? chosen(String choice) {
    final c = _script.choice(choice), now = _chosen[choice];
    return c == null || c.options.contains(now) ? now : c.options.first;
  }

  /// The show that is on, and where it goes back to.
  ({String name, String before})? _showing;

  /// Plays one of the drawing's shows from the start, and then goes back to the
  /// state it was in. Anything else that changes its state ends it. Returns
  /// false when there is no such show.
  bool show(String name) {
    final s = _script.show(name);
    if (s == null) {
      assert(() {
        final d = _of;
        if (d == null || !_warned.add('${d.name} show $name')) return true;
        final near = closest(name, [for (final s in d.script.shows) s.name]);
        debugPrint('Wobbo: "${d.name}" has no show called "$name".${near == null ? '' : ' Did you mean "$near"?'}');
        return true;
      }());
      return false;
    }
    _showing = (name: name, before: _showing?.before ?? _state);
    _moment(s, 0);
    return true;
  }

  /// The show that is on now, or null.
  String? get showing => _showing?.name;

  void _moment(Show s, int i) {
    if (i == s.moments.length) return _enter(_showing!.before);
    final now = s.moments[i];
    _enter(now.state, during: true);
    if (now.act case final act?) play(act);
    final visit = _visit;
    clock.after(now.seconds, () {
      if (!_gone && visit == _visit) _moment(s, i + 1);
    });
  }

  /// Takes on a drawing's script, and begins in [state] or where the script says.
  void meet(Script script, [String? state]) {
    _script = script;
    _follow();
    _enter(state ?? home, first: true);
  }

  /// Changes the script but not the state, for an editor.
  void relearn(Script script) {
    _script = script;
    _follow();
    _enter(_state, first: true);
  }

  /// Goes to [state].
  void go(String state) {
    if (state == _state && _showing == null) return;
    _check(state);
    _enter(state);
  }

  /// The state it rests in: what its inputs call for, or else the one it starts in.
  String get home => _called ?? _script.start ?? Mood.calm;
  String? _called;

  /// What the app said each input is, and a spring that goes there.
  final Map<String, double> _values = {};
  final Map<String, Spring> _inputs = {};

  void _follow() {
    _hanging = [..._script.swings];
    if (_hanging.length > 1) _hanging.sort((a, b) => _script.chain(a.part).length - _script.chain(b.part).length);
    for (final a in _afloat) {
      clock.remove(a.weight);
    }
    _afloat.clear();
    _loose.removeWhere((name, spring) {
      final gone = !_script.swings.any((s) => s.part == name);
      if (gone) clock.remove(spring);
      return gone;
    });
    _inputs.removeWhere((name, spring) {
      final gone = _script.input(name) == null;
      if (gone) clock.remove(spring);
      return gone;
    });
    for (final i in _script.inputs) {
      final v = i.clamp(_values[i.name] ?? i.start), spring = _inputs[i.name];
      spring == null ? _inputs[i.name] = Spring(clock, v, response: .5, damping: .8) : spring.to(v);
    }
    _called = _script.called(_values);
  }

  /// Sets a number the drawing listens to, like `set('charge', 40)`. Parts that
  /// are tied to it follow, and it may call for another state. Outside its range
  /// it stops at the end.
  void set(String input, num value) {
    assert(value.isFinite, 'Wobbo: "$input" should be a real number, not $value.');
    if (!value.isFinite) return;
    final i = _script.input(input);
    if (i == null) {
      _checkInput(input);
      _values[input] = value.toDouble();
      return;
    }
    final v = _values[input] = i.clamp(value.toDouble());
    _inputs[input]!.to(v);
    final called = _script.called(_values);
    if (called == _called) return;
    _called = called;
    if (home != _state) _enter(home);
  }

  /// What an input was set to, or where it begins. Null when there is none.
  double? value(String input) {
    final i = _script.input(input);
    return i == null ? null : _values[input] ?? i.start;
  }

  void _checkInput(String input, [Script? script]) {
    assert(() {
      final d = _of;
      if (d == null || !_warned.add('${d.name} input $input')) return true;
      final known = [for (final i in (script ?? _script).inputs) i.name], near = closest(input, known);
      debugPrint(
        'Wobbo: "${d.name}" has no input called "$input".${near != null
            ? ' Did you mean "$near"?'
            : known.isEmpty
            ? ''
            : ' It has ${known.join(', ')}.'}',
      );
      return true;
    }());
  }

  static final Set<String> _warned = {};

  void _check(String? state) {
    assert(() {
      final d = _of;
      if (state == null || d == null || Mood._all.contains(state) || d.states.contains(state) || !_warned.add('${d.name} $state')) return true;
      final near = closest(state, {...Mood._all, ...d.states});
      debugPrint('Wobbo: "${d.name}" has no state called "$state", so it looks calm.${near == null ? '' : ' Did you mean "$near"?'}');
      return true;
    }());
  }

  /// Tells the drawing that something happened, like `tap` or a word of your
  /// own. Returns false when nothing here listens for it.
  bool fire(String event) {
    final answer = _script.answer(event, _state);
    if (answer == null) return false;
    if (answer.show case final name?) return show(name);
    if (answer.to case final to?) _enter(_rest(to));
    if (answer.act case final act?) play(act);
    return true;
  }

  /// Back to the start means back to what the inputs call for.
  String _rest(String to) => to == (_script.start ?? Mood.calm) ? home : to;

  void _enter(String state, {bool first = false, bool during = false}) {
    if (!during) _showing = null;
    final was = _state, visit = ++_visit, rule = _script.rule(state);
    _state = state;
    if (first) {
      _left.snap(rule.left ?? 1);
      _right.snap(rule.right ?? 1);
    } else {
      _left.to(rule.left ?? 1);
      _right.to(rule.right ?? 1);
    }
    final now = _script.playing(state);
    for (final p in _playing) {
      // A show begins each of its moves at the beginning.
      if (during && p.weight.target == 0 && now.contains(p.name)) p.since = clock.now;
      p.weight.to(now.contains(p.name) ? 1 : 0);
    }
    for (final name in now) {
      if (_playing.any((p) => p.name == name)) continue;
      _playing.add(_Playing(name, clock.now, Spring(clock, first ? 1 : 0, response: .35, damping: 1)..to(1)));
    }
    for (final a in _afloat) {
      a.weight.to(a.bits.shows(state) ? 1 : 0);
    }
    for (final b in _script.bits) {
      if (!b.shows(state) || _afloat.any((a) => a.bits == b && a.weight.target == 1)) continue;
      _afloat.add(_Afloat(b, clock.now, Spring(clock, 1, response: .3, damping: 1)));
    }
    _aim();
    _keepMoving();
    if (rule.then case final next? when !during) {
      clock.after(rule.after, () {
        if (_gone || visit != _visit) return;
        _enter(_rest(next));
        if (rule.act case final act?) play(act);
      });
    }
    if (!first && was != state) onState?.call(state);
  }

  void _keepMoving() {
    _playing.removeWhere((p) {
      final over = p.weight.settled && p.weight.x == 0;
      if (over) clock.remove(p.weight);
      return over;
    });
    _afloat.removeWhere((a) {
      final over = a.weight.settled && a.weight.x == 0;
      if (over) clock.remove(a.weight);
      return over;
    });
    clock.busy(this, !_gone && _seen && moves && !clock.reduceMotion && (_afloat.isNotEmpty || _playing.any((p) => _script.moves.any((t) => t.move == p.name))));
  }

  Map<String, Pose> _poses(Drawing d) {
    _keepMoving();
    final stiff = _lively.x == 0 || clock.reduceMotion, still = stiff || _playing.isEmpty, loose = !stiff && (_script.swings.isNotEmpty || _script.follows.isNotEmpty);
    if (still && !loose && _script.ties.isEmpty) return const {};
    final sums = <String, List<double>>{};
    void add(String part, Way way, double v) {
      final sum = sums[part] ??= [0, 0, 0, 1, 1, 1];
      way.scales ? sum[way.index] *= 1 + v / 100 : sum[way.index] += v;
    }

    for (final t in _script.ties) {
      add(t.part, t.way, t.at(_script.input(t.input)!.along(_inputs[t.input]!.x)) - t.way.rest);
    }
    for (final p in still ? const <_Playing>[] : _playing) {
      for (final t in _script.moves) {
        if (t.move != p.name) continue;
        add(t.part, t.way, (t.at(clock.now - p.since) - t.rest) * p.weight.x * _lively.x);
      }
    }
    if (!stiff) {
      for (final f in _script.follows) {
        add(f.part, Way.x, f.x * _aimX.x * _lively.x);
        add(f.part, Way.y, f.y * _aimY.x * _lively.x);
      }
    }
    final poses = {
      for (final MapEntry(:key, value: v) in sums.entries) key: Pose(turn: v[0] * m.pi / 180, x: v[1], y: v[2], size: m.max(0, v[3]), wide: m.max(0, v[4]), tall: m.max(0, v[5])),
    };
    if (loose && _script.swings.isNotEmpty) {
      // From the bottom up: a tassel hangs from a hat that may swing too.
      for (final s in _hanging) {
        final part = _script.part(s.part);
        if (part == null) continue;
        final pull = d.pullOn(part, poses, lift: hop.x * .28 * d.height, lean: tilt.x);
        final spring = _loose[s.part] ??= Spring(clock, pull, response: Swing.response, damping: Swing.damping);
        if (spring.target != pull) spring.to(pull);
        final was = poses[s.part] ?? const Pose();
        poses[s.part] = Pose(turn: was.turn + s.angle(pull - spring.x) * _lively.x * m.pi / 180, x: was.x, y: was.y, size: was.size, wide: was.wide, tall: was.tall);
      }
    }
    return poses;
  }

  List<Swing> _hanging = const [];

  List<({Bits bits, double time, double alpha})> _flying() => [
    if (_afloat.isNotEmpty && _lively.x > 0)
      for (final a in _afloat) (bits: a.bits, time: clock.reduceMotion ? restingTime(a.bits.kind) : clock.now - a.since, alpha: a.weight.x * _lively.x),
  ];

  void _blinkLater() {
    _blinkDue = false;
    clock.after((1.5 + _chance.nextDouble() * 5) * m.max(1, _crowd / 6), () {
      if (_gone) return;
      if (!_seen || !_blinks) {
        _blinkDue = true;
        return;
      }
      blink();
      _blinkLater();
    });
  }

  void blink() {
    _blink.to(1);
    clock.after(.1, () => _blink.to(0));
  }

  /// Looks towards [at], both in the same coordinates. Null looks ahead again.
  void look(Offset? at, [Offset from = Offset.zero]) {
    if (at == null) {
      _reach.to(0);
      return _aim();
    }
    _gaze = (at - from).direction;
    _reach.to(m.min(1, (at - from).distance / 120));
    _aim();
  }

  /// Hops and looks happy for a while.
  void cheer([Duration time = const Duration(milliseconds: 1200)]) {
    final s = time.inMicroseconds / 1e6;
    _glad = clock.now + s;
    clock.after(s + .01, () {});
    jump();
  }

  void jump() {
    if (!clock.reduceMotion) hop.kick(5);
  }

  /// Shakes its head.
  void shake() {
    if (!clock.reduceMotion) tilt.kick(6);
  }

  /// Does [act] once. People who ask for less motion see none of it.
  void play(Act act) {
    if (clock.reduceMotion) return;
    switch (act) {
      case Act.hop:
        jump();
      case Act.shake:
        shake();
      case Act.spin:
        _around(_spin);
      case Act.flip:
        _around(_flip);
      case Act.grow:
        _grow.to(0, velocity: 6);
      case Act.squash:
        _squash.to(0, velocity: 7);
    }
  }

  void _around(Spring s) => s
    ..x = m.max(s.x - 1, -3)
    ..to(0);

  void dispose() {
    _gone = true;
    clock.busy(this, false);
    [
      hop,
      tilt,
      _lively,
      _spin,
      _flip,
      _grow,
      _squash,
      shut,
      _blink,
      _reach,
      _aimX,
      _aimY,
      _left,
      _right,
      ..._inputs.values,
      ..._loose.values,
      for (final a in _afloat) a.weight,
      for (final p in _playing) p.weight,
    ].forEach(clock.remove);
  }

  /// Paints [d] filling [size], standing on the bottom edge. [mood] wins over
  /// the state it is in.
  void paint(Canvas c, Size size, Drawing d, {String? mood, double border = 0, Color borderColor = const Color(0xFFFFFFFF), Color? edge = const Color(0xFFE2E2E8), Color? tint}) {
    if (size.isEmpty) return;
    if (!identical(d, _bare)) _dressed = null;
    _bare = d;
    d = _dressed ??= d.dressed(colors: _colors, choices: _chosen);
    final h = hop.x, k = size.width / d.width;
    c
      ..save()
      ..translate(size.width / 2, size.height * (1 - h * .28))
      ..rotate(tilt.x)
      ..scale(k * (1 - h * .1), k * (1 + h * .16))
      ..scale(1 + _squash.x * .7, 1 - _squash.x)
      ..translate(0, -d.height / 2)
      ..rotate(_spin.x * 2 * m.pi)
      ..scale((1 + _grow.x) * m.cos(_flip.x * 2 * m.pi), 1 + _grow.x)
      ..translate(-d.width / 2, -d.height / 2);
    final cheering = glad && d.moods.contains(Mood.happy), look = _reach.x < .02 ? _script.rule(_state).look : null;
    d.paint(
      c,
      mood: cheering ? Mood.happy : mood ?? _state,
      gaze: look == null ? _gaze : m.atan2(look.y, look.x),
      reach: look == null ? _reach.x : m.min(1, Offset(look.x, look.y).distance),
      lids: cheering ? (1, 1) : (mood == null ? (_left.x, _right.x) : null),
      poses: _poses(d),
      bits: _flying(),
      blink: unit(m.max(_blink.x, shut.x)),
      border: border / k,
      borderColor: borderColor,
      edge: edge,
      tint: tint,
    );
    c.restore();
  }
}

class _Afloat {
  _Afloat(this.bits, this.since, this.weight);
  final Bits bits;
  final double since;
  final Spring weight;
}

class _Playing {
  _Playing(this.name, this.since, this.weight);
  final String name;
  double since;

  final Spring weight;
}

/// Makes a [Sticker] do things.
///
/// ```dart
/// final goat = StickerController();
/// Sticker('goat', controller: goat);
/// goat.cheer();
/// ```
class StickerController {
  StickerLife? _life;

  /// Hops and looks happy for a while.
  void cheer([Duration time = const Duration(milliseconds: 1200)]) => _life?.cheer(time);
  void jump() => _life?.jump();

  /// Shakes its head.
  void shake() => _life?.shake();

  /// Does one thing once: `play(Act.spin)`.
  void play(Act act) => _life?.play(act);
  void blink() => _life?.blink();

  /// The state it is in, or null while it is not on screen.
  String? get state => _life?.state;

  /// Goes to a state: one of [Mood], or a word of your own.
  void go(String state) => _life?.go(state);

  /// Sets a number the drawing listens to: `set('charge', 40)`. Its `input`
  /// lines say which there are. A sticker's own `inputs` do the same.
  void set(String input, num value) => _life?.set(input, value);

  /// What an input is set to, or null when there is none of that name.
  double? value(String input) => _life?.value(input);

  /// Picks a look for one of the drawing's choices: `choose('hat', 'beret')`.
  /// Its `choice` lines say which there are. A sticker's own `choices` do the
  /// same.
  void choose(String choice, String option) => _life?.choose(choice, option);

  /// What was picked for a choice, or null when there is none of that name.
  String? chosen(String choice) => _life?.chosen(choice);

  /// Plays one of the drawing's `show` lines, a little play of a few seconds,
  /// and then goes back to where it was. Returns false when there is none.
  bool show(String name) => _life?.show(name) ?? false;

  /// The show that is on, or null.
  String? get showing => _life?.showing;

  /// Tells the drawing that something happened. Its `on` lines say what then.
  /// Returns false when none of them listens for it.
  bool fire(String event) => _life?.fire(event) ?? false;
}

/// Lets every [Sticker] below it watch the finger, or the mouse.
class LookAtPointer extends StatefulWidget {
  const LookAtPointer({super.key, required this.child});
  final Widget child;

  @override
  State<LookAtPointer> createState() => _LookAtPointerState();
}

class _LookAtPointerState extends State<LookAtPointer> {
  final ValueNotifier<Offset?> _at = ValueNotifier(null);

  @override
  void dispose() {
    _at.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _PointerScope(
    at: _at,
    child: MouseRegion(
      opaque: false,
      onExit: (_) => _at.value = null,
      child: Listener(
        onPointerDown: (e) => _at.value = e.position,
        onPointerMove: (e) => _at.value = e.position,
        onPointerHover: (e) => _at.value = e.position,
        onPointerUp: (e) {
          if (e.kind != PointerDeviceKind.mouse) _at.value = null;
        },
        onPointerCancel: (_) => _at.value = null,
        child: widget.child,
      ),
    ),
  );
}

class _PointerScope extends InheritedWidget {
  const _PointerScope({required this.at, required super.child});
  final ValueListenable<Offset?> at;
  @override
  bool updateShouldNotify(_PointerScope old) => at != old.at;
}

/// A character or thing, drawn from its name.
///
/// ```dart
/// Sticker('padlock', size: 120, mood: Mood.happy)
/// ```
///
/// It blinks by itself, looks at the finger under a [LookAtPointer] (or at
/// whatever [lookAt] says), and repaints alone: a blink redraws this sticker and
/// nothing around it. Nothing runs between blinks, or while it is out of sight:
/// scrolled away, in a hidden tab or under another page.
class Sticker extends StatefulWidget {
  const Sticker(
    this.name, {
    super.key,
    this.size = 96,
    this.mood,
    this.inputs = const {},
    this.colors = const {},
    this.choices = const {},
    this.border,
    this.borderColor = const Color(0xFFFFFFFF),
    this.edge = const Color(0xFFE2E2E8),
    this.tint,
    this.lookAt,
    this.blinks = true,
    this.moves = true,
    this.onState,
    this.onTap,
    this.controller,
    this.semanticLabel,
  }) : drawing = null;

  /// Shows a [Drawing] of your own without registering it.
  const Sticker.drawing(
    Drawing this.drawing, {
    super.key,
    this.size = 96,
    this.mood,
    this.inputs = const {},
    this.colors = const {},
    this.choices = const {},
    this.border,
    this.borderColor = const Color(0xFFFFFFFF),
    this.edge = const Color(0xFFE2E2E8),
    this.tint,
    this.lookAt,
    this.blinks = true,
    this.moves = true,
    this.onState,
    this.onTap,
    this.controller,
    this.semanticLabel,
  }) : name = '';

  /// One of [Stickers.names].
  final String name;
  final Drawing? drawing;

  /// The width. The height follows the drawing's shape.
  ///
  /// Hats and earrings may reach a little outside, as may the border.
  final double size;

  /// Which state to be in. See [Mood]. By default the drawing's own starting
  /// state, which is calm for most. Setting another one later goes there.
  final String? mood;

  /// Numbers for the drawing to follow, like `{'charge': 40}` for the battery.
  /// See `input` in FORMAT.md. Change one and it goes there on a spring.
  final Map<String, num> inputs;

  /// Other colours for those the drawing names, like `{'fur': Colors.teal}`.
  /// Shades made from one go along with it. See `color` in FORMAT.md.
  final Map<String, Color> colors;

  /// What it wears or holds, like `{'hat': 'beret'}`, whatever its state. See
  /// `choice` in FORMAT.md.
  final Map<String, String> choices;

  /// The white die-cut margin; 0 for none. By default it grows with [size].
  final double? border;
  final Color borderColor;

  /// The thin line round the border, or null for none.
  final Color? edge;

  /// Recolours the dark shapes, for one-colour icons.
  final Color? tint;

  /// What to watch, in global coordinates. Wins over [LookAtPointer].
  final ValueListenable<Offset?>? lookAt;
  final bool blinks;

  /// Whether moves in the drawing play, like an arm that waves.
  final bool moves;

  /// Told whenever it goes to another state by itself, by a tap or through its
  /// [controller]. Not when you set [mood]: you know that already.
  final ValueChanged<String>? onState;

  /// Hops, then calls this.
  final VoidCallback? onTap;
  final StickerController? controller;

  /// What screen readers say. Without one, a sticker that cannot be tapped is
  /// treated as decoration and skipped.
  final String? semanticLabel;

  @override
  State<Sticker> createState() => _StickerState();
}

class _StickerState extends State<Sticker> with SingleTickerProviderStateMixin, ClockMixin {
  late final StickerLife _life = _born();
  Drawing? _known;

  StickerLife _born() => StickerLife(clock, blinks: widget.blinks)
    ..colors = widget.colors
    ..moves = widget.moves
    ..onState = (s) {
      if (_told) return;
      // An app may answer with setState, which has to wait until this build is over.
      _building ? scheduleMicrotask(() => mounted ? widget.onState?.call(s) : null) : widget.onState?.call(s);
    };

  bool _told = false, _building = false;

  static final Set<String> _missed = {};

  Drawing? get _drawing => widget.drawing ?? Stickers.find(widget.name);

  void _meet() {
    final d = _drawing;
    if (d == null || identical(d, _known)) return;
    _life._of = d;
    if (_known?.name != d.name) {
      _life._check(widget.mood);
      _life._values.clear();
      _life._chosen.clear();
      _life._dressed = null;
      widget.choices.forEach(_life.choose);
      for (final MapEntry(:key, :value) in widget.inputs.entries) {
        _life._values[key] = value.toDouble();
        if (d.script.input(key) == null) _life._checkInput(key, d.script);
      }
    }
    _known?.name == d.name ? _life.relearn(d.script) : _life.meet(d.script, widget.mood);
    _known = d;
  }

  @override
  void initState() {
    super.initState();
    widget.controller?._life = _life;
    Stickers.changes.addListener(_arrived);
    if (widget.drawing == null && !Stickers.ready) Stickers.load();
    _meet();
  }

  void _arrived() => setState(_meet);

  @override
  void didUpdateWidget(Sticker old) {
    super.didUpdateWidget(old);
    _life
      ..colors = widget.colors
      ..blinks = widget.blinks
      ..moves = widget.moves;
    _meet();
    _building = true;
    for (final MapEntry(:key, :value) in widget.inputs.entries) {
      if (old.inputs[key] != value) _life.set(key, value);
    }
    for (final MapEntry(:key, :value) in widget.choices.entries) {
      if (old.choices[key] != value) _life.choose(key, value);
    }
    _building = false;
    if (old.mood != widget.mood) {
      _told = true;
      _life.go(widget.mood ?? _life.home);
      _told = false;
    }
    if (old.controller != widget.controller && old.controller?._life == _life) old.controller?._life = null;
    widget.controller?._life = _life;
  }

  @override
  void dispose() {
    Stickers.changes.removeListener(_arrived);
    if (widget.controller?._life == _life) widget.controller?._life = null;
    super.dispose();
  }

  void _tap() {
    // A drawing that answers taps in its own way does not hop as well.
    if (!_life.fire('tap')) _life.jump();
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final d = _drawing;
    if (d == null && Stickers.ready && (Stickers.strict || _missed.add(widget.name))) {
      final near = closest(widget.name, Stickers.names);
      final wrong = FlutterError.fromParts([
        ErrorSummary('There is no sticker called "${widget.name}".${near == null ? '' : ' Did you mean "$near"?'}'),
        ErrorHint('Add your own with Stickers.load([\'assets/my.sticker\']) before runApp. Loaded now: ${Stickers.names.join(', ')}.'),
      ]);
      if (Stickers.strict) throw wrong;
      FlutterError.reportError(FlutterErrorDetails(exception: wrong, library: 'wobbo', silent: true));
    }
    Widget w = _RawSticker(
      life: _life,
      drawing: d,
      width: widget.size,
      border: widget.border ?? (widget.size * .02).clamp(1.5, 5),
      borderColor: widget.borderColor,
      edge: widget.edge,
      tint: widget.tint,
      lookAt: widget.lookAt ?? context.dependOnInheritedWidgetOfExactType<_PointerScope>()?.at,
    );
    final taps = widget.onTap != null || (d != null && d.script.triggers.any((t) => t.event == 'tap'));
    if (taps) w = GestureDetector(onTap: _tap, child: w);
    final label = widget.semanticLabel ?? (taps ? (d?.name ?? widget.name).replaceAll('_', ' ') : null);
    return label == null ? ExcludeSemantics(child: w) : Semantics(label: label, button: taps, image: !taps, child: w);
  }
}

class _RawSticker extends LeafRenderObjectWidget {
  const _RawSticker({
    required this.life,
    required this.drawing,
    required this.width,
    required this.border,
    required this.borderColor,
    required this.edge,
    required this.tint,
    required this.lookAt,
  });
  final StickerLife life;
  final Drawing? drawing;
  final double width, border;
  final Color borderColor;
  final Color? edge, tint;
  final ValueListenable<Offset?>? lookAt;

  @override
  RenderSticker createRenderObject(BuildContext context) => RenderSticker(life)..show(this);
  @override
  void updateRenderObject(BuildContext context, RenderSticker r) => r.show(this);
}

/// Paints one sticker in its own layer.
class RenderSticker extends RenderBox {
  RenderSticker(this._life);
  StickerLife _life;
  late _RawSticker _w;
  bool _set = false;

  // ignore: library_private_types_in_public_api
  void show(_RawSticker w) {
    if (!_set) {
      _set = true;
      _w = w;
      return;
    }
    final old = _w;
    if (attached) _listen(false);
    _w = w;
    _life = w.life..seen = !_away.contains(this);
    if (attached) _listen(true);
    if (old.lookAt != w.lookAt && w.lookAt?.value == null) _life.look(null);
    old.width != w.width || old.drawing != w.drawing ? markNeedsLayout() : markNeedsPaint();
  }

  void _listen(bool on) {
    if (on) {
      _life.clock.addListener(_tick);
      _w.lookAt?.addListener(_watch);
    } else {
      _life.clock.removeListener(_tick);
      _w.lookAt?.removeListener(_watch);
    }
  }

  void _watch() {
    if (!attached || !hasSize || _away.contains(this)) return;
    final at = _w.lookAt!.value;
    _life.look(at == null ? null : globalToLocal(at), Offset(size.width / 2, size.height * .45));
  }

  /// Those that nobody can see. Each frame drawn for any other reason, like a
  /// scroll, is a chance that one came back; without frames nothing can.
  static final Set<RenderSticker> _away = Set.identity();
  static bool _watching = false;

  bool _painted = true, _unpainted = false;
  double _looked = 0;

  void _tick() {
    markNeedsPaint();
    if (_away.contains(this)) return;
    final now = _life.clock.now, unpainted = !_painted;
    _painted = false;
    if (!unpainted && now - _looked < .5) return;
    _looked = now;
    if (!unpainted && _inSight) return;
    _unpainted = unpainted;
    _away.add(this);
    StickerLife._crowd--;
    _life.seen = false;
    if (_watching) return;
    _watching = true;
    SchedulerBinding.instance.addPersistentFrameCallback((_) {
      if (_away.isEmpty) return;
      for (final r in [..._away]) {
        if (!r._unpainted && r._inSight) r._back();
      }
    });
  }

  void _back() {
    if (!_away.remove(this)) return;
    StickerLife._crowd++;
    _painted = true;
    _looked = _life.clock.now;
    _life.seen = true;
  }

  bool get _inSight {
    if (!hasSize) return false;
    var r = (Offset.zero & size).inflate(size.longestSide * .3);
    RenderObject child = this;
    for (RenderObject? p = parent; p != null; child = p, p = p.parent) {
      if (!p.paintsChild(child)) return false;
      final t = Matrix4.identity();
      p.applyPaintTransform(child, t);
      r = MatrixUtils.transformRect(t, r);
      final clip = p is RenderView ? p.paintBounds : p.describeApproximatePaintClip(child);
      if (clip != null) r = r.intersect(clip);
      if (r.width <= 0 || r.height <= 0) return false;
    }
    return true;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    StickerLife._crowd++;
    _painted = true;
    _listen(true);
  }

  @override
  void detach() {
    _back();
    StickerLife._crowd--;
    _listen(false);
    super.detach();
  }

  /// A blink here must not repaint the neighbours.
  @override
  bool get isRepaintBoundary => true;

  Size _size(BoxConstraints c) {
    final d = _w.drawing;
    return c.constrainSizeAndAttemptToPreserveAspectRatio(Size(_w.width, d == null ? _w.width : _w.width * d.height / d.width));
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => _size(constraints);
  @override
  void performLayout() => size = _size(constraints);
  @override
  double computeMinIntrinsicWidth(double height) => _w.width;
  @override
  double computeMaxIntrinsicWidth(double height) => _w.width;
  @override
  double computeMinIntrinsicHeight(double width) => _size(const BoxConstraints()).height;
  @override
  double computeMaxIntrinsicHeight(double width) => _size(const BoxConstraints()).height;
  @override
  bool hitTestSelf(Offset position) => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    _painted = true;
    if (_unpainted) {
      _unpainted = false;
      _back();
    }
    final d = _w.drawing;
    if (d == null) return;
    final k = m.min(size.width / d.width, size.height / d.height), s = Size(d.width * k, d.height * k);
    final c = context.canvas
      ..save()
      ..translate(offset.dx + (size.width - s.width) / 2, offset.dy + (size.height - s.height) / 2);
    _life.paint(c, s, d, border: _w.border, borderColor: _w.borderColor, edge: _w.edge, tint: _w.tint);
    c.restore();
  }
}
