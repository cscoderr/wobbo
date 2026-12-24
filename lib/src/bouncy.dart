import 'package:flutter/widgets.dart';

import 'motion.dart';

/// Gives way under the finger and springs back.
///
/// Wrap a button you have made yourself. [onTap] is optional, so it can also go
/// round a child that handles its own taps.
class Bouncy extends StatefulWidget {
  const Bouncy({super.key, required this.child, this.onTap, this.depth = .06});
  final Widget child;
  final VoidCallback? onTap;

  /// How much smaller it gets when pressed.
  final double depth;

  @override
  State<Bouncy> createState() => _BouncyState();
}

class _BouncyState extends State<Bouncy> with SingleTickerProviderStateMixin, ClockMixin {
  late final _press = Spring(clock, 0, response: .3, damping: .4);

  void _down(PointerEvent _) => _press.to(1, response: .14, damping: 1);
  void _up(PointerEvent _) => _press.to(0, response: .3, damping: .4);

  @override
  Widget build(BuildContext context) {
    final w = Listener(
      onPointerDown: _down,
      onPointerUp: _up,
      onPointerCancel: _up,
      child: AnimatedBuilder(
        animation: clock,
        builder: (_, child) => Transform.scale(scale: 1 - widget.depth * _press.x, child: child),
        child: widget.child,
      ),
    );
    if (widget.onTap == null) return w;
    return Semantics(
      button: true,
      child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: widget.onTap, child: w),
    );
  }
}
