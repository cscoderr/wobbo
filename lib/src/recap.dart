import 'dart:math' as m;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'bouncy.dart';
import 'drawing.dart';
import 'enter.dart';
import 'letters.dart';
import 'motion.dart';
import 'rolling_money.dart';
import 'sticker.dart';

/// One loud page of a [Recap]. Fill in what you have; the rest stays away.
class RecapPage {
  const RecapPage(
    this.color, {
    this.title,
    this.number,
    this.prefix = '',
    this.suffix = '',
    this.caption,
    this.sticker,
    this.state = Mood.happy,
    this.rain,
    this.bars = const [],
    this.child,
  });

  /// Fills the screen. The writing turns dark on a light one.
  final Color color;
  final String? title, caption;

  /// Rolls up from nothing, between [prefix] and [suffix]: `$38,000`, `12.5 km`.
  final num? number;
  final String prefix, suffix;

  /// The name of the sticker that stands in the middle, and its [Sticker.mood].
  final String? sticker;
  final String state;

  /// The name of a sticker that falls behind everything.
  final String? rain;

  /// A race: who or what came first.
  final List<RecapBar> bars;

  /// Anything of your own, in place of the sticker or the bars. Wrap its parts
  /// in [Enter] to have them come in.
  final Widget? child;
}

/// One bar in [RecapPage.bars], as tall as its [value].
class RecapBar {
  const RecapBar(this.name, this.value, {this.sticker, this.color, this.label});
  final String name;
  final num value;

  /// Sits on top of the bar.
  final String? sticker;
  final Color? color;

  /// Written on the bar in place of the value.
  final String? label;
}

/// Opens a [Recap] as a circle that grows out of whatever [context] belongs to,
/// so pass the button's own context. Completes when it closes.
///
/// It covers the whole app. Set [useRootNavigator] to false to stay inside the
/// nearest [Navigator].
///
/// ```dart
/// showRecap(context, pages: const [
///   RecapPage(Color(0xFFFF7A3D), title: 'You ran', number: 312, suffix: ' km', sticker: 'kai', caption: 'That is a lot of socks'),
///   RecapPage(Color(0xFF7A4BEB), title: 'Your people', bars: [RecapBar('Mei', 64, sticker: 'mei'), RecapBar('Finn', 38, sticker: 'finn')]),
/// ]);
/// ```
Future<void> showRecap(BuildContext context, {required List<RecapPage> pages, String done = 'Done', ValueChanged<int>? onPage, bool useRootNavigator = true}) {
  final box = context.findRenderObject(), nav = Navigator.of(context, rootNavigator: useRootNavigator);
  final from = box is RenderBox && box.hasSize ? box.localToGlobal(box.size.center(Offset.zero), ancestor: nav.context.findRenderObject()) : null;
  return nav.push(
    _RecapRoute((leaving) => Recap._(pages: pages, done: done, onPage: onPage, from: from, leaving: leaving), InheritedTheme.capture(from: context, to: nav.context)),
  );
}

class _RecapRoute extends PopupRoute<void> {
  _RecapRoute(this.recap, this.themes);
  final Widget Function(Animation<double>) recap;
  final CapturedThemes themes;
  @override
  Color? get barrierColor => null;
  @override
  bool get barrierDismissible => false;
  @override
  String? get barrierLabel => null;

  @override
  Duration get transitionDuration => Duration.zero;
  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 440);
  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> secondary) => themes.wrap(recap(animation));
}

/// Someone's month, year or match, told in a few loud pages.
///
/// Tap to go on, tap the left edge to go back, pull down to leave. Most apps
/// want [showRecap]; use this to put one inside a page of your own.
class Recap extends StatefulWidget {
  const Recap({super.key, required this.pages, this.onDone, this.done = 'Done', this.onPage}) : from = null, leaving = null;
  const Recap._({required this.pages, required this.done, required this.onPage, required this.from, required this.leaving}) : onDone = null;
  final List<RecapPage> pages;

  /// Called at the end. By default it pops the route it is on.
  final VoidCallback? onDone;

  /// The button on the last page.
  final String done;

  /// Told of every new page, to play a sound of your own.
  final ValueChanged<int>? onPage;

  /// Where the circle grows from, on the page it covers.
  final Offset? from;
  final Animation<double>? leaving;

