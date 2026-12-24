import 'dart:math' as m;

import 'package:flutter/widgets.dart';

import 'drawing.dart';
import 'motion.dart';
import 'sticker.dart';

/// A jar with a face. Raise [coins] and they fall in.
///
/// ```dart
/// CoinJar(coins: saved, color: Colors.purple, icon: 'plane')
/// ```
class CoinJar extends StatefulWidget {
  const CoinJar({
    super.key,
    required this.coins,
    this.height = 280,
    this.color = const Color(0xFF9B5BFF),
    this.icon,
    this.onCoinLanded,
    this.onFull,
    this.semanticLabel = 'Savings jar',
  }) : assert(coins >= 0);

  /// How many of [capacity] are in it. Work it out from your own goal:
  /// `(saved / goal * CoinJar.capacity).floor()`.
  final int coins;
  static const int capacity = 40;
  final double height;
  final Color color;

  /// A sticker stuck on the glass: what the money is for.
  final String? icon;

  /// A good moment for a tick of haptics.
  final VoidCallback? onCoinLanded, onFull;
  final String semanticLabel;

  @override
  State<CoinJar> createState() => _CoinJarState();
}

class _CoinJarState extends State<CoinJar> with SingleTickerProviderStateMixin, ClockMixin {
  late final Spring _lid = Spring(clock, 0, response: .3, damping: .55), _bump = Spring(clock, 0, response: .3, damping: .3);
  late final StickerLife _face = StickerLife(clock);
  late int _in = m.min(widget.coins, CoinJar.capacity);
  final List<_Drop> _air = [];
  int _pour = 0;

  @override
  void initState() {
    super.initState();
    Stickers.load();
    clock
      ..ambient = (() => _air.isNotEmpty)
      ..onStep = _step;
  }

  @override
  void didUpdateWidget(CoinJar old) {
    super.didUpdateWidget(old);
    final want = m.min(widget.coins, CoinJar.capacity);
    if (want < _in) {
      _air.removeWhere((d) => d.n >= want);
      _in = want;
      return;
    }
    if (want == _in) return;
    if (clock.reduceMotion) {
      _in = want;
      if (want == CoinJar.capacity) widget.onFull?.call();
      return;
    }
    _lid.to(1);
    _face.look(const Offset(0, -300));
    final gap = m.min(.1, 1.2 / (want - _in)), mine = ++_pour;
    for (var n = _in; n < want; n++) {
      _air.add(_Drop(n, -.12 - (n - _in) * gap));
    }
    _in = want;
    clock.after(.9 + _air.length * gap, () {
      if (mine != _pour) return;
      _lid.to(0);
      _face.look(null);
    });
  }

  void _step(double dt) {
    for (final d in _air) {
      final before = d.age;
      d.age += dt;
      if (before >= d.lands || d.age < d.lands) continue;
      _bump.kick(clock.reduceMotion ? 0 : 1.6);
      widget.onCoinLanded?.call();
      if (d.n == CoinJar.capacity - 1) {
        _face.cheer(const Duration(seconds: 4));
        widget.onFull?.call();
      }
    }
    _air.removeWhere((d) => d.age >= d.lands);
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.semanticLabel,
    value: '${(m.min(widget.coins, CoinJar.capacity) * 100 / CoinJar.capacity).round()}% full',
    child: RepaintBoundary(
      child: CustomPaint(size: Size(widget.height * 250 / 330, widget.height), painter: _JarPainter(this)),
    ),
  );
}

class _JarPainter extends CustomPainter {
  _JarPainter(this.s) : super(repaint: Listenable.merge([s.clock, Stickers.changes]));
  final _CoinJarState s;
  static const _white = Color(0xFFFFFFFF), _r = 16.6;
  static final _glass = Drawing.path('S -84,-256! 84,-256! 92,-236 114,-206 116,-120 112,-30 92,-2 0,2 -92,-2 -112,-30 -116,-120 -114,-206 -92,-236');
  static final _shine = Drawing.path('C -92,-200 -98,-130 -92,-60');
  static final _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  static Offset cell(int n) {
    final pair = n ~/ 11, i = n % 11, odd = i >= 6, x = odd ? (i - 8) * 2 * _r : (i - 2.5) * 2 * _r;
    return Offset(x + (n * 37 % 7 - 3) * .5, -22 - (pair * 2 + (odd ? 1 : 0)) * _r * 1.74 + (n * 13 % 5 - 2) * .5);
  }

