import 'dart:math' as m;

import 'package:flutter/material.dart';

import 'drawing.dart';
import 'motion.dart';

/// [c] in the shade: darker, and a little richer.
Color shade(Color c, double by) {
  final h = HSLColor.fromColor(c);
  return h.withLightness((h.lightness * (1 - by)).clamp(0, 1)).withSaturation((h.saturation * (1 + by * .08)).clamp(0, 1)).toColor();
}

/// The way every button is seen: from the front, and from a little above.
class View3 {
  View3(Size size, {double pitch = .5, Offset tilt = Offset.zero})
    : _m = Matrix4.translationValues(size.width / 2, size.height / 2, 0)
        ..multiply(Matrix4.identity()..setEntry(3, 2, .0011))
        ..rotateX(-pitch + tilt.dy)
        ..rotateY(tilt.dx)
        ..multiply(Matrix4.translationValues(-size.width / 2, -size.height / 2, 0));
  final Matrix4 _m;

  /// The plane [height] above the ground.
  Matrix4 at(double height) => _m.clone()..multiply(Matrix4.translationValues(0, 0, -height));

  /// Where a point of that plane is on screen.
  Offset point(Offset p, double height) => MatrixUtils.transformPoint(at(height), p);
}

/// Where [sticker] touches the ground: how far down its square box it ends.
double feetOf(String? sticker) => (sticker == null ? null : Stickers.find(sticker))?.feet ?? .92;

/// A colour for words that can be read on [c]: white, or a very dark shade of it.
///
/// ```dart
/// Text('Save', style: TextStyle(color: inkOn(brand)))
/// ```
Color inkOn(Color c) => c.computeLuminance() <= .3 ? Colors.white : shade(c, .82);

/// Things placed round a block, for how it is seen now.
typedef SlabLayer = List<Widget> Function(View3 view, Size size, double height);

/// A thick block with rounded corners, and somebody on it.
///
/// It fills the box it is given; its height and its rider stick out at the top.
class Slab extends StatelessWidget {
  const Slab({
    super.key,
    required this.color,
    this.child,
    this.radius = 26,
    this.depth = 26,
    this.sink = 0,
    this.tilt = Offset.zero,
    this.fill = 0,
    this.fillColor,
    this.rider,
    this.riderSize = 84,
    this.riderAt = Alignment.center,
    this.feet = .92,
    this.present = 1,
    this.squash = 0,
    this.lift = 0,
    this.turn = 0,
    this.back,
    this.front,
    this.surface,
    this.shadow = true,
    this.ring = false,
  });

  final Color color;

  /// Printed on the top.
  final Widget? child;
  final double radius, depth;

  /// How far it is pressed in, from 0 to 1.
  final double sink;
  final Offset tilt;

  /// How much of the top has filled up, from the left.
  final double fill;
  final Color? fillColor;

  /// Stands on the top with its feet at [riderAt], and always faces you.
  final Widget? rider;
  final double riderSize;
  final Alignment riderAt;

  /// How far down the rider's box its feet are. See [feetOf].
  final double feet;

  /// How much of the rider's shadow there is: 0 while it is away.
  final double present;

  /// The rider pressed flat (0 to 1), off the ground, and leaning.
  final double squash, lift, turn;

  /// More to show behind the block, and in front of it all.
  final SlabLayer? back, front;

  /// Lies on the top, below [child].
  final Widget? surface;
  final bool shadow;

  /// A line round the top, for whoever uses a keyboard.
  final bool ring;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final size = box.biggest, view = View3(size, tilt: tilt), height = depth * (1 - .74 * sink);
      final foot = riderAt.alongSize(size), at = view.point(foot, height);
      final standing = rider == null
          ? null
          : Positioned(
              left: at.dx - riderSize / 2,
              top: at.dy - riderSize * (feet - .02) - lift,
              width: riderSize,
              height: riderSize,
              child: IgnorePointer(
                child: Transform(
                  alignment: Alignment(0, feet * 2 - 1),
                  transform: Matrix4.identity()
                    ..rotateZ(turn)
                    ..scaleByDouble(1 + squash * .55, 1 - squash, 1, 1),
                  child: rider,
                ),
              ),
            );
      return Stack(
        clipBehavior: Clip.none,
        children: [
          ...?back?.call(view, size, height),
          Positioned.fill(
            child: CustomPaint(
              painter: _SlabPaint(
                view: view,
                color: color,
                radius: radius,
                height: height,
                sink: sink,
                fill: fill,
                fillColor: fillColor,
                shadow: shadow,
                ring: ring,
                foot: rider == null ? null : foot,
                footSize: riderSize * .33 * unit(present) * (1 + squash * .5) * m.max(.35, 1 - lift.abs() / 220),
              ),
            ),
          ),
          if (surface != null)
            Positioned.fill(
              child: Transform(transform: view.at(height), child: surface),
            ),
          if (child != null)
            Positioned.fill(
              child: Transform(transform: view.at(height), child: child),
            ),
          ?standing,
          ...?front?.call(view, size, height),
        ],
      );
    },
  );
}

class _SlabPaint extends CustomPainter {
  _SlabPaint({
    required this.view,
    required this.color,
    required this.radius,
    required this.height,
    required this.sink,
    required this.fill,
    required this.fillColor,
    required this.shadow,
    required this.ring,
    required this.foot,
    required this.footSize,
  });
  final View3 view;
  final Color color;
  final Color? fillColor;
  final double radius, height, sink, fill, footSize;
  final bool shadow, ring;
  final Offset? foot;

  @override
  void paint(Canvas canvas, Size size) {
    final box = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)), side = shade(color, .3), deep = shade(color, .46), paint = Paint();
    void on(double h, VoidCallback draw) {
      canvas
        ..save()
        ..transform(view.at(h).storage);
      draw();
      canvas.restore();
    }

    if (shadow) {
      on(0, () {
        paint
          ..color = deep.withValues(alpha: .34)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 5 + height * .28);
        canvas.drawRRect(box.shift(Offset(0, 5 + height * .34)).deflate(3), paint);
        paint.maskFilter = null;
      });
    }
    final layers = m.max(2, (height / 1.7).ceil());
    for (var i = 0; i < layers; i++) {
      final t = i / layers;
      on(height * t, () => canvas.drawRRect(box, paint..color = Color.lerp(deep, side, m.min(1, t * 1.6))!));
    }
    on(height, () {
      paint.shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(color, Colors.white, .1)!, color]).createShader(box.outerRect);
      canvas.drawRRect(box, paint);
      paint.shader = null;
      if (fill > 0) {
        canvas
          ..save()
          ..clipRRect(box)
          ..drawRect(Rect.fromLTWH(0, 0, size.width * fill, size.height), paint..color = fillColor ?? shade(color, .16))
          ..restore();
      }
      // The light catches the far edge, and the near one turns away from it.
      canvas.drawRRect(
        box.deflate(1.2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.white.withValues(alpha: .62), Colors.white.withValues(alpha: .08), side.withValues(alpha: .35)],
            stops: const [0, .5, 1],
          ).createShader(box.outerRect),
      );
      if (ring) {
        canvas.drawRRect(
          box.deflate(5),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = inkOn(color),
        );
      }
      if (foot case final at?) canvas.drawOval(Rect.fromCenter(center: at, width: footSize * 2, height: footSize * .8), paint..color = deep.withValues(alpha: .4));
    });
  }

  @override
  bool shouldRepaint(_SlabPaint old) => true;
}
