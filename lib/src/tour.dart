import 'dart:math' as m;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'drawing.dart';
import 'enter.dart';
import 'hand.dart';
import 'letters.dart';
import 'motion.dart';
import 'sticker.dart';

/// One stop of a [showTour].
class TourStep {
  const TourStep(this.title, {this.body, this.target, this.mood = Mood.happy, this.onShow, this.padding = 8, this.radius = 20});
  final String title;
  final String? body;

  /// The key of what to light up. The guide goes to stand beside it, and
  /// scrolls it into view first. Without one, or while it is not on screen, the
  /// guide speaks from the middle.
  ///
  /// A [ListView] builds only what is near the screen. For something further
  /// down, use a [SingleChildScrollView], or scroll there in [onShow].
  final GlobalKey? target;

  /// How the guide looks while saying it: one of [Mood], or a state of its own.
  final String mood;

  /// Gets the page ready, for example by opening the right tab.
  final VoidCallback? onShow;

  /// The room round [target], and how round the light's corners are.
  final double padding, radius;
}

/// How the guide of a [showTour] holds itself.
enum TourPose {
  /// Leans out from behind the side of the card, hands wrapped round its edge,
  /// and slips behind it to the other side when the next part is over there.
  /// Best with a face, like most people.
  peek,

  /// Stands behind the card. Best with a whole body, like the panda.
  stand,
}

/// Lets a sticker walk someone through your app: it hops from one part to the
/// next, looks at it, and says what it is for.
///
/// ```dart
/// final add = GlobalKey();
/// IconButton(key: add, ...);
///
/// showTour(context, guide: 'mei', steps: [
///   const TourStep('Hello!', body: 'Let me show you round.'),
///   TourStep('Start here', body: 'This adds your first task.', target: add),
/// ]);
/// ```
///
/// Completes with true at the end, or false when it was skipped. To show it only
/// once, remember that yourself.
///
/// The guide's [hands] take the colour of its face unless you give another.
///
/// It covers the whole app. Set [useRootNavigator] to false to stay inside the
/// nearest [Navigator].
Future<bool> showTour(
  BuildContext context, {
  required String guide,
  required List<TourStep> steps,
  TourPose pose = TourPose.peek,
  Color? hands,
  String next = 'Next',
  String back = 'Back',
  String skip = 'Skip',
  String done = 'Done',
  ValueChanged<int>? onStep,
  bool useRootNavigator = true,
}) async {
  assert(steps.isNotEmpty, 'A tour needs at least one step.');
  final nav = Navigator.of(context, rootNavigator: useRootNavigator);
  final words = (next: next, back: back, skip: skip, done: done);
  return await nav.push(_TourRoute((leaving) => _Tour(guide, pose, hands, steps, words, onStep, leaving), InheritedTheme.capture(from: context, to: nav.context))) ?? false;
}

typedef _Words = ({String next, String back, String skip, String done});

class _TourRoute extends PopupRoute<bool> {
  _TourRoute(this.tour, this.themes);
  final Widget Function(Animation<double>) tour;
  final CapturedThemes themes;
  @override
  Color? get barrierColor => null;
  @override
  bool get barrierDismissible => false;
  @override
  String? get barrierLabel => null;

  @override
  Duration get transitionDuration => Duration.zero;
  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 320);
  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> secondary) => themes.wrap(tour(animation));
}

class _Tour extends StatefulWidget {
  const _Tour(this.guide, this.pose, this.hands, this.steps, this.words, this.onStep, this.leaving);
  final String guide;
  final TourPose pose;
  final Color? hands;
  final List<TourStep> steps;
  final _Words words;
  final ValueChanged<int>? onStep;
  final Animation<double> leaving;

  @override
  State<_Tour> createState() => _TourState();
}

class _TourState extends State<_Tour> with SingleTickerProviderStateMixin, ClockMixin, WidgetsBindingObserver {
  static const _gap = 16.0, _margin = 12.0;

  static const _beside = 74.0, _above = 12.0, _head = 124.0, _lean = 28.0;
  late final Spring _on = Spring(clock, 0, response: .34, damping: 1);
  late final List<Spring> _hole = [for (var i = 0; i < 4; i++) Spring(clock, 0, response: .5, damping: .8)];
  late final Spring _round = Spring(clock, 0, response: .5, damping: 1);
  late final Spring _x = Spring(clock, 0, response: .5, damping: .8), _y = Spring(clock, 0, response: .5, damping: .8);

