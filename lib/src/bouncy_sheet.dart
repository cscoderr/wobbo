import 'package:flutter/material.dart';

import 'motion.dart';

/// Opens a panel that springs up from below, follows the finger and can be
/// thrown away. Completes with whatever is passed to `Navigator.pop`.
///
/// It covers the whole app. Set [useRootNavigator] to false to stay inside the
/// nearest [Navigator].
Future<T?> showBouncySheet<T>(BuildContext context, {required WidgetBuilder builder, Color? color, double radius = 36, String? barrierLabel, bool useRootNavigator = true}) {
  final nav = Navigator.of(context, rootNavigator: useRootNavigator);
  return nav.push(
    _SheetRoute<T>(builder, color, radius, barrierLabel ?? MaterialLocalizations.of(context).modalBarrierDismissLabel, InheritedTheme.capture(from: context, to: nav.context)),
  );
}

class _SheetRoute<T> extends PopupRoute<T> {
  _SheetRoute(this.builder, this.color, this.radius, this.barrierLabel, this.themes);
  final WidgetBuilder builder;
  final Color? color;
  final double radius;
  final CapturedThemes themes;
  @override
  final String barrierLabel;
  @override
  Color get barrierColor => const Color(0x290A0A14);
  @override
  bool get barrierDismissible => true;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 200);
  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 360);

  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> secondary) => themes.wrap(_Sheet(route: this));
}

class _Sheet extends StatefulWidget {
  const _Sheet({required this.route});
  final _SheetRoute<Object?> route;
  @override
  State<_Sheet> createState() => _SheetState();
}

class _SheetState extends State<_Sheet> with SingleTickerProviderStateMixin, ClockMixin {
  late final Spring _up = Spring(clock, 0, response: .46, damping: .74);
  final _box = GlobalKey();
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    widget.route.animation!.addStatusListener(_status);
    _up.to(1);
  }

  @override
  void dispose() {
    widget.route.animation?.removeStatusListener(_status);
    super.dispose();
  }

  void _status(AnimationStatus s) {
    if (s != AnimationStatus.reverse || _leaving) return;
    _leaving = true;
    _up.to(0, response: .34, damping: 1);
  }

  double get _height => (_box.currentContext?.size?.height ?? 400).clamp(1, double.infinity);

  void _drag(DragUpdateDetails d) {
    if (!_leaving) _up.snap(rubber(_up.x - d.primaryDelta! / _height, 0, 1, give: .06));
  }

  void _end(DragEndDetails d) {
    if (_leaving) return;
    final v = -d.primaryVelocity! / _height;
    if (landing(_up.x, v) < .7) {
      _up.v = v;
      Navigator.of(context).pop();
    } else {
      _up.to(1, response: .46, damping: .74, velocity: v);
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context),
        color = widget.route.color ?? Theme.of(context).colorScheme.surface,
        round = BorderRadius.vertical(top: Radius.circular(widget.route.radius));
    const spare = 80.0;
    return Align(
      alignment: Alignment.bottomCenter,
      child: AnimatedBuilder(
        animation: clock,
        builder: (_, child) => Transform.translate(
          offset: const Offset(0, spare),
          child: FractionalTranslation(translation: Offset(0, 1 - _up.x), child: child),
        ),
        child: GestureDetector(
          onVerticalDragUpdate: _drag,
          onVerticalDragEnd: _end,
          child: Semantics(
            scopesRoute: true,
            explicitChildNodes: true,
            child: Container(
              key: _box,
              constraints: BoxConstraints(maxWidth: 640, maxHeight: media.size.height - media.viewPadding.top - 24 + spare),
              decoration: BoxDecoration(
                borderRadius: round,
                boxShadow: const [BoxShadow(color: Color(0x24141428), blurRadius: 40)],
              ),
              child: Material(
                color: color,
                borderRadius: round,
                clipBehavior: Clip.antiAlias,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 38,
                      height: 5,
                      margin: const EdgeInsets.only(top: 9, bottom: 7),
                      decoration: BoxDecoration(color: Theme.of(context).colorScheme.outlineVariant, borderRadius: BorderRadius.circular(3)),
                    ),
                    Flexible(
                      child: SafeArea(
                        top: false,
                        child: SizedBox(
                          width: double.infinity,
                          child: Builder(builder: widget.route.builder),
                        ),
                      ),
                    ),
                    SizedBox(height: spare + media.viewInsets.bottom),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
