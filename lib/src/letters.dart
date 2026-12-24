import 'dart:math' as m;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'motion.dart';

/// Text that arrives as if it were being said: letter after letter, each fading
/// in and rising a little into its place.
///
/// ```dart
/// Letters('Half an hour away from my screen.', style: TextStyle(fontSize: 17))
/// ```
///
/// It takes up its full room from the start, so nothing around it moves. Letters
/// that join, as in Arabic, stay joined, and screen readers hear the whole text
/// at once. New [text] arrives in the same way.
class Letters extends StatefulWidget {
  const Letters(this.text, {super.key, this.style, this.textAlign, this.delay = Duration.zero, this.pace = const Duration(milliseconds: 18)});
  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;

  /// A wait before the first letter.
  final Duration delay;

  /// The time between letters. A long text goes faster, to be there within a
  /// second.
  final Duration pace;

  @override
  State<Letters> createState() => _LettersState();
}

class _LettersState extends State<Letters> with SingleTickerProviderStateMixin, ClockMixin {
  static const _each = .13, _most = .8;
  late List<String> _parts;
  late double _start, _pace;

  @override
  void initState() {
    super.initState();
    _begin();
  }

  @override
  void didUpdateWidget(Letters old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text) _begin();
  }

  void _begin() {
    _parts = [...widget.text.characters];
    _start = clock.now + widget.delay.inMicroseconds / 1e6;
    _pace = m.min(widget.pace.inMicroseconds / 1e6, _most / m.max(1, _parts.length));
    clock.busy(this, true);
    final text = widget.text;
    clock.after(_start - clock.now + _pace * _parts.length + _each + .02, () => text == widget.text ? clock.busy(this, false) : null);
  }

  double _at(int i) => clock.reduceMotion ? 1 : unit((clock.now - _start - i * _pace) / _each);

  @override
  Widget build(BuildContext context) => _Rising(
    state: this,
    child: Text(widget.text, style: widget.style, textAlign: widget.textAlign),
  );
}

class _Rising extends SingleChildRenderObjectWidget {
  const _Rising({required this.state, required super.child});
  final _LettersState state;

  @override
  _RenderRising createRenderObject(BuildContext context) => _RenderRising(state);
}

class _RenderRising extends RenderProxyBox {
  _RenderRising(this.state);
  final _LettersState state;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    state.clock.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    state.clock.removeListener(markNeedsPaint);
    super.detach();
  }

  RenderParagraph? get _paragraph {
    RenderObject? at = child;
    while (at != null && at is! RenderParagraph) {
      RenderObject? next;
      at.visitChildren((c) => next ??= c);
      at = next;
    }
    return at as RenderParagraph?;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final text = child, words = _paragraph, parts = state._parts;
    if (text == null || words == null || parts.isEmpty || state._at(parts.length - 1) >= 1) return super.paint(context, offset);
    final there = <Rect>[], c = context.canvas;
    var from = 0;
    for (final (i, part) in parts.indexed) {
      final to = from + part.length, p = state._at(i);
      if (p <= 0) break;
      for (final box in words.getBoxesForSelection(TextSelection(baseOffset: from, extentOffset: to))) {
        final r = box.toRect().shift(offset);
        if (r.width <= 0) continue;
        if (p >= 1) {
          final last = there.lastOrNull;
          last != null && (last.top - r.top).abs() < .5 && (last.right - r.left).abs() < .5 ? there.last = last.expandToInclude(r) : there.add(r);
          continue;
        }
        final up = r.height * .3 * (1 - smooth(p));
        c
          ..save()
          ..translate(0, up)
          ..clipRect(r)
          ..saveLayer(r, Paint()..color = Color.fromRGBO(0, 0, 0, p));
        context.paintChild(text, offset);
        c
          ..restore()
          ..restore();
      }
      from = to;
    }
    if (there.isEmpty) return;
    final window = Path();
    there.forEach(window.addRect);
    c
      ..save()
      ..clipPath(window);
    context.paintChild(text, offset);
    c.restore();
  }
}

/// Three dots that hop while someone is writing. Follow them with [Letters].
class TypingDots extends StatefulWidget {
  const TypingDots({super.key, this.color = const Color(0xFF8E8D94), this.size = 7, this.semanticLabel});
  final Color color;

  /// How wide one dot is.
  final double size;

  /// What screen readers say, for example 'Mei is writing'.
  final String? semanticLabel;

  @override
  State<TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<TypingDots> with SingleTickerProviderStateMixin, ClockMixin {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    clock.busy(this, !clock.reduceMotion);
  }

  @override
  Widget build(BuildContext context) {
    final dots = CustomPaint(size: Size(widget.size * 4.2, widget.size * 2), painter: _Dots(clock, widget.color, widget.size));
    return widget.semanticLabel == null ? ExcludeSemantics(child: dots) : Semantics(label: widget.semanticLabel, liveRegion: true, child: dots);
  }
}

class _Dots extends CustomPainter {
  _Dots(this.clock, this.color, this.size) : super(repaint: clock);
  final Clock clock;
  final Color color;
  final double size;

  @override
  void paint(Canvas c, Size box) {
    for (var i = 0; i < 3; i++) {
      final up = clock.reduceMotion ? 0.0 : m.max(0.0, m.sin(clock.now * 6.2 - i * .75));
      c.drawCircle(Offset(size * (.5 + i * 1.6), box.height * .62 - size * .48 * up), size / 2, Paint()..color = color.withValues(alpha: color.a * (.5 + .5 * up)));
    }
  }

  @override
  bool shouldRepaint(_Dots old) => old.color != color || old.size != size;
}
