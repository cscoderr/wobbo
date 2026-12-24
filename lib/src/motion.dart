import 'dart:async';
import 'dart:math' as m;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Drives springs and timers.
///
/// Attached to a [TickerProvider] it follows the display and sleeps when
/// nothing moves, so an idle screen draws no frames. Left detached, call [step]
/// yourself: every frame is then reproducible, for tests and films.
class Clock extends ChangeNotifier {
  double now = 0;

  /// Quicker springs that never overshoot.
  bool reduceMotion = false;

  /// How lively every spring on this clock is: 0 calm, 1 as designed, 1.5 silly.
  double bounce = 1;

  /// Called every step, before the springs move. For flicks and custom motion.
  void Function(double dt)? onStep;

  /// True while something that is not a spring needs frames.
  bool Function() ambient = () => false;

  final Set<Object> _busy = Set.identity();

  /// Asks for frames for as long as [who] has something moving.
  void busy(Object who, bool yes) {
    if (!yes) {
      _busy.remove(who);
    } else if (_busy.add(who)) {
      wake();
    }
  }

  final List<Spring> _springs = [];
  final List<(double, VoidCallback)> _timers = [];
  Ticker? _ticker;
  Timer? _alarm;
  Duration? _last;

  bool get awake => _ticker?.isActive ?? false;

  /// Follows the display. Leave detached to step by hand.
  void attach(TickerProvider vsync) {
    _ticker = vsync.createTicker(_tick);
    wake();
  }

  void _tick(Duration t) {
    final dt = _last == null ? 1 / 120 : (t - _last!).inMicroseconds / 1e6;
    _last = t;
    // After a stall, carry on from where things were rather than jumping.
    step(dt.clamp(0, 1 / 20));
    if (_springs.every((s) => s.settled) && _busy.isEmpty && !ambient()) _sleep();
  }

  void step(double dt) {
    now += dt;
    for (final due in [..._timers.where((e) => e.$1 <= now)]) {
      if (_timers.remove(due)) due.$2();
    }
    onStep?.call(dt);
    for (final s in [..._springs]) {
      s._step(dt);
    }
    notifyListeners();
  }

  /// Runs [f] after [seconds] of animation time, so replays stay in step.
  /// (A plain Timer or Future.delayed would not.)
  void after(double seconds, VoidCallback f) {
    _timers.add((now + seconds, f));
    wake();
  }

  /// Forgets a spring made for one short-lived thing.
  void remove(Spring s) => _springs.remove(s);

  void wake() {
    _alarm?.cancel();
    _alarm = null;
    final t = _ticker;
    if (t != null && !t.isActive) {
      _last = null;
      t.start();
    }
  }

  void _sleep() {
    _ticker!.stop();
    if (_timers.isEmpty) return;
    final next = _timers.map((e) => e.$1).reduce(m.min);
    _alarm = Timer(Duration(microseconds: ((next - now) * 1e6).ceil()), () {
      now = next;
      wake();
    });
  }

  @override
  void dispose() {
    _alarm?.cancel();
    _ticker?.dispose();
    _ticker = null;
    _timers.clear();
    super.dispose();
  }
}

/// Gives a [State] its own [clock], which stops with the widget and follows the
/// system's Reduce Motion setting.
///
/// ```dart
/// class _MyState extends State<My> with SingleTickerProviderStateMixin, ClockMixin {
///   late final lift = Spring(clock, 0);
/// ```
mixin ClockMixin<T extends StatefulWidget> on State<T>, SingleTickerProviderStateMixin<T> {
  final Clock clock = Clock();

  @override
  void initState() {
    super.initState();
    clock.attach(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    clock.reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  }

  @override
  void dispose() {
    clock.dispose();
    super.dispose();
  }
}

/// A damped spring solved in closed form: any step size lands on the same
/// curve. Retargeting keeps the current position and velocity, so it can be
/// interrupted at any moment without a jump.
///
/// [response] is roughly the seconds it takes; [damping] 1 never overshoots.
class Spring {
  Spring(this.clock, this.x, {this.response = .4, this.damping = .85}) : target = x {
    clock._springs.add(this);
  }

  final Clock clock;
  double response, damping;
  double x, v = 0, target;

  bool get settled => x == target && v == 0;

  void to(double t, {double? response, double? damping, double? velocity}) {
    target = t;
    this.response = response ?? this.response;
    this.damping = damping ?? this.damping;
    if (velocity != null) v = velocity;
    clock.wake();
  }

  /// Follows a finger: moves there now and forgets any motion.
  void snap(double t) {
    x = target = t;
    v = 0;
    clock.wake();
  }

  /// A nudge that settles back where it was: a wobble, a bounce, a shake.
  void kick(double velocity) {
    v += velocity;
    clock.wake();
  }

  void _step(double dt) {
    if (dt <= 0 || settled) return;
    final d = x - target;
    if (d.abs() < 1e-4 && v.abs() < 1e-3) {
      x = target;
      v = 0;
      return;
    }
    final z = clock.reduceMotion || damping >= 1 ? 1.0 : (1 - (1 - damping) * clock.bounce).clamp(.14, 1.0), w = 2 * m.pi / (clock.reduceMotion ? m.min(response, .25) : response);
    final double off;
    if (z < .9999) {
      final wd = w * m.sqrt(1 - z * z), e = m.exp(-z * w * dt), b = (v + z * w * d) / wd;
      final c = m.cos(wd * dt), s = m.sin(wd * dt);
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

/// Where a flick at [v] units/s comes to rest under exponential decay.
/// UIScrollView's normal rate is about 2.0 /s, its fast rate about 10 /s.
double landing(double x, double v, {double rate = 4.8}) => x + v / rate;

/// Drag past a limit: the content follows only part of the way.
double rubber(double x, double lo, double hi, {double give = 60}) {
  double past(double d) => give * (1 - 1 / (d / give * .55 + 1));
  if (x < lo) return lo - past(lo - x);
  if (x > hi) return hi + past(x - hi);
  return x;
}

/// Straight-line mix of [a] and [b].
double lerp(double a, double b, double t) => a + (b - a) * t;

/// Holds [t] between 0 and 1.
double unit(double t) => t < 0 ? 0 : (t > 1 ? 1 : t);

/// Progress of [t] through the window [a]..[b], held at 0 and 1 outside it.
double ramp(double t, double a, double b) => unit((t - a) / (b - a));

/// Eases both ends of a 0 to 1 progress.
double smooth(double t) => t * t * (3 - 2 * t);
