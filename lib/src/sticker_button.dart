import 'dart:math' as m;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wobbo_core/wobbo_core.dart' show Act;

import 'drawing.dart';
import 'hand.dart';
import 'motion.dart';
import 'slab.dart';
import 'sticker.dart';

/// Words on a button.
class _Words extends StatelessWidget {
  const _Words(this.text, {this.note, required this.color, this.size = 21, this.align = Alignment.center});
  final String text;
  final String? note;
  final Color color;
  final double size;
  final Alignment align;
  @override
  Widget build(BuildContext context) => Align(
    alignment: align,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: align.x < 0 ? CrossAxisAlignment.start : CrossAxisAlignment.center,
          children: [
            Text(
              text,
              style: TextStyle(fontSize: size, fontWeight: FontWeight.w800, height: 1.15, color: color),
            ),
            if (note != null)
              Text(
                note!,
                style: TextStyle(fontSize: size * .64, fontWeight: FontWeight.w600, height: 1.2, color: color.withValues(alpha: .86)),
              ),
          ],
        ),
      ),
    ),
  );
}

/// Room on the left for words, up to where the sticker stands.
double _room(Alignment sticker) => ((sticker.x.abs() + 1) / 2 - .06).clamp(.4, 1);
Widget _beside(Alignment sticker, Widget words) => FractionallySizedBox(alignment: Alignment.centerLeft, widthFactor: _room(sticker), child: words);

/// How a button gives way: it sinks, leans towards the finger, and shakes up
/// whoever is on it.
mixin _Give<T extends StatefulWidget> on State<T>, SingleTickerProviderStateMixin<T>, ClockMixin<T> {
  late final sink = Spring(clock, 0), tiltX = Spring(clock, 0, response: .3, damping: .55), tiltY = Spring(clock, 0, response: .3, damping: .55);
  late final squash = Spring(clock, 0, response: .32, damping: .42), lift = Spring(clock, 0, response: .4, damping: .5);
  final rider = StickerController();

  Offset get tilt => Offset(tiltX.x, tiltY.x);

  /// Off the ground, and pressed flat when it comes down hard.
  double get up => m.max(0, lift.x);
  double get flat => (squash.x - m.min(0, lift.x) / 90).clamp(-.3, .7);

  void lean(Offset at) {
    // The page may have taken the button away from under the finger.
    if (!mounted) return;
    final s = context.size ?? const Size(1, 1), x = (at.dx / s.width * 2 - 1).clamp(-1.0, 1.0), y = (at.dy / s.height * 2 - 1).clamp(-1.0, 1.0);
    // A long button does not tip as far as a small one.
    tiltX.to(-x * .16 * m.min(1, 150 / s.width));
    tiltY.to(y * .1);
  }

  void down(Offset at) {
    sink.to(1, response: .12, damping: 1);
    squash.to(.2, response: .14, damping: .8);
    lean(at);
    HapticFeedback.lightImpact();
  }

  void let({bool hop = true}) {
    if (!mounted) return;
    sink.to(0, response: .34, damping: .4);
    squash.to(0, response: .32, damping: .42);
    tiltX.to(0);
    tiltY.to(0);
    if (hop) _hop();
  }

  /// Everything a button repaints for: its own movement, and drawings arriving.
  late final Listenable moving = Listenable.merge([clock, Stickers.changes]);
  bool focused = false;

  void _hop() => clock.reduceMotion ? null : lift.kick(430);

  /// Lets a keyboard do what a tap does.
  Widget keyed(VoidCallback? onTap, Widget child) {
    void press() {
      down(context.size!.center(Offset.zero));
      clock.after(.1, () => let(hop: false));
      onTap!();
    }

    return FocusableActionDetector(
      enabled: onTap != null,
      mouseCursor: onTap == null ? MouseCursor.defer : SystemMouseCursors.click,
      onShowFocusHighlight: (on) => setState(() => focused = on),
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => press()),
        ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(onInvoke: (_) => press()),
      },
      child: child,
    );
  }

  Widget tappable({required String label, required VoidCallback? onTap, required WidgetBuilder builder, bool? toggled, bool? selected, bool hop = true}) {
    final tap = onTap == null
        ? null
        : () {
            if (hop) _hop();
            onTap();
          };
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      toggled: toggled,
      selected: selected,
      onTap: tap,
      excludeSemantics: true,
      child: keyed(
        tap,
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: tap,
          child: Listener(
            onPointerDown: onTap == null ? null : (e) => down(e.localPosition),
            onPointerMove: onTap == null ? null : (e) => sink.target > 0 ? lean(e.localPosition) : null,
            onPointerUp: onTap == null ? null : (_) => let(hop: false),
            onPointerCancel: onTap == null ? null : (_) => let(hop: false),
            child: AnimatedBuilder(animation: moving, builder: (context, _) => builder(context)),
          ),
        ),
      ),
    );
  }
}

Color _off(Color c) {
  final h = HSLColor.fromColor(c);
  return h.withSaturation(h.saturation * .2).withLightness(lerp(h.lightness, .74, .7)).toColor();
}

/// Where the sticker of a [StickerButton] is.
enum Perch {
  /// Stands on it.
  on,

  /// Looks over the far edge, holding on with both hands.
  top,

  /// Hangs from the near edge, and swings.
  bottom,

  /// Leans out from behind one side.
  left,
  right,
}

/// How the sticker of a [StickerButton] goes to the other end.
enum Crossing {
  /// Jumps across, head over heels.
  hop,

  /// Shoots along the button like a rocket, and turns round for the way back.
  shoot,
}

