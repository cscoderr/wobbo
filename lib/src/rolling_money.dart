import 'dart:math' as m;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'motion.dart';

/// Money whose digits roll to each new value, every one on its own spring.
///
/// ```dart
/// RollingMoney(balance)                          // $284,500
/// RollingMoney(1999, symbol: '€', decimals: 2)   // €19.99
/// ```
class RollingMoney extends StatefulWidget {
  const RollingMoney(
    this.value, {
    super.key,
    this.symbol = r'$',
    this.decimals = 0,
    this.separator = ',',
    this.point = '.',
    this.style,
    this.hidden = false,
    this.hiddenLabel = 'Hidden amount',
  }) : assert(decimals >= 0 && decimals <= 4);

  /// In the smallest unit: with two [decimals], 1999 reads 19.99.
  final int value;
  final String symbol;
  final int decimals;

  /// Between thousands, and before the decimals.
  final String separator, point;
  final TextStyle? style;

  /// Shows dots instead, for a balance nobody else should read.
  final bool hidden;

  /// What screen readers say while it is [hidden].
  final String hiddenLabel;

  /// The value as plain text, as screen readers hear it.
  String get text {
    final s = value.abs().toString().padLeft(decimals + 1, '0'), whole = s.substring(0, s.length - decimals), b = StringBuffer(value < 0 ? '-$symbol' : symbol);
    for (var i = 0; i < whole.length; i++) {
      if (i > 0 && (whole.length - i) % 3 == 0) b.write(separator);
      b.write(whole[i]);
    }
    if (decimals > 0) b.write('$point${s.substring(s.length - decimals)}');
    return b.toString();
  }

  @override
  State<RollingMoney> createState() => _RollingMoneyState();
}

class _RollingMoneyState extends State<RollingMoney> with SingleTickerProviderStateMixin, ClockMixin {
  late final List<Spring> _digits = [for (var k = 0; k < 19; k++) Spring(clock, _digit(k).toDouble(), response: .42 + m.min(k, 8) * .05, damping: .7)];
  late final Spring _count = Spring(clock, _length.toDouble(), response: .4, damping: .85);
  late final Spring _hide = Spring(clock, widget.hidden ? 1 : 0, response: .3, damping: 1);

  int get _length => m.max(widget.value.abs().toString().length, widget.decimals + 1);
  int _digit(int k) {
    final s = widget.value.abs().toString();
    return k < s.length ? s.codeUnitAt(s.length - 1 - k) - 48 : 0;
  }

  @override
  void didUpdateWidget(RollingMoney old) {
    super.didUpdateWidget(old);
    if (old.hidden != widget.hidden) _hide.to(widget.hidden ? 1 : 0);
    if (old.value == widget.value && old.decimals == widget.decimals) return;
    final up = widget.value > old.value;
    for (final (k, s) in _digits.indexed) {
      final now = s.target.round(), step = up ? (_digit(k) - now) % 10 : -((now - _digit(k)) % 10);
      if (step != 0) s.to(now + step.toDouble());
    }
    _count.to(_length.toDouble());
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.hidden ? widget.hiddenLabel : widget.text,
    child: _RawMoney(this, DefaultTextStyle.of(context).style.merge(widget.style), MediaQuery.textScalerOf(context), widget.value < 0),
  );
}

class _RawMoney extends LeafRenderObjectWidget {
  const _RawMoney(this.state, this.style, this.scaler, this.negative);
  final _RollingMoneyState state;
  final TextStyle style;
  final TextScaler scaler;
  final bool negative;
  @override
  _RenderMoney createRenderObject(BuildContext context) => _RenderMoney(state)..apply(this);
  @override
  void updateRenderObject(BuildContext context, _RenderMoney r) => r.apply(this);
}

class _RenderMoney extends RenderBox {
  _RenderMoney(this._s);
  final _RollingMoneyState _s;
  final Map<(String, int), TextPainter> _glyphs = {};
  TextStyle _style = const TextStyle();
  TextScaler _scaler = TextScaler.noScaling;
  double _cell = 0, _wide = -1;

  RollingMoney get _w => _s.widget;

  void apply(_RawMoney w) {
    if (w.style != _style || w.scaler != _scaler) {
      _style = w.style;
      _scaler = w.scaler;
      _clear();
    }
    markNeedsLayout();
  }

