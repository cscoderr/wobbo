import 'package:flutter/widgets.dart';

import 'motion.dart';

/// Gives way under the finger and springs back.
///
/// Wrap a button you have made yourself. [onTap] is optional, so it can also go
/// round a child that handles its own taps.
///
/// ```dart
/// Bouncy(semanticLabel: 'Add a habit', onTap: add, child: Icon(Icons.add))
/// ```
class Bouncy extends StatefulWidget {
  const Bouncy({super.key, required this.child, this.onTap, this.depth = .06, this.semanticLabel, this.selected});
  final Widget child;
  final VoidCallback? onTap;

  /// How much smaller it gets when pressed.
  final double depth;

  /// What screen readers say, instead of what is inside. With this and no
  /// [onTap] it is a button that is switched off.
  final String? semanticLabel;

  /// Whether it is the chosen one, for one of many.
  final bool? selected;

  @override
  State<Bouncy> createState() => _BouncyState();
}

class _BouncyState extends State<Bouncy> with SingleTickerProviderStateMixin, ClockMixin {
  late final _press = Spring(clock, 0, response: .3, damping: .4);

  void _down(PointerEvent _) => _press.to(1, response: .14, damping: 1);
  void _up(PointerEvent _) => _press.to(0, response: .3, damping: .4);

  @override
  Widget build(BuildContext context) {
    final label = widget.semanticLabel, onTap = widget.onTap;
    if (label != null && onTap == null) {
      return Semantics(button: true, enabled: false, selected: widget.selected, label: label, excludeSemantics: true, child: widget.child);
    }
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
    if (onTap == null) return w;
    return Semantics(
      button: true,
      enabled: label == null ? null : true,
      selected: widget.selected,
      label: label,
      excludeSemantics: label != null,
      onTap: label == null ? null : onTap,
      child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: w),
    );
  }
}