/// A thick button in 3D, with a sticker standing on it.
///
/// It leans to the finger and sinks. The sticker ducks, and hops when you let go.
/// It is as wide as it may be, and needs a width: put it in an [Expanded] or a
/// [SizedBox] inside a [Row]. The sticker sticks out, so leave room for it.
///
/// ```dart
/// StickerButton('Get started', sticker: 'whale', onTap: start)
/// StickerButton('Hang on', sticker: 'panda', perch: Perch.bottom, onTap: wait)
/// StickerButton('Send', sticker: 'rocket', crossing: Crossing.shoot, onTap: send)
/// ```
class StickerButton extends StatefulWidget {
  const StickerButton(
    this.label, {
    super.key,
    required this.onTap,
    this.sticker,
    this.mood,
    this.color,
    this.textColor,
    this.note,
    this.child,
    this.height = 72,
    this.stickerSize = 88,
    this.stickerAt,
    this.perch = Perch.on,
    this.crossing,
    this.handColor,
    this.selected = false,
    this.moves = true,
    this.radius = 26,
    this.depth = 24,
  });

  /// What it says, to screen readers too.
  final String label;

  /// A smaller second line.
  final String? note;

  /// Null switches it off: it stays down, and whoever is on it sleeps.
  final VoidCallback? onTap;
  final String? sticker, mood;

  /// By default the theme's primary colour, with words that can be read on it.
  final Color? color, textColor;

  /// Printed on the button, instead of [label] and [note].
  final Widget? child;
  final double height, stickerSize, radius, depth;

  /// Where on the button the sticker's feet are. When it holds an edge, where
  /// along that edge.
  final Alignment? stickerAt;

  /// Whether it stands on the button or holds on to one of its edges.
  final Perch perch;

  /// Every tap sends the sticker to the other end, this way. Only for [Perch.on].
  final Crossing? crossing;

  /// Of the hands that hold on. By default the colour of the sticker's face.
  final Color? handColor;

  /// Stays halfway down.
  final bool selected;

  /// Whether the sticker's own moves play, like a tail that waves.
  final bool moves;

  @override
  State<StickerButton> createState() => _StickerButtonState();
}

class _StickerButtonState extends State<StickerButton> with SingleTickerProviderStateMixin, ClockMixin, _Give {
  late final _held = Spring(clock, _rest, response: .3, damping: .6);
  late final _side = Spring(clock, 0, response: .55, damping: .72), _aim = Spring(clock, 0, response: .4, damping: .6), _swing = Spring(clock, 0, response: .9, damping: .16);
  double get _rest => widget.onTap == null ? .8 : (widget.selected ? .62 : 0);

  @override
  void didUpdateWidget(StickerButton old) {
    super.didUpdateWidget(old);
    _held.to(_rest);
    if (widget.selected && !old.selected && !clock.reduceMotion) lift.kick(300);
  }

  void _tap() {
    final there = 1 - _side.target;
    if (widget.crossing == Crossing.hop) _side.to(there, response: .55, damping: .72);
    if (widget.crossing == Crossing.shoot) {
      _side.to(there, response: .5, damping: .78);
      rider.go(Mood.laugh);
      clock.after(.62, () {
        if (_side.target != there) return;
        _aim.to(there);
        rider.go(widget.mood ?? Mood.calm);
      });
    }
    if (widget.perch == Perch.bottom && !clock.reduceMotion) _swing.kick(_swing.v < 0 ? -3.4 : 3.4);
    widget.onTap!();
  }

  /// How much a shooting sticker lies on its side.
  double get _flat => unit((_side.v.abs() - .15) * 2.2);

