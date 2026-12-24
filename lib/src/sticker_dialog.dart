import 'dart:math' as m;

import 'package:flutter/material.dart';

import 'drawing.dart';
import 'enter.dart';
import 'hand.dart';
import 'letters.dart';
import 'motion.dart';
import 'sticker.dart';

/// One answer to a [showStickerDialog]. The [main] one stands out.
class StickerChoice<T> {
  const StickerChoice(this.label, this.value, {this.main = false});
  final String label;
  final T value;
  final bool main;
}

/// Says something important through a sticker: a card springs up, two hands take
/// hold of its top edge, and someone pulls themselves up behind it.
///
/// ```dart
/// final save = await showStickerDialog<bool>(
///   context,
///   sticker: 'mei',
///   title: 'Save before you go?',
///   body: 'You changed three things.',
///   choices: const [StickerChoice('Not now', false), StickerChoice('Save', true, main: true)],
/// );
/// ```
///
/// Completes with the value of the choice, or null when it was closed with Esc
/// or a tap beside it. Set [dismissible] to false to insist on an answer.
///
/// The [hands] take the colour of the sticker's face unless you give another.
///
/// It covers the whole app. Set [useRootNavigator] to false to stay inside the
/// nearest [Navigator].
Future<T?> showStickerDialog<T>(
  BuildContext context, {
  required String sticker,
  required String title,
  required List<StickerChoice<T>> choices,
  String? body,
  String mood = Mood.happy,
  Color? hands,
  bool dismissible = true,
  String? barrierLabel,
  bool useRootNavigator = true,
}) {
  assert(choices.isNotEmpty, 'A dialog needs at least one choice.');
  final nav = Navigator.of(context, rootNavigator: useRootNavigator);
  return nav.push(
    _DialogRoute<T>(
      (leaving) => _Dialog<T>(sticker, title, body, mood, hands, choices, leaving),
      dismissible,
      barrierLabel ?? MaterialLocalizations.of(context).modalBarrierDismissLabel,
      InheritedTheme.capture(from: context, to: nav.context),
    ),
  );
}

class _DialogRoute<T> extends PopupRoute<T> {
  _DialogRoute(this.dialog, this.barrierDismissible, this.barrierLabel, this.themes);
  final Widget Function(Animation<double>) dialog;
  final CapturedThemes themes;
  @override
  final bool barrierDismissible;
  @override
  final String barrierLabel;
  @override
  Color? get barrierColor => null;

  @override
  Duration get transitionDuration => Duration.zero;
  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 340);
  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> secondary) => themes.wrap(dialog(animation));
}

class _Dialog<T> extends StatefulWidget {
  const _Dialog(this.sticker, this.title, this.body, this.mood, this.hands, this.choices, this.leaving);
  final String sticker, title, mood;
  final String? body;
  final Color? hands;
  final List<StickerChoice<T>> choices;
  final Animation<double> leaving;

  @override
  State<_Dialog<T>> createState() => _DialogState<T>();
}

class _DialogState<T> extends State<_Dialog<T>> with SingleTickerProviderStateMixin, ClockMixin {
  late final Spring _shade = Spring(clock, 0, response: .34, damping: 1);

  late final Spring _card = Spring(clock, 0, response: .46, damping: .66);
  late final Spring _hold = Spring(clock, 0, response: .28, damping: .6), _up = Spring(clock, 0, response: .5, damping: .54);

  late final Spring _dip = Spring(clock, 0, response: .4, damping: .5);
  final _eyes = ValueNotifier<Offset?>(null), _words = GlobalKey();
  bool _gone = false;

  @override
  void initState() {
    super.initState();
    widget.leaving.addStatusListener(_status);
    _shade.to(1);
    _card.to(1);
    clock
      ..after(.2, () => _gone ? null : _hold.to(1))
      ..after(.32, () {
        if (_gone) return;
        _up.to(1);
        if (!clock.reduceMotion) _dip.kick(170);
      })
      ..after(.75, () => _look(true))
      ..after(2.1, () => _look(false));
  }

  void _look(bool down) {
    final box = _words.currentContext?.findRenderObject();
    _eyes.value = down && box is RenderBox && box.hasSize ? box.localToGlobal(box.size.center(Offset.zero)) : null;
  }

  @override
  void dispose() {
    widget.leaving.removeStatusListener(_status);
    _eyes.dispose();
    super.dispose();
  }