  @override
  State<Recap> createState() => _RecapState();
}

class _RecapState extends State<Recap> with SingleTickerProviderStateMixin, ClockMixin {
  static const _lively = 4.6;
  late final Spring _up = Spring(clock, 0, response: .6, damping: .9);
  late final Spring _wipe = Spring(clock, 1, response: .62, damping: .95);
  late final Spring _pull = Spring(clock, 0, response: .42, damping: .7);
  late final List<Spring> _fill = [for (final _ in widget.pages) Spring(clock, 0, response: .4, damping: 1)];
  int _at = 0, _visit = 0;
  Color? _before;
  Offset? _spot, _from;
  double _since = 0;
  bool _shut = false;
  ui.Picture? _drop;
  Size _dropSize = Size.zero;

  RecapPage get _page => widget.pages[_at];
  double get _age => clock.now - _since;
  bool get _last => _at == widget.pages.length - 1;

  @override
  void initState() {
    super.initState();
    assert(widget.pages.isNotEmpty, 'A recap needs at least one page.');
    _from = widget.from;
    widget.leaving?.addStatusListener(_status);
    Stickers.changes.addListener(_stickers);
    widget.leaving == null ? _up.snap(1) : _up.to(1);
    _arrive();
  }

  @override
  void dispose() {
    widget.leaving?.removeStatusListener(_status);
    Stickers.changes.removeListener(_stickers);
    _drop?.dispose();
    super.dispose();
  }

  void _stickers() {
    if (_drop == null) setState(_record);
  }

  void _status(AnimationStatus s) {
    if (s != AnimationStatus.reverse || _shut) return;
    _shut = true;
    _up.to(0, response: .4, damping: 1);
  }

  void _close() {
    if (_shut) return;
    HapticFeedback.selectionClick();
    if (widget.onDone case final done?) return done();
    Navigator.of(context).maybePop();
  }

  void _go(int to, Offset? spot) {
    if (_shut || to < 0) return;
    if (to >= widget.pages.length) return _close();
    HapticFeedback.selectionClick();
    setState(() {
      _before = _page.color;
      _at = to;
      _spot = spot;
      _wipe
        ..snap(0)
        ..to(1);
      _arrive();
    });
  }

  void _arrive() {
    final visit = ++_visit;
    _since = clock.now;
    for (final (i, f) in _fill.indexed) {
      f.to(i <= _at ? 1 : 0);
    }
    _record();
    clock.busy(this, true);
    clock.after(_lively, () {
      if (visit == _visit) clock.busy(this, false);
    });
    clock.after(.4, () {
      if (visit == _visit && !_shut) HapticFeedback.mediumImpact();
    });
    widget.onPage?.call(_at);
  }

  void _record() {
    _drop?.dispose();
    _drop = null;
    final d = _page.rain == null ? null : Stickers.find(_page.rain!);
    assert(d != null || _page.rain == null || !Stickers.ready, 'There is no sticker called "${_page.rain}".');
    if (d == null) return;
    final k = 40 / m.max(d.width, d.height), rec = ui.PictureRecorder();
    d.paint(Canvas(rec)..scale(k), mood: Mood.happy, border: 2 / k);
    _drop = rec.endRecording();
    _dropSize = Size(d.width * k, d.height * k);
  }