  void _trail(Canvas c, Size size, Alignment at, double side) {
    final fast = unit(_side.v.abs() / 3.2);
    if (fast < .02) return;
    final x = Alignment(at.x * (1 - 2 * side), 0).alongSize(size).dx, way = -(_side.v * -at.x).sign, y = at.alongSize(size).dy - widget.stickerSize * .1;
    final long = way * fast * size.width * .62;
    c.clipRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(widget.radius)));
    for (final (wide, reach, color) in const [(30.0, 1.0, Color(0xFFFF6B2C)), (19.0, .74, Color(0xFFFFB020)), (9.0, .46, Color(0xFFFFF3C4))]) {
      final to = Offset(x + long * reach, y);
      c.drawPath(
        Path()
          ..moveTo(x, y - wide / 2)
          ..quadraticBezierTo(x + long * reach * .5, y - wide * .34, to.dx, to.dy)
          ..quadraticBezierTo(x + long * reach * .5, y + wide * .34, x, y + wide / 2)
          ..close(),
        Paint()..color = color.withValues(alpha: .92 * fast),
      );
    }
  }

  Widget get _face => Sticker(widget.sticker!, size: widget.stickerSize, controller: rider, moves: widget.moves, mood: widget.onTap == null ? Mood.asleep : widget.mood);

  /// The sticker beside the button, and its hands over the edge.
  (SlabLayer?, SlabLayer) _holding(Alignment at) {
    final size = widget.stickerSize, skin = widget.handColor ?? handsOf(widget.sticker!), d = Stickers.find(widget.sticker!);
    final box = d == null
        ? const Rect.fromLTRB(.1, .05, .9, .92)
        : Rect.fromLTRB(d.bounds.left / d.width, d.bounds.top / d.height, d.bounds.right / d.width, d.bounds.bottom / d.height);
    final press = m.max(sink.x, widget.onTap == null ? .5 : 0.0), apart = size * box.width * .5 + 4;

    Widget body(Offset middle, double turn) => Positioned(
      left: middle.dx - size / 2,
      top: middle.dy - size / 2,
      width: size,
      height: size,
      child: IgnorePointer(
        child: Transform.rotate(angle: turn, child: _face),
      ),
    );
    Widget painted(void Function(Canvas) paint) => Positioned.fill(
      child: IgnorePointer(child: CustomPaint(painter: _Painted(paint))),
    );
    void hand(Canvas c, Offset at, Offset inward, Offset along, double scale) => _hand(c, skin, at, inward, along, scale, 1 - press * .35);

    if (widget.perch == Perch.left || widget.perch == Perch.right) {
      final way = widget.perch == Perch.left ? 1.0 : -1.0;
      Offset edge(View3 v, Size s, double h) => v.point(Offset(way > 0 ? 0 : s.width, at.alongSize(s).dy), h);
      return (
        (v, s, h) => [body(edge(v, s, h) + Offset(way * (press * size * .22 - size * .16 - up * .25), -size * .16), -way * (.32 - press * .2))],
        (v, s, h) => [painted((c) => hand(c, edge(v, s, h) + const Offset(0, 4), Offset(way, 0), const Offset(0, 1), .78))],
      );
    }
    if (widget.perch == Perch.bottom) {
      final arm = 12 + press * 10 + up * .2, grip = apart * .86;
      Offset edge(View3 v, Size s, double h, double dx) => v.point(Offset(at.alongSize(s).dx + dx, s.height), h);
      return (
        null,
        (v, s, h) {
          final o = edge(v, s, h, 0), wall = v.point(Offset(at.alongSize(s).dx, s.height), 0).dy - o.dy;
          final middle = o + Offset(0, wall + arm + size / 2 - size * box.top);
          return [
            // Everything below the hands turns round the point between them.
            Positioned.fill(
              child: Transform.rotate(
                angle: _swing.x * .3,
                origin: o - s.center(Offset.zero),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    painted((c) {
                      for (final x in [-1.0, 1.0]) {
                        _arm(c, skin, o + Offset(x * grip, 0), middle + Offset(x * size * box.width * .36, size * .06), 11);
                      }
                    }),
                    body(middle, 0),
                  ],
                ),
              ),
            ),
            painted((c) {
              for (final x in [-grip, grip]) {
                hand(c, edge(v, s, h, x), const Offset(0, -1), const Offset(1, 0), .66);
              }
            }),
          ];
        },
      );
    }
    Offset edge(View3 v, Size s, double h, double dx) => v.point(Offset(at.alongSize(s).dx + dx, 0), h);
    return (
      (v, s, h) => [body(edge(v, s, h, 0) + Offset(0, size * (.5 - box.top - box.height * .62) + press * size * .3 - up * .5), 0)],
      (v, s, h) => [
        painted((c) {
          for (final x in [-apart, apart]) {
            hand(c, edge(v, s, h, x), const Offset(0, 1), const Offset(1, 0), .78);
          }
        }),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = widget, on = w.onTap != null, plain = w.color ?? Theme.of(context).colorScheme.primary, color = on ? plain : _off(plain);
    final stands = w.sticker != null && w.perch == Perch.on;
    final at = w.stickerAt ?? (stands ? Alignment(w.crossing == null ? .68 : -.68, .35) : Alignment.center);
    Widget words(Alignment align) => _Words(w.label, note: w.note, color: (on ? w.textColor : null) ?? inkOn(color), align: align);
    return SizedBox(
      height: w.height,
      child: tappable(
        label: w.note == null ? w.label : '${w.label}, ${w.note}',
        onTap: on ? _tap : null,
        selected: w.selected ? true : null,
        builder: (_) {
          final side = _side.x, shoots = w.crossing == Crossing.shoot;
          final (back, front) = w.sticker == null || stands ? (null, null) : _holding(at);
          return Slab(
            color: color,
            radius: w.radius,
            depth: w.depth,
            ring: focused,
            sink: m.max(_held.x, sink.x),
            tilt: tilt,
            squash: flat,
            lift: up + (w.crossing == Crossing.hop && !clock.reduceMotion ? 1.8 * w.stickerSize * unit(side) * (1 - unit(side)) : 0),
            // Feet first at the ends, nose first on the way.
            turn: switch (w.crossing) {
              Crossing.shoot => -at.x.sign * (1 - 2 * _aim.x) * m.pi / 2 * _flat,
              Crossing.hop when !clock.reduceMotion => -at.x.sign * unit(side) * 2 * m.pi,
              _ => 0,
            },
            surface: shoots ? CustomPaint(painter: _Painted((c) => _trail(c, context.size!, at, side))) : null,
            riderAt: Alignment(at.x * (1 - 2 * side), at.y),
            riderSize: w.stickerSize,
            feet: feetOf(w.sticker),
            rider: stands ? _face : null,
            back: back,
            front: front,
            child:
                w.child ??
                switch ((stands, w.crossing != null)) {
                  (true, true) => LayoutBuilder(
                    builder: (_, box) =>
                        Transform.translate(offset: Offset(box.maxWidth * (1 - _room(at)) * (at.x < 0 ? 1 - side : side), 0), child: _beside(at, words(Alignment.center))),
                  ),
                  (true, false) => _beside(at, words(Alignment.centerLeft)),
                  _ => words(Alignment.center),
                },
          );
        },
      ),
    );
  }
}

void _hand(Canvas c, Color skin, Offset at, Offset inward, Offset along, double scale, double hold) {
  c
    ..save()
    ..translate(at.dx, at.dy)
    ..scale(scale);
  drawHand(c, skin, Offset.zero, inward, along, hold: hold);
  c.restore();
}

