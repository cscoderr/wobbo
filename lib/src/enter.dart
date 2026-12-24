import 'package:flutter/widgets.dart';

import 'motion.dart';

/// Where an [Enter] comes in from. [nothing] only fades.
enum From { below, above, left, right, small, nothing }

/// Springs any widget into place when it first appears.
///
/// ```dart
/// Column(children: Enter.all([Text('Hello'), Card(), Button()]))   // one after another
/// Enter(from: From.small, child: Sticker('taco'))
/// Enter(show: open, child: Panel())                                // and out again
/// ```
class Enter extends StatefulWidget {
  const Enter({super.key, required this.child, this.from = From.below, this.order = 0, this.delay = Duration.zero, this.show = true, this.distance = 60, this.bounce = 1});
  final Widget child;
  final From from;

  /// Its place in the queue: each one waits a little for the one before.
  final int order;

  /// An extra wait before it starts.
  final Duration delay;

  /// Set to false to send it out again. It keeps its space.
  final bool show;

  /// How far away it starts.
  final double distance;

  /// 0 glides in, 1 bounces.
  final double bounce;

  /// Wraps every one of [children], to come in one after another.
  static List<Widget> all(List<Widget> children, {From from = From.below, Duration delay = Duration.zero}) => [
    for (final (i, c) in children.indexed) Enter(key: c.key == null ? null : ValueKey(c.key), from: from, order: i, delay: delay, child: c),
  ];

  @override
  State<Enter> createState() => _EnterState();
}

class _EnterState extends State<Enter> with SingleTickerProviderStateMixin, ClockMixin {
  late final Spring _in = Spring(clock, 0);

  @override
  void initState() {
    super.initState();
    if (widget.show) _come();
  }

  void _come() => clock.after(widget.order * .07 + widget.delay.inMicroseconds / 1e6, () {
    if (widget.show) _in.to(1, response: .5, damping: 1 - .45 * widget.bounce.clamp(0, 1.5));
  });

  @override
  void didUpdateWidget(Enter old) {
    super.didUpdateWidget(old);
    if (old.show != widget.show) widget.show ? _come() : _in.to(0, response: .3, damping: 1);
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: !widget.show,
    child: AnimatedBuilder(
      animation: clock,
      child: widget.child,
      builder: (_, child) {
        final x = _in.x, away = clock.reduceMotion ? 0.0 : (1 - x) * widget.distance;
        return Opacity(
          opacity: unit(x * 1.5),
          child: Transform(
            alignment: Alignment.center,
            transform: switch (widget.from) {
              From.below => Matrix4.translationValues(0, away, 0),
              From.above => Matrix4.translationValues(0, -away, 0),
              From.left => Matrix4.translationValues(-away, 0, 0),
              From.right => Matrix4.translationValues(away, 0, 0),
              From.small when !clock.reduceMotion => Matrix4.diagonal3Values(x < .01 ? .01 : x, x < .01 ? .01 : x, 1),
              _ => Matrix4.identity(),
            },
            child: child,
          ),
        );
      },
    ),
  );
}