  late final Spring _gx = Spring(clock, 0, response: .62, damping: .62), _gy = Spring(clock, 0, response: .62, damping: .62);

  late final Spring _side = Spring(clock, 1, response: .56, damping: .82), _out = Spring(clock, 0, response: .44, damping: .6);
  double _since = 0;
  final _me = StickerController(), _card = GlobalKey();
  int _at = 0, _trip = 0;
  bool _placed = false, _gone = false;
  final _eyes = ValueNotifier<Offset?>(null);

  bool get _peeks => widget.pose == TourPose.peek;
  TourStep get _step => widget.steps[_at];
  bool get _last => _at == widget.steps.length - 1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.leaving.addStatusListener(_status);
    clock.onStep = (_) => _aim();
    // The page may want to rebuild for the first step, which it cannot do now.
    WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _arrive() : null);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.leaving.removeStatusListener(_status);
    _eyes.dispose();
    super.dispose();
  }

  @override
  void didChangeMetrics() => WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? clock.wake() : null);

  void _status(AnimationStatus s) {
    if (s != AnimationStatus.reverse || _gone) return;
    _gone = true;
    _on.to(0, response: .26);
  }

  void _close(bool finished) {
    if (_gone) return;
    HapticFeedback.selectionClick();
    Navigator.of(context).pop(finished);
  }

  void _go(int to) {
    if (_gone || to < 0) return;
    if (to >= widget.steps.length) return _close(true);
    HapticFeedback.selectionClick();
    setState(() => _at = to);
    if (!clock.reduceMotion) _peeks ? _out.kick(-9) : _me.jump();
    _arrive();
  }

  Future<void> _arrive() async {
    final trip = ++_trip;
    _since = clock.now;
    _step.onShow?.call();
    widget.onStep?.call(_at);
    clock.busy(this, true);
    // Let the page build what the step asked for before looking for it.
    await WidgetsBinding.instance.endOfFrame;
    final there = _step.target?.currentContext;
    if (trip == _trip && there != null && there.mounted && Scrollable.maybeOf(there) != null) {
      await Scrollable.ensureVisible(
        there,
        alignment: .4,
        duration: Duration(milliseconds: clock.reduceMotion ? 0 : 350),
        curve: Curves.easeInOut,
      );
    }
    if (mounted && trip == _trip) clock.after(.4, () => trip == _trip ? clock.busy(this, false) : null);
  }

  Rect? _find(RenderBox mine) {
    final box = _step.target?.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    final r = Rect.fromPoints(mine.globalToLocal(box.localToGlobal(Offset.zero)), mine.globalToLocal(box.localToGlobal(box.size.bottomRight(Offset.zero))));
    final seen = r.inflate(_step.padding).intersect(Offset.zero & mine.size);
    return seen.width < 1 || seen.height < 1 ? null : seen;
  }

  void _aim() {
    final mine = context.findRenderObject(), card = _card.currentContext?.findRenderObject();
    if (_gone || mine is! RenderBox || !mine.hasSize || card is! RenderBox || !card.hasSize) return;
    final there = _find(mine), spot = _place(mine.size, card.size, there);
    final light = there ?? Rect.fromCenter(center: (spot & card.size).center, width: 0, height: 0);
    _eyes.value = there == null ? null : mine.localToGlobal(there.center);
    void send(Spring s, double to) => _placed ? (s.target == to ? null : s.to(to)) : s.snap(to);
    for (final (i, to) in [light.left, light.top, light.right, light.bottom].indexed) {
      send(_hole[i], to);
    }
    send(_round, there == null ? 0 : _step.radius);
    if (there != null) {
      final off = there.center.dx - spot.dx - card.size.width / 2;
      if (off.abs() > 20) send(_side, off.sign);
    }
    send(_x, spot.dx);
    send(_y, spot.dy);
    send(_gx, spot.dx);
    if (_placed) {
      send(_gy, spot.dy);
    } else {
      _placed = true;
      _gy
        ..snap(spot.dy + (clock.reduceMotion ? 0 : 90))
        ..to(spot.dy);
      _on.to(1);
      clock.after(.22, () => _out.to(1));
    }
  }

  Offset _place(Size all, Size me, Rect? there) {
    final free = _free(all);
    double inside(double x, double lo, double hi) => x.clamp(lo, m.max(lo, hi));
    final right = free.right - me.width, bottom = free.bottom - me.height;
    if (there == null) return Offset(inside(free.center.dx - me.width / 2, free.left, right), inside(free.center.dy - me.height / 2, free.top, bottom));
    final x = inside(there.center.dx - me.width / 2, free.left, right), y = inside(there.center.dy - me.height / 2, free.top, bottom);
    if (there.bottom + _gap <= bottom) return Offset(x, there.bottom + _gap);
    if (there.top - _gap - me.height >= free.top) return Offset(x, there.top - _gap - me.height);
    if (there.right + _gap <= right) return Offset(there.right + _gap, y);
    if (there.left - _gap - me.width >= free.left) return Offset(there.left - _gap - me.width, y);
    return Offset(x, m.max(free.top, bottom));
  }

  Rect _free(Size all) {
    final media = MediaQuery.of(context), safe = media.viewPadding;
    return Rect.fromLTRB(
      safe.left + _margin,
      safe.top + _margin,
      m.max(safe.left + _margin, all.width - safe.right - _margin),
      m.max(safe.top + _margin, all.height - m.max(safe.bottom, media.viewInsets.bottom) - _margin),
    );
  }

  Widget _standing(double guide) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      AnimatedBuilder(
        animation: clock,
        builder: (_, child) => Transform.translate(
          offset: Offset(_gx.x - _x.x, _gy.x - _y.x),
          child: Transform.rotate(angle: clock.reduceMotion ? 0 : (_gx.v * .0005).clamp(-.3, .3), alignment: Alignment.bottomCenter, child: child),
        ),
        child: Align(
          heightFactor: .93,
          alignment: Alignment.topCenter,
          child: SizedBox.square(dimension: guide, child: _guide(guide)),
        ),
      ),
      Flexible(child: _speech()),
    ],
  );

  Widget _peeking(double wide) => SizedBox(
    width: wide,
    child: AnimatedBuilder(
      animation: clock,
      child: Padding(
        padding: const EdgeInsets.only(top: _above, right: _beside),
        child: _speech(),
      ),
      builder: (_, card) {
        final right = (_side.x + 1) / 2, out = _out.x * _lean, x = lerp(_beside - out, wide - _beside + out, right);
        final late = clock.reduceMotion ? Offset.zero : Offset((_gx.x - _x.x).clamp(-10, 10), (_gy.x - _y.x).clamp(-10, 10));
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: x - _head / 2 + late.dx,
              top: late.dy - 6,
              child: Transform.rotate(
                angle: .2 * _side.x * _out.x.clamp(0, 1.4),
                child: SizedBox.square(dimension: _head, child: _guide(_head)),
              ),
            ),
            Transform.translate(offset: Offset(_beside * (1 - right), 0), child: card),
            Positioned.fill(
              child: IgnorePointer(child: CustomPaint(painter: _Hands(this))),
            ),
          ],
        );
      },
    ),
  );

  Widget _guide(double size) => Sticker(widget.guide, size: size, mood: _step.mood, controller: _me, lookAt: _eyes, onTap: () {});

  Widget _speech() {
    final color = Theme.of(context).colorScheme, step = _step, words = widget.words;
    final dots = Semantics(
      label: '${_at + 1} / ${widget.steps.length}',
      child: Wrap(
        spacing: 5,
        runSpacing: 5,
        children: [
          for (var i = 0; i < widget.steps.length; i++)
            AnimatedContainer(
              duration: Duration(milliseconds: clock.reduceMotion ? 0 : 220),
              width: i == _at ? 16 : 6,
              height: 6,
              decoration: BoxDecoration(
                color: color.onSurface.withValues(alpha: i == _at ? 1 : .2),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
        ],
      ),
    );
    final buttons = Wrap(
      alignment: WrapAlignment.end,
      spacing: 2,
      children: [
        if (!_last) QuietButton(words.skip, () => _close(false)),
        if (_at > 0) QuietButton(words.back, () => _go(_at - 1)),
        MainButton(key: const ValueKey('next'), _last ? words.done : words.next, () => _go(_at + 1)),
      ],
    );
    return Material(
      color: color.surface,
      borderRadius: BorderRadius.circular(26),
      elevation: 10,
      shadowColor: const Color(0x66141428),
      child: Padding(
        padding: _peeks ? const EdgeInsets.fromLTRB(26, 26, 26, 16) : const EdgeInsets.fromLTRB(20, 18, 12, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Semantics(
                    liveRegion: true,
                    child: Enter(
                      key: ValueKey(_at),
                      distance: 14,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            step.title,
                            style: TextStyle(color: color.onSurface, fontSize: 20, height: 1.2, fontWeight: FontWeight.w800, letterSpacing: -.3),
                          ),
                          if (step.body case final body?)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Letters(
                                body,
                                delay: const Duration(milliseconds: 160),
                                style: TextStyle(color: color.onSurface.withValues(alpha: .72), fontSize: 15.5, height: 1.4),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (_peeks) ...[
              Align(alignment: AlignmentDirectional.centerStart, child: dots),
              const SizedBox(height: 8),
              Align(alignment: AlignmentDirectional.centerEnd, child: buttons),
            ] else
              OverflowBar(alignment: MainAxisAlignment.spaceBetween, overflowAlignment: OverflowBarAlignment.end, overflowSpacing: 6, children: [dots, buttons]),
          ],
        ),
      ),
    );
  }

  Rect get _light => Rect.fromLTRB(_hole[0].x, _hole[1].x, m.max(_hole[0].x, _hole[2].x), m.max(_hole[1].x, _hole[3].x));

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final free = _free(box.biggest), guide = free.height < 480 ? 72.0 : 112.0;
      return CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.arrowRight): () => _go(_at + 1),
          const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _go(_at - 1),
          const SingleActivator(LogicalKeyboardKey.escape): () => _close(false),
        },
        child: Semantics(
          scopesRoute: true,
          explicitChildNodes: true,
          child: Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onTapUp: (d) => _light.contains(d.localPosition) ? _go(_at + 1) : _me.jump(),
                  child: RepaintBoundary(child: CustomPaint(painter: _Dark(this))),
                ),
              ),
              Positioned(
                left: 0,
                top: 0,
                child: AnimatedBuilder(
                  animation: clock,
                  builder: (_, child) => Transform.translate(
                    offset: Offset(_x.x, _y.x),
                    child: Opacity(opacity: unit(_on.x), child: child),
                  ),
                  child: ConstrainedBox(
                    key: _card,
                    constraints: BoxConstraints(maxWidth: m.min(_peeks ? 350 + _beside : 350, free.width), maxHeight: free.height),
                    child: _peeks ? _peeking(m.min(350 + _beside, free.width)) : _standing(guide),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _Dark extends CustomPainter {
  _Dark(this.s) : super(repaint: s.clock);
  final _TourState s;

  @override
  void paint(Canvas c, Size size) {
    final on = unit(s._on.x);
    if (on == 0) return;
    final light = RRect.fromRectAndRadius(s._light, Radius.circular(m.max(0, s._round.x)));
    c.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addRRect(light),
      Paint()..color = const Color(0xFF0A0A14).withValues(alpha: .62 * on),
    );
    if (light.width < 2) return;
    c.drawRRect(
      light,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = Colors.white.withValues(alpha: on),
    );
  }

  @override
  bool shouldRepaint(_Dark old) => old.s != s;
}

class _Hands extends CustomPainter {
  _Hands(this.s) : super(repaint: Listenable.merge([s.clock, Stickers.changes]));
  final _TourState s;

  @override
  void paint(Canvas c, Size size) {
    final side = s._side.x, hold = unit((side.abs() - .7) / .3) * unit(s._out.x * 1.4 - .4);
    if (hold < .02) return;
    final skin = s.widget.hands ?? handsOf(s.widget.guide);
    final way = side.sign, wide = size.width - _TourState._beside, left = _TourState._beside * (1 - side) / 2, edge = way > 0 ? left + wide : left;
    const top = _TourState._above;

    void hand(Offset at, Offset inward, Offset along, double wait) => drawHand(
      c,
      skin,
      at,
      inward,
      along,
      hold: hold,
      lift: (i) {
        final t = s.clock.now - s._since - .3 - wait - i * .07;
        return s.clock.reduceMotion || t < 0 || t > .26 ? 0 : m.sin(t / .26 * m.pi);
      },
    );

    final low = m.min(top + 118, size.height - 58);
    hand(Offset(edge, m.max(top + 52, low)), Offset(-way, 0), const Offset(0, 1), 0);
    hand(Offset(edge - way * 62, top), const Offset(0, 1), Offset(way, 0), .12);
  }

  @override
  bool shouldRepaint(_Hands old) => old.s != s;
}
