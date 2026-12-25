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

/// What moves behind the words of a [RecapPage].
enum RecapBack { rays, waves, rings, confetti, tiles, glow }

/// Where the parts of a [RecapPage] are.
enum RecapLayout {
  /// One below the other. Bars stand.
  center,

  /// The number as wide as the page, and the sticker large in a corner.
  poster,

  /// The sticker above, and the words at the lower left. Bars lie down, and race.
  side,
}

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
    this.second,
    this.back,
    this.layout,
  });

  /// Fills the screen. The writing turns dark on a light one.
  final Color color;

  /// What [color] drifts into. By default its neighbour on the colour wheel.
  final Color? second;

  /// By default every page of a recap has another one.
  final RecapBack? back;

  /// By default they take turns.
  final RecapLayout? layout;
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
  int? _before;
  Offset? _spot, _from;
  double _since = 0;
  bool _shut = false;
  ui.Picture? _drop;
  Size _dropSize = Size.zero;

  RecapPage get _page => widget.pages[_at];

  static RecapBack _backOf(List<RecapPage> pages, int i) => pages[i].back ?? RecapBack.values[i % RecapBack.values.length];
  static RecapLayout _layoutOf(List<RecapPage> pages, int i) {
    final p = pages[i];
    if (p.layout case final chosen?) return chosen;
    if (p.child != null) return RecapLayout.center;
    // Each kind of page takes turns of its own.
    final before = pages.take(i).where((q) => q.child == null && q.bars.isEmpty == p.bars.isEmpty).length;
    return p.bars.isEmpty ? RecapLayout.values[before % 3] : (before.isEven ? RecapLayout.center : RecapLayout.side);
  }

  double get _age => clock.now - _since;
  bool get _last => _at == widget.pages.length - 1;

  @override
  void initState() {
    super.initState();
    assert(widget.pages.isNotEmpty, 'A recap needs at least one page.');
    _from = widget.from;
    widget.leaving?.addStatusListener(_status);
    Stickers.changes.addListener(_stickers);
    if (!Stickers.ready) Stickers.load();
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
      _before = _at;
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

  static const _wait = Duration(milliseconds: 160);

  Widget _content(Color ink) => LayoutBuilder(
    builder: (_, box) => switch (_layoutOf(widget.pages, _at)) {
      RecapLayout.center => _center(ink, box),
      RecapLayout.poster when _page.bars.isEmpty && _page.child == null => _poster(ink, box),
      _ => _side(ink, box),
    },
  );

  Widget _title(String s, {double size = 36, TextAlign align = TextAlign.center}) => Letters(
    s,
    delay: _wait,
    pace: const Duration(milliseconds: 26),
    textAlign: align,
    style: TextStyle(fontSize: size, height: 1.06, fontWeight: FontWeight.w800, letterSpacing: -size / 60),
  );

  Widget _number(num n, {double? height, bool left = false}) => Enter(
    from: From.small,
    order: 1,
    delay: _wait,
    child: SizedBox(
      height: height,
      child: FittedBox(alignment: left ? AlignmentDirectional.centerStart : Alignment.center, child: _Number(n, _page.prefix, _page.suffix)),
    ),
  );

  // A tap here turns the page, also on a sticker that listens for taps.
  Widget _star(double size, {double lean = 0}) => IgnorePointer(
    child: Enter(
      order: 2,
      delay: _wait,
      distance: 260,
      child: AnimatedBuilder(
        animation: clock,
        child: Center(
          child: Sticker(_page.sticker!, size: size, mood: _page.state, border: 6),
        ),
        builder: (_, child) =>
            Transform.rotate(angle: lean + (clock.reduceMotion ? 0 : .1 * m.sin(_age * 5) * unit(_lively - _age)), alignment: const Alignment(0, .8), child: child),
      ),
    ),
  );

  Widget _end(Color ink) => Enter(
    order: 6,
    delay: _wait,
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
  );

  Widget _center(Color ink, BoxConstraints box) {
    final p = _page, n = p.number, low = box.maxHeight < 480;
    return Column(
      children: [
        SizedBox(height: low ? 10 : 26),
        if (p.title != null) _title(p.title!, size: n == null ? 36 : 28),
        if (n != null) Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: _number(n)),
        if (p.caption != null && p.bars.isNotEmpty) _caption(p.caption!, 2),
        if (p.child case final child?)
          Expanded(child: child)
        else if (p.bars.isNotEmpty)
          Expanded(child: IgnorePointer(child: _Bars(p.bars)))
        else if (p.sticker != null)
          Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: low ? 8 : 24, horizontal: 24),
              child: _star(300),
            ),
          )
        else
          const Spacer(),
        if (p.caption != null && p.bars.isEmpty) _caption(p.caption!, 5),
        if (_last) _end(ink),
        SizedBox(height: p.bars.isNotEmpty && !_last ? 0 : (low ? 10 : 26)),
      ],
    );
  }

  Widget _poster(Color ink, BoxConstraints box) {
    final p = _page, n = p.number, low = box.maxHeight < 480;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(24, low ? 10 : 22, 24, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (p.title != null) _title(p.title!, size: n != null ? 30 : (low ? 40 : 60), align: TextAlign.start),
              if (n != null) _number(n, height: m.min(box.maxWidth * .42, box.maxHeight * .24), left: true),
              if (p.caption != null) _caption(p.caption!, 2, left: true),
            ],
          ),
        ),
        Expanded(
          child: p.sticker == null
              ? const SizedBox()
              : LayoutBuilder(
                  builder: (_, room) {
                    final size = m.min(room.maxWidth * 1.08, room.maxHeight * 1.12);
                    return OverflowBox(
                      alignment: const Alignment(1, -.2),
                      minWidth: 0,
                      minHeight: 0,
                      maxWidth: size,
                      maxHeight: size,
                      child: Transform.translate(offset: Offset(size * .1, size * (_last ? .02 : .1)), child: _star(size, lean: -.12)),
                    );
                  },
                ),
        ),
        if (_last) ...[_end(ink), SizedBox(height: low ? 10 : 26)],
      ],
    );
  }

  Widget _side(Color ink, BoxConstraints box) {
    final p = _page, n = p.number, low = box.maxHeight < 480, race = p.bars.isNotEmpty;
    final words = Padding(
      padding: EdgeInsets.fromLTRB(24, race ? (low ? 8 : 18) : 0, 24, race ? (low ? 6 : 14) : 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (p.title != null) _title(p.title!, size: n != null ? 30 : (low || race ? 38 : 54), align: TextAlign.start),
          if (n != null) _number(n, height: m.min(box.maxWidth * .3, box.maxHeight * .2), left: true),
          if (p.caption != null) _caption(p.caption!, race ? 2 : 5, left: true),
        ],
      ),
    );
    final Widget main = switch (p) {
      RecapPage(:final child?) => child,
      RecapPage(bars: [_, ...]) => IgnorePointer(child: _Lanes(p.bars)),
      RecapPage(sticker: _?) => Padding(padding: EdgeInsets.fromLTRB(16, low ? 4 : 12, 16, low ? 4 : 8), child: _star(m.min(box.maxWidth, 460))),
      _ => const SizedBox(),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (race) words,
        Expanded(child: main),
        if (!race) words,
        if (_last) _end(ink),
        SizedBox(height: low ? 10 : 26),
      ],
    );
  }

  Widget _caption(String s, int order, {bool left = false}) => Enter(
    from: From.small,
    order: order,
    delay: _wait,
    child: Padding(
      padding: EdgeInsets.fromLTRB(left ? 0 : 24, 6, left ? 0 : 24, 0),
      child: Text(
        s,
        textAlign: left ? TextAlign.start : TextAlign.center,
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
        full = _page.bars.isNotEmpty && !_last && _layoutOf(widget.pages, _at) == RecapLayout.center;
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

const _barColors = [Color(0xFFFFB627), Color(0xFFFF6FAE), Color(0xFF34C77B), Color(0xFF38A3F5), Color(0xFFFF7A3D)];

class _Bars extends StatefulWidget {
  const _Bars(this.bars);
  final List<RecapBar> bars;
  @override
  State<_Bars> createState() => _BarsState();
}

class _BarsState extends State<_Bars> with SingleTickerProviderStateMixin, ClockMixin {
  static const _colors = _barColors;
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

/// The bars of [_Bars], lying down: whoever is on one runs to its end.
class _Lanes extends StatefulWidget {
  const _Lanes(this.bars);
  final List<RecapBar> bars;
  @override
  State<_Lanes> createState() => _LanesState();
}

class _LanesState extends State<_Lanes> with SingleTickerProviderStateMixin, ClockMixin {
  late final List<Spring> _in = [for (final _ in widget.bars) Spring(clock, 0, response: 1.1, damping: .72)];

  @override
  void initState() {
    super.initState();
    for (final (i, s) in _in.indexed) {
      clock.after(.35 + i * .07, () => s.to(1));
    }
  }

  @override
  Widget build(BuildContext context) {
    final most = widget.bars.fold<num>(0, (a, b) => m.max(a, b.value));
    return LayoutBuilder(
      builder: (_, box) {
        final lane = m.min(118.0, box.maxHeight / widget.bars.length), tall = lane * .66, face = lane * .92;
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, b) in widget.bars.indexed)
              SizedBox(
                height: lane,
                width: box.maxWidth,
                child: AnimatedBuilder(
                  animation: clock,
                  child: b.sticker == null ? null : Sticker(b.sticker!, size: face, mood: Mood.happy, border: 4),
                  builder: (_, child) {
                    final s = _in[i], color = b.color ?? _barColors[i % _barColors.length], ink = color.computeLuminance() > .3 ? const Color(0xFF111113) : Colors.white;
                    final room = box.maxWidth - face * .62 - 10, w = lerp(m.min(150, room), room, most <= 0 ? 0 : unit(b.value / most)) * m.max(0.0, s.x), x = s.x;
                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned(
                          left: -40,
                          top: (lane - tall) / 2,
                          width: w + 40,
                          height: tall,
                          child: Container(
                            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(tall * .42)),
                            padding: EdgeInsets.only(left: 64, right: child == null ? 16 : face * .44),
                            alignment: Alignment.centerLeft,
                            child: Opacity(
                              opacity: unit(x * 2 - 1),
                              child: FittedBox(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      b.name,
                                      style: TextStyle(color: ink, fontSize: 16, height: 1.1, fontWeight: FontWeight.w700),
                                    ),
                                    Text(
                                      b.label ?? _BarsState._short(b.value),
                                      style: TextStyle(color: ink, fontSize: 25, height: 1.1, fontWeight: FontWeight.w800, letterSpacing: -.5),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (child != null)
                          Positioned(
                            left: w - face * .42,
                            top: (lane - face) / 2,
                            width: face,
                            height: face,
                            child: Transform.rotate(
                              angle: (s.v * .16).clamp(-.35, .35),
                              child: Center(child: child),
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

Color _secondOf(RecapPage p) {
  if (p.second case final c?) return c;
  final h = HSLColor.fromColor(p.color);
  // Yellows go towards orange: the other way is a sour green.
  final by = h.hue > 22 && h.hue < 75 ? -20 : 38;
  return h.withHue((h.hue + by) % 360).withSaturation(m.min(1, h.saturation * 1.05)).withLightness((h.lightness * .94).clamp(0, 1)).toColor();
}

class _Backdrop extends CustomPainter {
  _Backdrop(this.s) : super(repaint: s.clock);
  final _RecapState s;

  static final _scraps = () {
    final r = m.Random(11);
    return [for (var i = 0; i < 46; i++) (r.nextDouble(), r.nextDouble(), r.nextDouble(), r.nextInt(3))];
  }();

  @override
  void paint(Canvas c, Size size) {
    final all = Offset.zero & size, reach = size.longestSide * 1.25, w = s._wipe.x, still = s.clock.reduceMotion;
    final before = w < .996 ? s._before : null, pages = s.widget.pages, t = still ? _RecapState._lively : m.min(_RecapState._lively, s._age);
    c
      ..save()
      ..clipRect(all);
    if (before != null) _ground(c, all, pages[before], _RecapState._lively, 1);
    if (before == null) {
      _ground(c, all, s._page, t, 1);
    } else if (still) {
      _ground(c, all, s._page, t, unit(w));
    } else {
      final hole = Rect.fromCircle(center: s._spot ?? size.center(Offset.zero), radius: reach * m.max(0, w));
      c
        ..save()
        ..clipPath(Path()..addOval(hole));
      _ground(c, all, s._page, t, 1);
      c.restore();
    }
    final light = s._page.color.computeLuminance() > .45, show = still ? 1.0 : unit(s._age * 3);
    _pattern(c, size, _RecapState._backOf(pages, s._at), t, show, light);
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

  /// The two colours, slowly turning round each other. The words have to stay
  /// readable, so the second never quite takes over.
  void _ground(Canvas c, Rect all, RecapPage p, double t, double alpha) {
    final a = .9 + t * .28, to = Alignment(m.cos(a), m.sin(a)), mix = Color.lerp(p.color, _secondOf(p), .72)!;
    c.drawRect(
      all,
      Paint()
        ..shader = LinearGradient(
          begin: -to,
          end: to,
          stops: const [.3, 1],
          colors: [
            p.color.withValues(alpha: alpha),
            mix.withValues(alpha: alpha),
          ],
        ).createShader(all),
    );
  }

  void _pattern(Canvas c, Size size, RecapBack back, double t, double show, bool light) {
    final mid = Offset(size.width / 2, size.height * .52), reach = size.longestSide * 1.25, on = light ? Colors.black : Colors.white;
    Paint faint(double a) => Paint()..color = on.withValues(alpha: a * (light ? .5 : 1) * show);
    switch (back) {
      case RecapBack.rays:
        final rays = Path();
        for (var i = 0; i < 12; i++) {
          final a = t * .09 + i * m.pi / 6;
          rays.addPolygon([mid, mid + Offset.fromDirection(a, reach), mid + Offset.fromDirection(a + m.pi / 12, reach)], true);
        }
        c.drawPath(rays, faint(.1));
      case RecapBack.waves:
        for (var n = 0; n < 4; n++) {
          final rise = smooth(ramp(t, n * .1, .9 + n * .1)), y = lerp(size.height + 40, size.height * (.5 + n * .14), rise);
          final p = Path()..moveTo(0, size.height);
          for (var i = 0; i <= 30; i++) {
            p.lineTo(size.width * i / 30, y + (26 - n * 3) * m.sin(i / 30 * 5.4 + n * 1.7 + t * (n.isEven ? .7 : -.6)));
          }
          c.drawPath(p..lineTo(size.width, size.height), faint(.085));
        }
      case RecapBack.rings:
        final step = size.shortestSide * .17;
        for (var i = 8; i >= 0; i--) {
          final r = (i + (t * .34) % 1) * step * m.min(1, .4 + t);
          if (r <= 0) continue;
          c.drawCircle(
            mid,
            r + step * .25,
            faint(.09)
              ..style = PaintingStyle.stroke
              ..strokeWidth = step * .5,
          );
        }
      case RecapBack.confetti:
        final colors = [on, _secondOf(s._page), Color.lerp(s._page.color, on, .55)!];
        for (final (x, y, z, kind) in _scraps) {
          final fall = 1 - m.pow(1 - unit((t - z * .5) / 2.6), 3), big = 7 + z * 13;
          c
            ..save()
            ..translate(x * size.width + 12 * m.sin(t * 1.2 + z * 9), lerp(-60, y * size.height, fall.toDouble()))
            ..rotate(z * 6 + t * (z - .5) * 1.6);
          final paint = Paint()..color = colors[kind].withValues(alpha: (light ? .3 : .42) * show);
          final r = Rect.fromCenter(center: Offset.zero, width: big * 1.6, height: big * .7);
          kind == 0 ? c.drawCircle(Offset.zero, big * .45, paint) : c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(kind == 1 ? big : 3)), paint);
          c.restore();
        }
      case RecapBack.tiles:
        final cell = size.shortestSide / 6, rows = (size.height / cell).ceil() + 1;
        for (var y = 0; y < rows; y++) {
          for (var x = 0; x < 6; x++) {
            final z = (x * 7 + y * 13 + x * y * 5) % 10 / 10, grow = smooth(unit((t - (x + y) * .05) / .5)), breath = .5 + .5 * m.sin(t * 1.5 + z * 6);
            final r = Rect.fromCenter(center: Offset((x + .5) * cell, (y + .5) * cell), width: cell * .86 * grow, height: cell * .86 * grow);
            c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(cell * .22)), faint(.02 + .1 * z * lerp(.5, 1, breath)));
          }
        }
      case RecapBack.glow:
        final second = _secondOf(s._page);
        for (var i = 0; i < 4; i++) {
          final a = i * 1.9 + t * (i.isEven ? .32 : -.26),
              at = mid + Offset(m.cos(a) * size.width * .42, m.sin(a * 1.2) * size.height * .36),
              r = size.shortestSide * (.55 + i * .08);
          final color = i.isEven ? Color.lerp(second, on, light ? .0 : .22)! : Color.lerp(s._page.color, light ? Colors.white : Colors.black, .3)!;
          c.drawImageRect(
            _light,
            const Rect.fromLTWH(0, 0, 128, 128),
            Rect.fromCircle(center: at, radius: r),
            Paint()
              ..filterQuality = FilterQuality.low
              ..colorFilter = ColorFilter.mode(color.withValues(alpha: .5 * show), BlendMode.srcIn),
          );
        }
    }
  }

  /// A soft round light, drawn once: large gradients are slow to draw anew in every frame.
  static final ui.Image _light = () {
    const all = Rect.fromLTWH(0, 0, 128, 128);
    final r = ui.PictureRecorder();
    Canvas(r).drawRect(all, Paint()..shader = const RadialGradient(colors: [Color(0xFFFFFFFF), Color(0x00FFFFFF)]).createShader(all));
    final picture = r.endRecording(), image = picture.toImageSync(128, 128);
    picture.dispose();
    return image;
  }();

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