void _arm(Canvas c, Color skin, Offset from, Offset to, double thick) {
  for (final (wide, color) in [(thick + 2, Color.lerp(skin, const Color(0xFF2A1208), .3)!), (thick, skin)]) {
    c.drawLine(
      from,
      to,
      Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = wide
        ..color = color,
    );
  }
}

class _Painted extends CustomPainter {
  _Painted(this.how);
  final void Function(Canvas) how;
  @override
  void paint(Canvas canvas, Size size) => how(canvas);
  @override
  bool shouldRepaint(_Painted old) => true;
}

/// Hold it, and the sticker's arm stretches to the other end. When the hand gets
/// there it holds on, and the rest follows. Let go too soon, and it snaps back.
///
/// ```dart
/// ReachButton('Hold to delete', sticker: 'monkey', onDone: delete)
/// ```
class ReachButton extends StatefulWidget {
  const ReachButton(
    this.label, {
    super.key,
    required this.sticker,
    required this.onDone,
    this.color,
    this.fillColor,
    this.textColor,
    this.handColor,
    this.seconds = 1.4,
    this.height = 80,
    this.stickerSize = 92,
    this.radius = 28,
    this.depth = 26,
  });
  final String label, sticker;

  /// Called when the hand gets there. Null switches it off.
  final VoidCallback? onDone;

  /// [fillColor] follows the hand. [handColor] is the sticker's own by default.
  final Color? color, fillColor, textColor, handColor;

  /// How long the way across takes.
  final double seconds;
  final double height, stickerSize, radius, depth;
  @override
  State<ReachButton> createState() => _ReachButtonState();
}

