// Measures the claim that stickers repaint alone.
//   flutter run --profile -d macos -t lib/bench.dart
// Prints milliseconds per frame, then quits.
import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wobbo/wobbo.dart';
import 'package:wobbo_core/wobbo_core.dart';

const across = 10, down = 10;
final cast = Stickers.names.where((n) => Stickers.find(n)!.moods.isNotEmpty).toList();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Stickers.load();
  _art = {
    for (final f in Stickers.files)
      for (final a in Art.parse(await rootBundle.loadString('packages/wobbo/assets/$f.sticker'))) a.name: a.shapes,
  };
  final results = <String>[];
  Future<void> measure(String name, Widget Function(Listenable) page, List<StickerController> kids) async {
    final beat = ValueNotifier(0), times = <FrameTiming>[];
    runApp(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ColoredBox(
          color: Colors.white,
          child: Center(child: page(beat)),
        ),
      ),
    );
    await Future<void>.delayed(const Duration(seconds: 1));
    void keep(List<FrameTiming> t) => times.addAll(t);
    WidgetsBinding.instance.addTimingsCallback(keep);
    final end = DateTime.now().add(const Duration(seconds: 3));
    while (DateTime.now().isBefore(end)) {
      beat.value++;
      if (kids.isNotEmpty && beat.value % 20 == 0) kids[44].jump();
      await WidgetsBinding.instance.endOfFrame;
    }
    await Future<void>.delayed(const Duration(milliseconds: 300));
    WidgetsBinding.instance.removeTimingsCallback(keep);
    String mid(Duration Function(FrameTiming) f) {
      final v = [for (final t in times) f(t).inMicroseconds]..sort();
      return '${(v[v.length ~/ 2] / 1000).toStringAsFixed(2)} (worst 1 in 100: ${(v[v.length * 99 ~/ 100] / 1000).toStringAsFixed(2)})';
    }

    results.add('$name | frames ${times.length} | dart ${mid((t) => t.buildDuration)} | gpu thread ${mid((t) => t.rasterDuration)}');
  }

  for (final border in const [0.0, 1.5]) {
    await measure('one canvas, border $border', (beat) => CustomPaint(size: const Size(across * 64, down * 64), painter: _All(beat, border)), []);
    final kids = [for (var i = 0; i < across * down; i++) StickerController()];
    await measure(
      'stickers,   border $border',
      (_) => SizedBox(
        width: across * 64,
        child: Wrap(
          children: [
            for (final (i, k) in kids.indexed)
              Padding(
                padding: const EdgeInsets.all(4),
                child: Sticker(cast[i % cast.length], size: 56, border: border, controller: k, blinks: false),
              ),
          ],
        ),
      ),
      kids,
    );
  }
  for (final r in results) {
    stdout.writeln('BENCH $r');
  }
  exit(0);
}

late final Map<String, List<Shape>> _art;
List<Shape> shapes(String name) => _art[name]!;
final Map<Shape, Path> _paths = Map.identity();
Path path(Shape o) => _paths[o] ??= Drawing.pathOf(o.outline);
final Map<Shape, Color> _colours = Map.identity();
Color colour(Shape o) => _colours[o] ??= Color(0xFF000000 | int.parse(o.color.substring(0, 6), radix: 16));

class _All extends CustomPainter {
  _All(this.beat, this.border) : super(repaint: beat);
  final Listenable beat;
  final double border;
  static final line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  @override
  void paint(Canvas c, Size size) {
    for (var i = 0; i < across * down; i++) {
      final d = Stickers.find(cast[i % cast.length])!, k = 56 / d.width;
      c
        ..save()
        ..translate(i % across * 64.0 + 4, i ~/ across * 64.0 + 4)
        ..scale(k);
      if (border > 0) {
        for (final (w, col) in [(border / k * 2 + 3.2, const Color(0xFFE2E2E8)), (border / k * 2, Colors.white)]) {
          for (final o in shapes(d.name)) {
            if ((o.kind != ShapeKind.fill && o.kind != ShapeKind.line) || !o.shows('calm')) continue;
            c.drawPath(
              path(o),
              line
                ..color = col
                ..strokeWidth = w + (o.stroked ? o.width : 0),
            );
          }
        }
      }
      void draw(Shape o) {
        if (!o.shows('calm')) return;
        switch (o.kind) {
          case ShapeKind.fill:
            c.drawPath(path(o), Paint()..color = colour(o));
          case ShapeKind.line || ShapeKind.dash:
            c.drawPath(
              path(o),
              line
                ..color = colour(o)
                ..strokeWidth = o.width,
            );
          case ShapeKind.clip:
            c
              ..save()
              ..clipPath(path(o));
            o.inside.forEach(draw);
            c.restore();
          case ShapeKind.eye:
            final e = o.outline, white = Rect.fromCenter(center: Offset(e.x, e.y), width: e.a * 2, height: e.b * 2);
            c
              ..drawOval(white, Paint()..color = Colors.white)
              ..save()
              ..clipPath(Path()..addOval(white))
              ..drawCircle(Offset(e.x, e.y), o.pupil, Paint())
              ..drawCircle(Offset(e.x + 5, e.y - 5), o.pupil * .26, Paint()..color = Colors.white)
              ..restore();
        }
      }

      shapes(d.name).forEach(draw);
      c.restore();
    }
  }

  @override
  bool shouldRepaint(_All old) => true;
}