  @override
  void paint(Canvas c, Size size) {
    final w = s.widget, k = size.height / 330, b = s._bump.x, hop = s._face.hop.x, dark = Color.lerp(w.color, const Color(0xFF000000), .25)!;
    c
      ..save()
      ..translate(size.width / 2, size.height - 14 * k)
      ..scale(k);
    c.drawOval(const Rect.fromLTRB(-104, -9, 104, 13), Paint()..color = const Color(0x1F14142D));
    c
      ..save()
      ..scale(1 + b * .05 + hop * .05, 1 - b * .05 + hop * .07);
    void glass(double width, Color col) => c.drawPath(
      _glass,
      _line
        ..strokeWidth = width
        ..color = col,
    );
    glass(15, const Color(0xFFE2E2E8));
    glass(12, _white);
    c.drawPath(_glass, Paint()..color = Color.lerp(w.color, _white, .74)!);
    final up = {for (final d in s._air) d.n};
    c
      ..save()
      ..clipPath(_glass);
    for (var n = 0; n < s._in; n++) {
      if (!up.contains(n)) _coin(c, cell(n), n);
    }
    c.restore();
    for (final d in s._air) {
      if (d.age > 0) _coin(c, d.at, d.n);
    }
    glass(5, Color.lerp(w.color, _white, .25)!);
    c.drawPath(
      _shine,
      _line
        ..strokeWidth = 11
        ..color = const Color(0xB3FFFFFF),
    );
    final face = Stickers.find('jar_face'), icon = w.icon == null ? null : Stickers.find(w.icon!);
    if (face != null) {
      c
        ..save()
        ..translate(-88, -200);
      s._face.paint(c, const Size(176, 176), face, mood: s._in >= CoinJar.capacity || s._air.isNotEmpty ? Mood.happy : Mood.calm, edge: null);
      c.restore();
    }
    if (icon != null) {
      final f = 76 / m.max(icon.width, icon.height);
      c
        ..save()
        ..translate(74, -40)
        ..rotate(.14)
        ..scale(f)
        ..translate(-icon.width / 2, -icon.height / 2);
      icon.paint(c, border: 4 / f);
      c.restore();
    }
    c.restore();
    final l = s._lid.x;
    c
      ..save()
      ..translate(84 * l, -262 - 34 * l)
      ..rotate(.5 * l);
    void slab(Rect r, double round, Color col) => c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(round)), Paint()..color = col);
    slab(const Rect.fromLTWH(-94, -26, 188, 40), 14, _white);
    slab(const Rect.fromLTWH(-90, -22, 180, 32), 11, w.color);
    slab(const Rect.fromLTWH(-90, -2, 180, 12), 6, dark);
    c
      ..restore()
      ..restore();
  }

  static void _coin(Canvas c, Offset o, int n) {
    final rim = Paint()..color = const Color(0xFFE39A12);
    c
      ..drawCircle(o, _r - .3, rim)
      ..drawCircle(o, _r - 3.4, Paint()..color = const Color(0xFFFFC93C))
      ..save()
      ..translate(o.dx, o.dy)
      ..rotate((n * 53 % 13 - 6) * .12);
    for (final r in const [Rect.fromLTWH(-5, -6.5, 3, 13), Rect.fromLTWH(2, -6.5, 3, 13), Rect.fromLTWH(-8, -1.4, 16, 2.8)]) {
      c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(1.5)), rim);
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_JarPainter old) => true;
}

class _Drop {
  _Drop(this.n, this.age);
  final int n;

  double age;
  static const double _g = 2600, _from = -392;
  double get lands => m.sqrt(2 * (_JarPainter.cell(n).dy - _from) / _g);
  Offset get at {
    final to = _JarPainter.cell(n), y = _from + .5 * _g * age * age;
    return Offset(to.dx * unit((y + 270) / 90), m.min(y, to.dy));
  }
}