  void _status(AnimationStatus s) {
    if (s != AnimationStatus.reverse || _gone) return;
    _gone = true;
    _up.to(0, response: .22, damping: 1);
    clock
      ..after(.05, () => _hold.to(0, response: .16, damping: 1))
      ..after(.08, () {
        _card.to(0, response: .3, damping: 1);
        _shade.to(0, response: .26);
      });
  }

  void _choose(T value) {
    if (!_gone) Navigator.of(context).pop(value);
  }

  Widget _speech() {
    final color = Theme.of(context).colorScheme;
    return Material(
      color: color.surface,
      borderRadius: BorderRadius.circular(28),
      elevation: 12,
      shadowColor: const Color(0x66141428),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(26, 34, 26, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
                key: _words,
                child: Column(
                  children: [
                    Enter(
                      delay: const Duration(milliseconds: 120),
                      distance: 24,
                      child: Text(
                        widget.title,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: color.onSurface, fontSize: 22, height: 1.2, fontWeight: FontWeight.w800, letterSpacing: -.4),
                      ),
                    ),
                    if (widget.body case final body?)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Letters(
                          body,
                          delay: const Duration(milliseconds: 420),
                          textAlign: TextAlign.center,
                          style: TextStyle(color: color.onSurface.withValues(alpha: .72), fontSize: 15.5, height: 1.42),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            Enter(
              order: 2,
              distance: 16,
              delay: const Duration(milliseconds: 120),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                runSpacing: 4,
                children: [for (final c in widget.choices) c.main ? MainButton(c.label, () => _choose(c.value)) : QuietButton(c.label, () => _choose(c.value))],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context), small = media.size.height - media.viewInsets.bottom < 480;
    final size = small ? 96.0 : 156.0, shown = size * .83;
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: widget.title,
      child: Stack(
        children: [
          Positioned.fill(
            // Taps go through to the barrier, which closes it.
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: clock,
                builder: (_, _) => ColoredBox(color: const Color(0xFF0A0A14).withValues(alpha: .5 * unit(_shade.x))),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(14) + EdgeInsets.only(bottom: media.viewInsets.bottom),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 400),
                  child: AnimatedBuilder(
                    animation: clock,
                    child: Padding(
                      padding: EdgeInsets.only(top: shown),
                      child: _speech(),
                    ),
                    builder: (_, card) {
                      final still = clock.reduceMotion;
                      return Opacity(
                        opacity: unit(_card.x * 1.8),
                        child: Transform.translate(
                          offset: Offset(0, still ? 0 : (1 - _card.x) * 120 + _dip.x),
                          child: Transform.scale(
                            scale: still ? 1 : .86 + .14 * _card.x,
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Positioned(
                                  top: still ? 0 : (1 - _up.x) * shown,
                                  left: 0,
                                  right: 0,
                                  child: Center(
                                    child: Opacity(
                                      opacity: still ? unit(_up.x) : (_up.x > .001 ? 1 : 0),
                                      child: Transform.rotate(
                                        angle: still ? 0 : (_up.v * .02).clamp(-.12, .12),
                                        alignment: Alignment.bottomCenter,
                                        child: Sticker(widget.sticker, size: size, mood: widget.mood, lookAt: _eyes, onTap: () {}),
                                      ),
                                    ),
                                  ),
                                ),
                                card!,
                                Positioned.fill(
                                  child: IgnorePointer(child: CustomPaint(painter: _Hands(this, shown, size * .56))),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Hands extends CustomPainter {
  _Hands(this.s, this.top, this.apart) : super(repaint: Listenable.merge([s.clock, Stickers.changes]));
  final _DialogState<Object?> s;
  final double top, apart;

  @override
  void paint(Canvas c, Size size) {
    if (s._hold.x < .02) return;
    final skin = s.widget.hands ?? handsOf(s.widget.sticker);
    for (final side in [-1.0, 1.0]) {
      drawHand(
        c,
        skin,
        Offset(size.width / 2 + side * apart, top),
        const Offset(0, 1),
        Offset(side, 0),
        hold: s._hold.x,
        lift: (i) {
          final t = s.clock.now - .8 - (side > 0 ? .1 : 0) - i * .06;
          return s.clock.reduceMotion || t < 0 || t > .26 ? 0 : m.sin(t / .26 * m.pi);
        },
      );
    }
  }

  @override
  bool shouldRepaint(_Hands old) => old.s != s || old.top != top || old.apart != apart;
}