class _ReachButtonState extends State<ReachButton> with SingleTickerProviderStateMixin, ClockMixin, _Give {
  late final _reach = Spring(clock, 0, response: .42, damping: .38), _body = Spring(clock, 0, response: .46, damping: .62);
  int? _finger;
  int _notch = 0;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    clock.onStep = (dt) {
      if (_finger == null || _done) return;
      final x = m.max(0.0, _reach.x) + dt / widget.seconds;
      if (x >= 1) return _finish();
      _reach.snap(x);
      final notch = (x * 10).floor();
      if (notch != _notch) HapticFeedback.selectionClick();
      _notch = notch;
    };
  }

  void _down(PointerDownEvent e) {
    if (_finger != null || _done || widget.onDone == null) return;
    _finger = e.pointer;
    clock.busy(this, true);
    rider.go(Mood.surprised);
    down(e.localPosition);
  }

  void _up(int pointer) {
    if (pointer != _finger || !mounted) return;
    _finger = null;
    clock.busy(this, false);
    let(hop: false);
    if (_done) return;
    rider.go(Mood.calm);
    _reach.to(0, response: .42, damping: .38);
  }

  void _finish() {
    if (_done) return;
    _done = true;
    // This finger has done its work. Holding on does not do it twice.
    if (_finger != null) let(hop: false);
    _finger = null;
    clock.busy(this, false);
    HapticFeedback.mediumImpact();
    _reach.to(1, response: .2, damping: 1);
    rider.go(Mood.laugh);
    clock
      ..after(.14, () {
        _body.to(1, response: .46, damping: .62);
        if (!clock.reduceMotion) lift.kick(420);
      })
      ..after(1.7, () {
        _done = false;
        rider.go(Mood.calm);
        _body.to(0, response: .5, damping: .75);
        _reach.to(0, response: .5, damping: .75);
        if (!clock.reduceMotion) lift.kick(300);
      });
    widget.onDone?.call();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget, on = w.onDone != null, plain = w.color ?? Theme.of(context).colorScheme.primary, color = on ? plain : _off(plain), skin = w.handColor ?? handsOf(w.sticker);
    final tap = on ? _finish : null;
    return Semantics(
      button: true,
      enabled: on,
      label: w.label,
      onTap: tap,
      excludeSemantics: true,
      child: keyed(
        tap,
        // Takes the touch, so that a page does not scroll away under a held finger.
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onLongPress: on ? () {} : null,
          child: Listener(
            onPointerDown: _down,
            onPointerMove: (e) {
              if (mounted && e.pointer == _finger && !(Offset.zero & context.size!).inflate(48).contains(e.localPosition)) _up(e.pointer);
            },
            onPointerUp: (e) => _up(e.pointer),
            onPointerCancel: (e) => _up(e.pointer),
            child: SizedBox(
              height: w.height,
              child: LayoutBuilder(
                builder: (_, box) => AnimatedBuilder(
                  animation: moving,
                  builder: (_, _) {
                    final wide = box.maxWidth, inset = w.stickerSize * .5 + 2, body = lerp(inset, wide - inset, _body.x);
                    final hand = lerp(inset + w.stickerSize * .4, wide - 15, _reach.x), y = w.height * .74;
                    return Slab(
                      color: color,
                      radius: w.radius,
                      depth: w.depth,
                      ring: focused,
                      sink: on ? sink.x : .8,
                      tilt: tilt,
                      fill: _reach.x <= .001 ? 0 : unit(hand / wide),
                      fillColor: w.fillColor,
                      squash: flat * .7,
                      lift: up,
                      turn: _done ? 0 : _reach.x * .12,
                      riderAt: Alignment(body / wide * 2 - 1, .4),
                      riderSize: w.stickerSize,
                      feet: feetOf(w.sticker),
                      rider: Sticker(w.sticker, size: w.stickerSize, controller: rider, mood: on ? null : Mood.asleep),
                      surface: CustomPaint(
                        painter: _Painted((c) {
                          _arm(c, skin, Offset(body, y - 4), Offset(hand, y), lerp(15, 9, unit(_reach.x)));
                          _hand(c, skin, Offset(hand, y), const Offset(1, 0), const Offset(0, 1), .74, .8 + .3 * _reach.x);
                        }),
                      ),
                      child: Padding(
                        padding: EdgeInsets.only(left: inset * 2 - 12, right: 14, bottom: w.height * .2),
                        child: Opacity(
                          opacity: unit(1 - _body.x * 2.5),
                          child: _Words(w.label, color: (on ? w.textColor : null) ?? inkOn(color)),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A button to hold: the sticker on it is pressed down like a spring. Let go,
/// and it flies off.
///
/// ```dart
/// HoldButton('Launch', note: 'Hold', sticker: 'moon_rocket', onRelease: (charge) => launch(charge))
/// ```
///
/// Sliding well away before letting go is a change of mind.
class HoldButton extends StatefulWidget {
  const HoldButton(
    this.label, {
    super.key,
    required this.sticker,
    required this.onRelease,
    this.onTap,
    this.onCharge,
    this.color,
    this.fillColor,
    this.textColor,
    this.note,
    this.child,
    this.stickerKey,
    this.flies = true,
    this.seconds = 2.4,
    this.height = 80,
    this.stickerSize = 104,
    this.stickerAt = const Alignment(.6, .3),
    this.radius = 30,
    this.depth = 32,
  });
  final String label, sticker;
  final String? note;

  /// Told how far it was charged, from 0 to 1. Null switches it off.
  final ValueChanged<double>? onRelease;

  /// For a short tap, a keyboard and screen readers. Without it, a keyboard and
  /// screen readers get a full charge, and a short tap does nothing.
  final VoidCallback? onTap;

  /// Follows the charge, and gets null when it is over.
  final ValueChanged<double?>? onCharge;

  /// [fillColor] shows how far it is charged.
  final Color? color, fillColor, textColor;

  /// Printed on the button, instead of [label] and [note].
  final Widget? child;

  /// Finds the sticker, to start a flight of your own from there.
  final GlobalKey? stickerKey;

  /// Whether the sticker shoots up by itself. Switch it off to fly it yourself.
  final bool flies;

  /// How long a full charge takes.
  final double seconds;
  final double height, stickerSize, radius, depth;
  final Alignment stickerAt;
  @override
  State<HoldButton> createState() => _HoldButtonState();
}

class _HoldButtonState extends State<HoldButton> with SingleTickerProviderStateMixin, ClockMixin, _Give {
  late final _here = Spring(clock, 1, response: .41, damping: .47), _fill = Spring(clock, 0, response: .3, damping: 1);
  late final _flight = Spring(clock, 0, response: .75, damping: 1);
  double? _held;
  int? _finger;
  int _notch = 0, _flights = 0;

  /// Shorter than this is a tap.
  static const _tap = .22;

  double get _charge => unit(((_held ?? 0) - _tap) / widget.seconds);

  @override
  void initState() {
    super.initState();
    clock.onStep = (dt) {
      final held = _held;
      if (held == null) return;
      _held = held + dt;
      if (_held! < _tap) return;
      final c = _charge, notch = (c * 12).floor();
      squash.snap(.2 + c * .34);
      _fill.snap(c);
      if (notch != _notch) {
        _notch = notch;
        HapticFeedback.selectionClick();
      }
      if (held < _tap) rider.go(Mood.surprised);
      widget.onCharge?.call(c);
    };
  }

  void _down(PointerDownEvent e) {
    if (_finger != null || widget.onRelease == null) return;
    _finger = e.pointer;
    _held = 0;
    _notch = 0;
    clock.busy(this, true);
    down(e.localPosition);
  }

  void _move(PointerMoveEvent e) {
    if (e.pointer != _finger || !mounted) return;
    lean(e.localPosition);
    if (!(Offset.zero & context.size!).inflate(48).contains(e.localPosition)) _end(e.pointer, false);
  }

  void _end(int pointer, bool go) {
    if (pointer != _finger || !mounted) return;
    final held = _held ?? 0, charge = _charge;
    _finger = _held = null;
    clock.busy(this, false);
    _fill.to(0);
    widget.onCharge?.call(null);
    final fly = go && held >= _tap;
    let(hop: go && !fly);
    rider.go(Mood.calm);
    if (fly) return _launch(charge);
    if (go) widget.onTap?.call();
  }

  void _launch(double charge) {
    HapticFeedback.mediumImpact();
    widget.onRelease?.call(charge);
    final mine = ++_flights, own = widget.flies && !clock.reduceMotion;
    if (own) {
      rider.go(Mood.laugh);
      _here.snap(1);
      _flight
        ..snap(0)
        ..to(1);
    } else {
      _here.snap(0);
    }
    clock
      ..after(own ? .7 : 0, () => mine == _flights ? _here.snap(0) : null)
      ..after(1.05, () {
        if (mine != _flights) return;
        _flight.snap(0);
        rider.go(Mood.calm);
        _here.to(1);
      });
  }

  @override
  Widget build(BuildContext context) {
    final w = widget, on = w.onRelease != null, plain = w.color ?? Theme.of(context).colorScheme.primary, color = on ? plain : _off(plain);
    final tap = on ? w.onTap ?? () => _launch(1) : null;
    return Semantics(
      button: true,
      enabled: on,
      label: w.note == null ? w.label : '${w.label}, ${w.note}',
      onTap: tap,
      excludeSemantics: true,
      child: keyed(
        tap,
        // Takes the touch, so that a page does not scroll away under a held finger.
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onLongPress: on ? () {} : null,
          child: Listener(
            onPointerDown: _down,
            onPointerMove: _move,
            onPointerUp: (e) => _end(e.pointer, true),
            onPointerCancel: (e) => _end(e.pointer, false),
            child: SizedBox(
              height: w.height,
              child: AnimatedBuilder(
                animation: moving,
                builder: (_, _) {
                  final feet = feetOf(w.sticker), seen = unit(1 - ramp(_flight.x, .55, 1)), size = m.max(0.0, _here.x) * (1 - .3 * _flight.x);
                  return Slab(
                    color: color,
                    radius: w.radius,
                    depth: w.depth,
                    ring: focused,
                    sink: on ? sink.x : .8,
                    tilt: tilt,
                    fill: unit(_fill.x),
                    fillColor: w.fillColor,
                    squash: flat - _flight.x * (1 - _flight.x) * .8,
                    lift: up + _flight.x * w.stickerSize * 2.4,
                    present: _here.x * (1 - _flight.x),
                    turn: clock.reduceMotion ? 0 : m.sin(clock.now * 46) * .035 * _charge,
                    riderAt: w.stickerAt,
                    riderSize: w.stickerSize,
                    feet: feet,
                    rider: Transform.scale(
                      scale: size,
                      alignment: Alignment(0, feet * 2 - 1),
                      child: Opacity(
                        opacity: seen,
                        child: Visibility.maintain(
                          visible: _here.x > .02,
                          child: Sticker(w.sticker, key: w.stickerKey, size: w.stickerSize, controller: rider, mood: on ? null : Mood.asleep),
                        ),
                      ),
                    ),
                    child: w.child ?? _beside(w.stickerAt, _Words(w.label, note: w.note, color: (on ? w.textColor : null) ?? inkOn(color), align: Alignment.centerLeft)),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Slide the sticker all the way across to say yes. For what should not happen
/// by accident.
///
/// ```dart
/// SlideButton('Slide to send', sticker: 'shiba', onDone: send)
/// ```
class SlideButton extends StatefulWidget {
  const SlideButton(this.label, {super.key, required this.sticker, required this.onDone, this.color, this.textColor, this.knobColor = Colors.white, this.height = 72});
  final String label, sticker;

  /// Called once each time it gets there. Null switches it off: the sticker
  /// shakes its head.
  final VoidCallback? onDone;
  final Color? color, textColor;
  final Color knobColor;
  final double height;
  @override
  State<SlideButton> createState() => _SlideButtonState();
}

class _SlideButtonState extends State<SlideButton> with SingleTickerProviderStateMixin, ClockMixin, _Give {
  late final _x = Spring(clock, 0, response: .42, damping: .7), _lean = Spring(clock, 0, response: .35, damping: .45);
  bool _done = false;
  double _from = 0, _room = 1;

  void _finish() {
    _done = true;
    _x.to(1, response: .28, damping: .8);
    if (!clock.reduceMotion) rider.play(Act.spin);
    rider.go(Mood.happy);
    HapticFeedback.mediumImpact();
    widget.onDone?.call();
    clock.after(1.4, () {
      _done = false;
      _x.to(0, response: .5, damping: .8);
      rider.go(Mood.calm);
    });
  }

  void _drop(double v) {
    let(hop: false);
    _lean.to(0);
    if (_done) return;
    if (widget.onDone != null && landing(_x.x, v / _room) > .9) return _finish();
    _x.to(0, velocity: v / _room, response: .42, damping: .7);
    if (widget.onDone == null) rider.shake();
  }

  @override
  Widget build(BuildContext context) {
    final on = widget.onDone != null, plain = widget.color ?? Theme.of(context).colorScheme.primary, color = on ? plain : _off(plain);
    final ink = widget.textColor ?? inkOn(shade(color, .27));
    void finish() => _done ? null : _finish();
    return Semantics(
      button: true,
      enabled: on,
      label: widget.label,
      onTap: on ? finish : null,
      excludeSemantics: true,
      child: keyed(
        on ? finish : null,
        SizedBox(
          height: widget.height,
          child: LayoutBuilder(
            builder: (context, box) {
              final h = box.maxHeight, knob = h - 18;
              _room = box.maxWidth - knob - 18;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragDown: (e) => down(e.localPosition),
                onHorizontalDragStart: (_) => _from = _x.x,
                onHorizontalDragUpdate: (e) {
                  if (_done) return;
                  _from += e.delta.dx / _room;
                  _x.snap(rubber(_from, 0, 1, give: .06));
                  _lean.to((-e.delta.dx / 40).clamp(-.35, .35));
                },
                onHorizontalDragEnd: (e) => _drop(e.velocity.pixelsPerSecond.dx),
                onHorizontalDragCancel: () => _drop(0),
                child: AnimatedBuilder(
                  animation: moving,
                  builder: (_, _) => Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        child: Slab(
                          color: color,
                          ring: focused,
                          radius: h / 2,
                          depth: 18,
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(h),
                                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [shade(color, .34), shade(color, .2)]),
                              ),
                              child: Padding(
                                padding: EdgeInsets.only(left: knob * .8),
                                child: Opacity(
                                  opacity: unit(1 - _x.x * 1.8),
                                  child: _Words(widget.label, size: 18, color: ink),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 9 + _x.x * _room,
                        top: 1,
                        width: knob,
                        height: knob,
                        child: Slab(
                          color: widget.knobColor,
                          radius: knob / 2,
                          depth: 20,
                          sink: sink.x * .7,
                          tilt: tilt,
                          squash: flat * .6,
                          turn: _lean.x,
                          riderAt: const Alignment(0, .3),
                          riderSize: knob * 1.2,
                          feet: feetOf(widget.sticker),
                          rider: Sticker(widget.sticker, size: knob * 1.2, controller: rider, mood: on ? null : Mood.asleep),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// A switch: the sticker is awake when it is on, and asleep when it is off.
///
/// ```dart
/// StickerSwitch(label: 'Price alerts', sticker: 'bear', value: on, onChanged: (v) => setState(() => on = v))
/// ```
class StickerSwitch extends StatefulWidget {
  const StickerSwitch({super.key, required this.label, required this.sticker, required this.value, required this.onChanged, this.color, this.offColor = const Color(0xFFC9CCDA)});

  /// For screen readers.
  final String label;
  final String sticker;
  final bool value;

  /// Null switches it off.
  final ValueChanged<bool>? onChanged;
  final Color? color;
  final Color offColor;
  @override
  State<StickerSwitch> createState() => _StickerSwitchState();
}

class _StickerSwitchState extends State<StickerSwitch> with SingleTickerProviderStateMixin, ClockMixin, _Give {
  late final _x = Spring(clock, widget.value ? 1 : 0, response: .36, damping: .66);

  @override
  void didUpdateWidget(StickerSwitch old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) _x.to(widget.value ? 1 : 0);
  }

  @override
  Widget build(BuildContext context) => tappable(
    label: widget.label,
    toggled: widget.value,
    onTap: widget.onChanged == null ? null : () => widget.onChanged!(!widget.value),
    builder: (context) => SizedBox(
      width: 128,
      height: 66,
      child: AnimatedBuilder(
        animation: clock,
        builder: (_, _) {
          final color = Color.lerp(widget.offColor, widget.color ?? Theme.of(context).colorScheme.primary, unit(_x.x))!;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: Slab(
                  color: color,
                  ring: focused,
                  radius: 33,
                  depth: 14,
                  tilt: tilt * .5,
                  child: Padding(
                    padding: const EdgeInsets.all(7),
                    child: DecoratedBox(
                      decoration: BoxDecoration(color: shade(color, .24), borderRadius: BorderRadius.circular(30)),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 8 + _x.x * 62,
                top: 2,
                width: 50,
                height: 50,
                child: Slab(
                  color: Colors.white,
                  radius: 25,
                  depth: 14,
                  sink: sink.x * .7,
                  squash: flat * .6,
                  lift: up * .5,
                  turn: _x.v * .03,
                  riderAt: const Alignment(0, .4),
                  riderSize: 58,
                  feet: feetOf(widget.sticker),
                  rider: Sticker(widget.sticker, size: 58, controller: rider, mood: widget.value ? Mood.happy : Mood.asleep),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}

/// A coin with a sticker on one side. Every tap tosses it.
///
/// ```dart
/// StickerCoin(label: 'Toss the coin', sticker: 'ape', back: const Text('5'), onFlip: (faceUp) {})
/// ```
class StickerCoin extends StatefulWidget {
  const StickerCoin({super.key, required this.label, required this.sticker, required this.back, this.color = const Color(0xFFFFC91F), this.size = 112, this.onFlip});

  /// For screen readers.
  final String label;
  final String sticker;
  final Color color;

  /// On the other side.
  final Widget back;
  final double size;

  /// Told whether the sticker's side is up.
  final ValueChanged<bool>? onFlip;
  @override
  State<StickerCoin> createState() => _StickerCoinState();
}

class _StickerCoinState extends State<StickerCoin> with SingleTickerProviderStateMixin, ClockMixin, _Give {
  late final _yaw = Spring(clock, 0, response: .85, damping: .72);
  int _turns = 0;

  void _toss() {
    _turns += clock.reduceMotion ? 1 : 3;
    _yaw.to(_turns.toDouble());
    if (!clock.reduceMotion) lift.kick(820);
    widget.onFlip?.call(_turns.isEven);
  }

  @override
  Widget build(BuildContext context) => tappable(
    label: widget.label,
    hop: false,
    onTap: _toss,
    builder: (_) => SizedBox.square(
      dimension: widget.size,
      child: AnimatedBuilder(
        animation: clock,
        builder: (_, _) {
          final yaw = _yaw.x * m.pi, s = Size.square(widget.size), front = m.cos(yaw) > 0;
          final view = View3(s, pitch: .32 + .4 * m.sin(2 * yaw) * .5, tilt: Offset(tilt.dx * 1.6 + yaw, tilt.dy * 1.6));
          final thick = widget.size * .13;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: widget.size * .14 + up * .1,
                right: widget.size * .14 + up * .1,
                bottom: -8,
                height: 16,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(99),
                    boxShadow: [
                      BoxShadow(
                        color: shade(widget.color, .5).withValues(alpha: (.4 - up * .002).clamp(.1, .4)),
                        blurRadius: 12 + up * .08,
                      ),
                    ],
                  ),
                ),
              ),
              Positioned.fill(
                child: Transform.translate(
                  offset: Offset(0, -up),
                  child: Transform.scale(
                    scale: 1 - sink.x * .06,
                    child: Stack(
                      children: [
                        Positioned.fill(child: CustomPaint(painter: _CoinPaint(view, widget.color, thick, front, m.sin(yaw)))),
                        Positioned.fill(
                          child: Transform(
                            transform: view.at(front ? thick / 2 : -thick / 2),
                            child: front
                                ? IgnorePointer(
                                    child: Center(
                                      child: Sticker(widget.sticker, size: widget.size * .66, controller: rider),
                                    ),
                                  )
                                : Transform.flip(flipX: true, child: Center(child: widget.back)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}

class _CoinPaint extends CustomPainter {
  _CoinPaint(this.view, this.color, this.thick, this.front, this.slant);
  final View3 view;
  final Color color;
  final double thick, slant;
  final bool front;
  @override
  void paint(Canvas canvas, Size size) {
    final at = size.center(Offset.zero), r = size.width / 2, paint = Paint(), side = shade(color, .32);
    const layers = 10;
    for (var i = 0; i <= layers; i++) {
      final h = (front ? 1 : -1) * thick * (i / layers - .5), top = i == layers;
      canvas
        ..save()
        ..transform(view.at(h).storage);
      if (top) {
        canvas
          ..drawCircle(at, r, paint..color = Color.lerp(color, Colors.white, .22)!)
          ..drawCircle(at, r * .84, paint..color = shade(color, .12))
          ..drawCircle(at + Offset(0, r * .02), r * .82, paint..color = color)
          // A glint that slides across as it turns.
          ..clipPath(Path()..addOval(Rect.fromCircle(center: at, radius: r)))
          ..translate(at.dx + slant * r * 1.6 - r * .55, at.dy)
          ..rotate(.5)
          ..drawRect(Rect.fromCenter(center: Offset.zero, width: r * .2, height: r * 3), paint..color = Colors.white.withValues(alpha: .26));
      } else {
        canvas.drawCircle(at, r, paint..color = i.isEven ? side : shade(color, .4));
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_CoinPaint old) => true;
}

/// A button for what takes a while. It shrinks to a small block while [onTap] is
/// at work, and the sticker on it says how it went.
///
/// ```dart
/// WorkButton('Pay', done: 'Paid', failed: 'Try again', sticker: 'frog', onTap: () async => await pay())
/// ```
class WorkButton extends StatefulWidget {
  const WorkButton(
    this.label, {
    super.key,
    required this.done,
    required this.failed,
    required this.sticker,
    required this.onTap,
    this.color,
    this.textColor,
    this.doneColor = const Color(0xFF1C9A55),
    this.failedColor = const Color(0xFFDB3B41),
    this.working = 'working',
    this.height = 76,
  });
  final String label, done, failed, sticker;

  /// Completes with whether it worked. An error counts as no. Null switches the
  /// button off.
  final Future<bool> Function()? onTap;
  final Color? color, textColor;
  final Color doneColor, failedColor;

  /// What screen readers hear after the label while it is busy.
  final String working;
  final double height;
  @override
  State<WorkButton> createState() => _WorkButtonState();
}

enum _Work { rest, busy, done, failed }

class _WorkButtonState extends State<WorkButton> with SingleTickerProviderStateMixin, ClockMixin, _Give {
  late final _wide = Spring(clock, 1, response: .42, damping: .72);
  var _work = _Work.rest;

  Future<void> _start() async {
    if (_work != _Work.rest) return;
    setState(() => _work = _Work.busy);
    _wide.to(0);
    clock.after(.35, _run);
    bool ok;
    try {
      ok = await widget.onTap!();
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    setState(() => _work = ok ? _Work.done : _Work.failed);
    _wide.to(1);
    ok ? HapticFeedback.mediumImpact() : HapticFeedback.heavyImpact();
    if (!clock.reduceMotion) ok ? rider.play(Act.flip) : rider.shake();
    clock.after(1.8, () => setState(() => _work = _Work.rest));
  }

  void _run() {
    if (_work != _Work.busy) return;
    if (!clock.reduceMotion) lift.kick(330);
    clock.after(.46, _run);
  }

  @override
  Widget build(BuildContext context) {
    final on = widget.onTap != null, plain = widget.color ?? Theme.of(context).colorScheme.primary;
    final color = switch (_work) {
      _Work.done => widget.doneColor,
      _Work.failed => widget.failedColor,
      _ => on ? plain : _off(plain),
    };
    final text = switch (_work) {
      _Work.rest => widget.label,
      _Work.busy => '',
      _Work.done => widget.done,
      _Work.failed => widget.failed,
    };
    return Semantics(
      liveRegion: true,
      child: tappable(
        label: _work == _Work.busy ? '${widget.label}, ${widget.working}' : text,
        onTap: on ? _start : null,
        builder: (_) => SizedBox(
          height: widget.height,
          child: LayoutBuilder(
            builder: (context, box) => AnimatedBuilder(
              animation: moving,
              builder: (_, _) {
                final h = box.maxHeight, wide = lerp(h * 1.1, box.maxWidth, _wide.x);
                return Center(
                  child: SizedBox(
                    width: wide,
                    height: h,
                    child: Slab(
                      color: color,
                      radius: h * .42,
                      ring: focused,
                      sink: on ? sink.x : .8,
                      tilt: tilt,
                      squash: flat,
                      lift: up,
                      feet: feetOf(widget.sticker),
                      riderAt: Alignment(lerp(0, .7, unit(_wide.x)), .35),
                      rider: Sticker(
                        widget.sticker,
                        controller: rider,
                        size: 84,
                        mood: switch (_work) {
                          _Work.rest => on ? Mood.calm : Mood.asleep,
                          _Work.busy => Mood.surprised,
                          _Work.done => Mood.happy,
                          _Work.failed => Mood.sad,
                        },
                      ),
                      child: Opacity(
                        opacity: ramp(_wide.x, .6, .95),
                        child: _beside(
                          const Alignment(.7, 0),
                          _Words(text, color: (_work == _Work.rest && on ? widget.textColor : null) ?? inkOn(color), align: Alignment.centerLeft),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