  Widget _content(Color ink) {
    final p = _page, n = p.number;
    const wait = Duration(milliseconds: 160);
    return LayoutBuilder(
      builder: (_, box) {
        final low = box.maxHeight < 480;
        return Column(
          children: [
            SizedBox(height: low ? 10 : 26),
            if (p.title != null)
              Letters(
                p.title!,
                delay: wait,
                pace: const Duration(milliseconds: 26),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: n == null ? 36 : 28, height: 1.1, fontWeight: FontWeight.w800, letterSpacing: -.6),
              ),
            if (n != null)
              Enter(
                from: From.small,
                order: 1,
                delay: wait,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: FittedBox(child: _Number(n, p.prefix, p.suffix)),
                ),
              ),
            if (p.caption != null && p.bars.isNotEmpty) _caption(p.caption!, 2),
            if (p.child case final child?)
              Expanded(child: child)
            else if (p.bars.isNotEmpty)
              Expanded(child: IgnorePointer(child: _Bars(p.bars)))
            else if (p.sticker != null)
              Expanded(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: low ? 8 : 24, horizontal: 24),
                  // A tap here turns the page, also on a sticker that listens for taps.
                  child: IgnorePointer(
                    child: Enter(
                      order: 2,
                      delay: wait,
                      distance: 260,
                      child: AnimatedBuilder(
                        animation: clock,
                        child: Center(child: Sticker(p.sticker!, size: 300, mood: p.state, border: 6)),
                        builder: (_, child) =>
                            Transform.rotate(angle: clock.reduceMotion ? 0 : .1 * m.sin(_age * 5) * unit(_lively - _age), alignment: const Alignment(0, .8), child: child),
                      ),
                    ),
                  ),
                ),
              )
            else
              const Spacer(),
            if (p.caption != null && p.bars.isEmpty) _caption(p.caption!, 5),
            if (_last)
              Enter(
                order: 6,
                delay: wait,
                distance: 90,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(28, 14, 28, 0),
                  child: Bouncy(
                    child: TextButton(
                      onPressed: _close,
                      style: TextButton.styleFrom(
                        backgroundColor: ink,
                        foregroundColor: ink == Colors.white ? const Color(0xFF111113) : Colors.white,
                        minimumSize: const Size.fromHeight(56),
                        shape: const StadiumBorder(),
                        textStyle: DefaultTextStyle.of(context).style.copyWith(fontSize: 17, fontWeight: FontWeight.w700),
                      ),
                      child: Text(widget.done),
                    ),
                  ),
                ),
              ),
            SizedBox(height: p.bars.isNotEmpty && !_last ? 0 : (low ? 10 : 26)),
          ],
        );
      },
    );
  }

  Widget _caption(String s, int order) => Enter(
    from: From.small,
    order: order,
    delay: const Duration(milliseconds: 160),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(24, 6, 24, 0),
      child: Text(
        s,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 19, height: 1.25, fontWeight: FontWeight.w600),
      ),
    ),
  );

  KeyEventResult _key(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    switch (e.logicalKey) {
      case LogicalKeyboardKey.arrowRight || LogicalKeyboardKey.space:
        _go(_at + 1, null);
      case LogicalKeyboardKey.arrowLeft:
        _go(_at - 1, null);
      case LogicalKeyboardKey.escape:
        _close();
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final light = _page.color.computeLuminance() > .45,
        ink = light ? const Color(0xFF111113) : Colors.white,
        media = MediaQuery.viewPaddingOf(context),
        full = _page.bars.isNotEmpty && !_last;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: light ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light,
      child: Focus(
        autofocus: true,
        onKeyEvent: _key,
        child: Semantics(
          scopesRoute: true,
          explicitChildNodes: true,
          onDismiss: _close,
          child: AnimatedBuilder(
            animation: clock,
            builder: (_, child) => Transform.translate(
              offset: Offset(0, _pull.x),
              child: ClipPath(clipper: _Hole(_up.x, _from, _pull.x), clipBehavior: _up.x > .996 && _pull.x < .5 ? Clip.none : Clip.antiAlias, child: child),
            ),
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.4,
              child: Material(
                type: MaterialType.transparency,
                child: DefaultTextStyle.merge(
                  style: TextStyle(color: ink),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (d) => _go(d.localPosition.dx < context.size!.width * .28 && _at > 0 ? _at - 1 : _at + 1, d.localPosition),
                    onVerticalDragUpdate: (d) => _pull.snap(m.max(0, _pull.x + d.primaryDelta!)),
                    onVerticalDragEnd: (d) {
                      if (landing(_pull.x, d.primaryVelocity!, rate: 6) > 170) {
                        _from = context.size!.center(Offset.zero);
                        _close();
                      }
                      _pull.to(0);
                    },
                    onVerticalDragCancel: () => _pull.to(0),
                    child: CustomPaint(
                      painter: _Backdrop(this),
                      child: Padding(
                        padding: EdgeInsets.only(top: media.top, bottom: full ? 0 : media.bottom),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 560),
                            child: Column(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(20, 6, 8, 0),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Semantics(
                                          label: '${_at + 1} / ${widget.pages.length}',
                                          liveRegion: true,
                                          child: CustomPaint(size: const Size.fromHeight(4), painter: _Steps(clock, _fill, ink)),
                                        ),
                                      ),
                                      IconButton(
                                        onPressed: _close,
                                        tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                                        color: ink,
                                        icon: const Icon(Icons.close_rounded, size: 24),
                                      ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  child: KeyedSubtree(key: ValueKey(_visit), child: _content(ink)),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Number extends StatefulWidget {
  const _Number(this.value, this.prefix, this.suffix);
  final num value;
  final String prefix, suffix;
  @override
  State<_Number> createState() => _NumberState();
}

class _NumberState extends State<_Number> with SingleTickerProviderStateMixin, ClockMixin {
  bool _on = false;

  @override
  void initState() {
    super.initState();
    clock.after(.35, () => setState(() => _on = true));
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.value, style = DefaultTextStyle.of(context).style.copyWith(fontSize: 64, fontWeight: FontWeight.w800, letterSpacing: -1.5);
    final (whole, decimals) = _split(v);
    return Semantics(
      label: '${widget.prefix}$v${widget.suffix}',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          RollingMoney(_on ? whole : 0, symbol: widget.prefix, decimals: decimals, style: style),
          if (widget.suffix.isNotEmpty) Text(widget.suffix, style: style.copyWith(fontSize: 38, letterSpacing: -.6)),
        ],
      ),
    );
  }

  static (int, int) _split(num v) {
    if (v is int || v == v.roundToDouble()) return (v.round(), 0);
    final tenths = (v * 10).round();
    return (tenths / 10 - v).abs() < 1e-9 ? (tenths, 1) : ((v * 100).round(), 2);
  }
}

class _Bars extends StatefulWidget {
  const _Bars(this.bars);
  final List<RecapBar> bars;
  @override
  State<_Bars> createState() => _BarsState();
}

class _BarsState extends State<_Bars> with SingleTickerProviderStateMixin, ClockMixin {
  static const _colors = [Color(0xFFFFB627), Color(0xFFFF6FAE), Color(0xFF34C77B), Color(0xFF38A3F5), Color(0xFFFF7A3D)];
  late final List<Spring> _in = [for (final _ in widget.bars) Spring(clock, 0, response: .5, damping: .55)];

  @override
  void initState() {
    super.initState();
    final order = [for (var i = 0; i < _in.length; i++) i]..sort((a, b) => widget.bars[a].value.compareTo(widget.bars[b].value));
    for (final (i, who) in order.indexed) {
      clock.after(.3 + i * .16, () => _in[who].to(1));
    }
  }

  static String _short(num v) => v.abs() >= 1e6 ? '${_trim(v / 1e6)}m' : (v.abs() >= 1e4 ? '${_trim(v / 1e3)}k' : _trim(v));
  static String _trim(num v) => v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final most = widget.bars.fold<num>(0, (a, b) => m.max(a, b.value));
    return LayoutBuilder(
      builder: (_, box) {
        final wide = m.min(124.0, (box.maxWidth - 24) / widget.bars.length), face = wide * .92;
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final (i, b) in widget.bars.indexed)
              SizedBox(
                width: wide,
                height: box.maxHeight,
                child: AnimatedBuilder(
                  animation: clock,
                  builder: (_, _) {
                    final x = _in[i].x,
                        tall = m.max(0.0, box.maxHeight - face - 16),
                        color = b.color ?? _colors[i % _colors.length],
                        ink = color.computeLuminance() > .3 ? const Color(0xFF111113) : Colors.white;
                    final h = lerp(m.min(96, tall), tall, most <= 0 ? 0 : unit(b.value / most)) * m.max(0.0, x);
                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned(
                          left: 5,
                          right: 5,
                          bottom: -40,
                          height: h + 40,
                          child: Container(
                            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(34)),
                            clipBehavior: Clip.antiAlias,
                            padding: const EdgeInsets.only(top: 22, left: 6, right: 6),
                            child: OverflowBox(
                              alignment: Alignment.topCenter,
                              minHeight: 0,
                              maxHeight: 200,
                              child: Opacity(
                                opacity: unit(x * 2 - 1),
                                child: Column(
                                  children: [
                                    FittedBox(
                                      child: Text(
                                        b.name,
                                        style: TextStyle(color: ink, fontSize: 17, fontWeight: FontWeight.w700),
                                      ),
                                    ),
                                    FittedBox(
                                      child: Text(
                                        b.label ?? _short(b.value),
                                        style: TextStyle(color: ink, fontSize: 25, fontWeight: FontWeight.w800, letterSpacing: -.5),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (b.sticker != null)
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: h - 14,
                            height: face,
                            child: Transform.scale(
                              scale: m.max(0, x),
                              alignment: Alignment.bottomCenter,
                              child: Center(
                                child: Sticker(b.sticker!, size: face, mood: Mood.happy, border: 4),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Backdrop extends CustomPainter {
  _Backdrop(this.s) : super(repaint: s.clock);
  final _RecapState s;

  @override
  void paint(Canvas c, Size size) {
    final all = Offset.zero & size, reach = size.longestSide * 1.25, w = s._wipe.x, still = s.clock.reduceMotion;
    final half = w < .996 && s._before != null;
    c
      ..save()
      ..clipRect(all)
      ..drawRect(all, Paint()..color = half ? (still ? Color.lerp(s._before, s._page.color, unit(w))! : s._before!) : s._page.color);
    if (half && !still) c.drawCircle(s._spot ?? size.center(Offset.zero), reach * m.max(0, w), Paint()..color = s._page.color);
    final t = still ? _RecapState._lively : m.min(_RecapState._lively, s._age), mid = Offset(size.width / 2, size.height * .52), rays = Path();
    for (var i = 0; i < 12; i++) {
      final a = t * .09 + i * m.pi / 6;
      rays.addPolygon([mid, mid + Offset.fromDirection(a, reach), mid + Offset.fromDirection(a + m.pi / 12, reach)], true);
    }
    c.drawPath(
      rays,
      Paint()
        ..color = (s._page.color.computeLuminance() > .45 ? Colors.black : Colors.white).withValues(
          alpha: (still ? 1 : unit(s._age * 3)) * (s._page.color.computeLuminance() > .45 ? .05 : .1),
        ),
    );
    if (s._drop case final drop? when !still) {
      final n = (size.width / 25).clamp(12, 40).round();
      for (var i = 0; i < n; i++) {
        final a = s._age - .1 - i * 2.1 / n;
        if (a < 0) continue;
        final y = -40 + 210 * a + 190 * a * a;
        if (y > size.height + 60) continue;
        c
          ..save()
          ..translate((i * 97 % (size.width - 40)) + 20 + 14 * m.sin(a * 3 + i), y)
          ..rotate(a * (i.isEven ? 2.2 : -2.6) + i)
          ..translate(-s._dropSize.width / 2, -s._dropSize.height / 2)
          ..drawPicture(drop)
          ..restore();
      }
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_Backdrop old) => true;
}

class _Steps extends CustomPainter {
  _Steps(Clock clock, this.fill, this.ink) : super(repaint: clock);
  final List<Spring> fill;
  final Color ink;

  @override
  void paint(Canvas c, Size size) {
    final cell = size.width / fill.length;
    for (final (i, f) in fill.indexed) {
      final r = Rect.fromLTWH(cell * i + 2, 0, cell - 4, size.height), round = Radius.circular(size.height / 2);
      c.drawRRect(RRect.fromRectAndRadius(r, round), Paint()..color = ink.withValues(alpha: .33));
      if (f.x > .01) c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(r.left, 0, r.width * unit(f.x), size.height), round), Paint()..color = ink);
    }
  }

  @override
  bool shouldRepaint(_Steps old) => true;
}

class _Hole extends CustomClipper<Path> {
  _Hole(this.open, this.from, this.pulled);
  final double open, pulled;
  final Offset? from;

  @override
  Path getClip(Size size) {
    if (open > .996) return Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, size.width, size.height + 60), Radius.circular(pulled.clamp(0, 48))));
    final at = from ?? size.center(Offset.zero);
    final reach = [Offset.zero, size.topRight(Offset.zero), size.bottomLeft(Offset.zero), size.bottomRight(Offset.zero)].map((c) => (c - at).distance).reduce(m.max);
    return Path()..addOval(Rect.fromCircle(center: at, radius: reach * m.max(0, open)));
  }

  @override
  bool shouldReclip(_Hole old) => open != old.open || pulled != old.pulled || from != old.from;
}