  void _clear() {
    for (final g in _glyphs.values) {
      g.dispose();
    }
    _glyphs.clear();
  }

  TextPainter _glyph(String s, [double a = 1]) {
    final step = (a * 20).round(), color = _style.color ?? const Color(0xFF111113);
    return _glyphs[(s, step)] ??= TextPainter(
      text: TextSpan(
        text: s,
        style: _style.copyWith(
          color: color.withValues(alpha: color.a * step / 20),
          height: 1.1,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      textDirection: TextDirection.ltr,
      textScaler: _scaler,
    )..layout();
  }

  double get _dot => _glyph('0').height * .36;

  double _width(double count) {
    final sign = (_w.value < 0 ? _glyph('-').width : 0) + _glyph(_w.symbol).width;
    final commas = m.max(0, (count - .01 - _w.decimals) ~/ 3);
    final shown = count * _cell + commas * _glyph(_w.separator).width + (_w.decimals > 0 ? _glyph(_w.point).width : 0);
    return sign + lerp(shown, 5 * _dot, _s._hide.x);
  }

  void _moved() {
    final w = _width(_s._count.x);
    (w - _wide).abs() > .01 ? markNeedsLayout() : markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _s.clock.addListener(_moved);
  }

  @override
  void detach() {
    _s.clock.removeListener(_moved);
    super.detach();
  }

  @override
  void dispose() {
    _clear();
    super.dispose();
  }

  Size _measure(BoxConstraints c, double count) {
    _cell = _glyph('0').width;
    return c.constrain(Size(_width(count), _glyph('0').height));
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => _measure(constraints, _s._count.x);
  @override
  void performLayout() {
    size = _measure(constraints, _s._count.x);
    _wide = _width(_s._count.x);
  }

  @override
  double computeMinIntrinsicWidth(double height) => _measure(const BoxConstraints(), _s._count.x).width;
  @override
  double computeMaxIntrinsicWidth(double height) => computeMinIntrinsicWidth(height);
  @override
  double computeMinIntrinsicHeight(double width) => _glyph('0').height;
  @override
  double computeMaxIntrinsicHeight(double width) => _glyph('0').height;
  @override
  double computeDistanceToActualBaseline(TextBaseline baseline) => _glyph('0').computeDistanceToActualBaseline(baseline);
  @override
  bool get isRepaintBoundary => true;
  @override
  bool hitTestSelf(Offset position) => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    final c = context.canvas, hide = unit(_s._hide.x), show = 1 - hide, h = _glyph('0').height;
    c.save();
    c.translate(offset.dx, offset.dy);
    if (_wide > size.width + .5) c.scale(size.width / _wide);
    var x = 0.0;
    void put(String s, double a) {
      final g = _glyph(s, a);
      if (a > .02) g.paint(c, Offset(x, 0));
      x += g.width;
    }

    if (_w.value < 0) put('-', 1);
    put(_w.symbol, 1);
    if (hide > .02) {
      final p = Paint()..color = (_style.color ?? const Color(0xFF111113)).withValues(alpha: hide);
      for (var i = 0; i < 5; i++) {
        c.drawCircle(Offset(x + (i + .55) * _dot, h * .52), _dot * .3 * hide, p);
      }
    }
    if (show > .02) {
      final n = m.max(_s._length, _s._count.x.ceil().clamp(1, 19));
      for (var k = n - 1; k >= 0; k--) {
        final here = unit(_s._count.x - k) * show;
        final at = _s._digits[k].x, low = at.floor(), f = at - low;
        for (final (digit, off) in [(low, -f), (low + 1, 1 - f)]) {
          final a = unit(1 - off.abs() * 1.25) * here;
          if (a > .02) {
            final g = _glyph('${digit % 10}', a);
            g.paint(c, Offset(x + (_cell - g.width) / 2, off * h * .75));
          }
        }
        x += _cell * unit(_s._count.x - k);
        if (k == _w.decimals && k > 0) {
          put(_w.point, show);
        } else if (k > _w.decimals && (k - _w.decimals) % 3 == 0) {
          put(_w.separator, here);
        }
      }
    }
    c.restore();
  }
}
