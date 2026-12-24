import 'dart:math' as m;

import 'package:flutter/widgets.dart';

import 'motion.dart';

/// Uncovers its child through a circle that grows from one point, and closes it
/// again.
///
/// ```dart
/// Stack(children: [Page(), Reveal(show: open, from: Alignment.bottomRight, child: Next())])
/// ```
///
/// Under Reduce Motion it fades.
class Reveal extends StatefulWidget {
  const Reveal({super.key, required this.child, this.show = true, this.from = Alignment.center, this.delay = Duration.zero});
  final Widget child;

  /// Set to false to close it. It keeps its space, and cannot be touched.
  final bool show;

  /// Where the circle grows from: usually what was tapped.
  final Alignment from;

  /// A wait before it opens.
  final Duration delay;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin, ClockMixin {
  late final Spring _open = Spring(clock, 0, response: .55, damping: 1);

  @override
  void initState() {
    super.initState();
    if (widget.show) _go();
  }

  void _go() => clock.after(widget.delay.inMicroseconds / 1e6, () {
    if (widget.show) _open.to(1);
  });

  @override
  void didUpdateWidget(Reveal old) {
    super.didUpdateWidget(old);
    if (old.show != widget.show) widget.show ? _go() : _open.to(0, response: .4);
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: !widget.show,
    child: ExcludeSemantics(
      excluding: !widget.show,
      child: AnimatedBuilder(
        animation: clock,
        child: widget.child,
        builder: (_, child) => Opacity(
          opacity: clock.reduceMotion ? unit(_open.x) : (_open.x <= 0 ? 0 : 1),
          child: ClipPath(
            clipper: _Circle(widget.from, clock.reduceMotion ? 1 : _open.x),
            clipBehavior: clock.reduceMotion || _open.x >= 1 ? Clip.none : Clip.antiAlias,
            child: child,
          ),
        ),
      ),
    ),
  );
}

class _Circle extends CustomClipper<Path> {
  const _Circle(this.from, this.open);
  final Alignment from;
  final double open;

  @override
  Path getClip(Size size) {
    if (open >= 1) return Path()..addRect(Offset.zero & size);
    final at = from.alongSize(size), wide = m.max(at.dx.abs(), (size.width - at.dx).abs()), high = m.max(at.dy.abs(), (size.height - at.dy).abs());
    return Path()..addOval(Rect.fromCircle(center: at, radius: m.sqrt(wide * wide + high * high) * unit(open)));
  }

  @override
  bool shouldReclip(_Circle old) => old.open != open || old.from != from;
}
