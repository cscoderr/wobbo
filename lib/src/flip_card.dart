import 'dart:math' as m;

import 'package:flutter/widgets.dart';

import 'motion.dart';

/// Turns a [FlipCard] from code.
class FlipCardController extends ChangeNotifier {
  bool _back = false;
  bool get showingBack => _back;

  void flip() => _set(!_back);
  void showFront() => _set(false);
  void showBack() => _set(true);

  void _set(bool v) {
    if (v == _back) return;
    _back = v;
    notifyListeners();
  }
}

/// A card with two sides. Tap it, or turn it with a finger and let go.
class FlipCard extends StatefulWidget {
  const FlipCard({
    super.key,
    required this.front,
    required this.back,
    this.controller,
    this.onFlip,
    this.flipOnTap = true,
    this.semanticLabel = 'Card',
    this.frontLabel = 'Showing the front',
    this.backLabel = 'Showing the back',
  });
  final Widget front, back;
  final FlipCardController? controller;

  /// Told which side is up after every flip.
  final ValueChanged<bool>? onFlip;
  final bool flipOnTap;

  /// What screen readers say: what it is, and which side is up.
  final String semanticLabel, frontLabel, backLabel;

  @override
  State<FlipCard> createState() => _FlipCardState();
}

class _FlipCardState extends State<FlipCard> with SingleTickerProviderStateMixin, ClockMixin {
  late final Spring _yaw = Spring(clock, _c.showingBack ? 1 : 0, response: .6, damping: .62);
  late FlipCardController _c = widget.controller ?? FlipCardController();
  double _from = 0, _width = 1;

  @override
  void initState() {
    super.initState();
    _c.addListener(_told);
  }

  @override
  void didUpdateWidget(FlipCard old) {
    super.didUpdateWidget(old);
    if (old.controller == widget.controller) return;
    _c.removeListener(_told);
    if (old.controller == null) _c.dispose();
    _c = widget.controller ?? FlipCardController();
    _c.addListener(_told);
    _told();
  }

  @override
  void dispose() {
    _c.removeListener(_told);
    if (widget.controller == null) _c.dispose();
    super.dispose();
  }

  void _told() {
    if (_yaw.target.round().isOdd != _c.showingBack) _yaw.to(_yaw.target.roundToDouble() + 1);
    widget.onFlip?.call(_c.showingBack);
    setState(() {});
  }

  void _land(double half, double v) {
    _yaw.to(half, velocity: v);
    _c._set(half.round().isOdd);
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.semanticLabel,
    value: _c.showingBack ? widget.backLabel : widget.frontLabel,
    button: widget.flipOnTap,
    child: GestureDetector(
      onTap: widget.flipOnTap ? _c.flip : null,
      onHorizontalDragStart: (_) {
        _width = m.max(1, context.size!.width) * .64;
        _yaw.snap(_yaw.x);
        _from = _yaw.x;
      },
      onHorizontalDragUpdate: (d) => _yaw.snap(_yaw.x + d.primaryDelta! / _width),
      onHorizontalDragEnd: (d) {
        final v = d.primaryVelocity! / _width;
        _land(landing(_yaw.x, v, rate: 5).roundToDouble().clamp(_from.round() - 1.0, _from.round() + 1.0), v);
      },
      onHorizontalDragCancel: () => _land(_yaw.x.roundToDouble(), 0),
      child: AnimatedBuilder(
        animation: clock,
        builder: (context, _) {
          final front = m.cos(_yaw.x * m.pi) >= 0, still = _yaw.settled;
          Widget side(Widget w, bool on) => Visibility(visible: on, maintainState: true, maintainAnimation: true, maintainSize: true, child: w);
          return Transform(
            alignment: Alignment.center,
            transform: still && front
                ? Matrix4.identity()
                : (Matrix4.identity()
                    ..setEntry(3, 2, .0011)
                    ..rotateY(_yaw.x * m.pi)),
            child: Stack(
              alignment: Alignment.center,
              children: [
                side(widget.front, front),
                // The back is painted mirrored so that it reads correctly.
                side(Transform(alignment: Alignment.center, transform: Matrix4.rotationY(m.pi), child: widget.back), !front),
              ],
            ),
          );
        },
      ),
    ),
  );
}
