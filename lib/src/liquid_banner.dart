import 'dart:math' as m;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'motion.dart';
import 'sticker.dart';

/// What a [showLiquidBanner] says.
class LiquidBanner {
  const LiquidBanner({required this.title, this.body, this.sticker, this.leading, this.time, this.onTap});
  final String title;
  final String? body;

  /// A sticker's name, shown on the left. Or give any widget as [leading].
  final String? sticker;
  final Widget? leading;

  /// Small and on the right, like "Now".
  final String? time;

  /// The banner goes away by itself after a tap.
  final VoidCallback? onTap;
}

OverlayEntry? _current;

/// Drops a notification out of the Dynamic Island, and pours it back in.
///
/// On a phone without an island it falls from the top edge instead. A new
/// banner replaces the one showing.
///
/// It covers the whole app. Set [rootOverlay] to false to stay inside the
/// nearest [Overlay].
void showLiquidBanner(BuildContext context, LiquidBanner banner, {Duration stay = const Duration(milliseconds: 3300), bool rootOverlay = true}) {
  final overlay = Overlay.of(context, rootOverlay: rootOverlay);
  _current?.remove();
  final font = Theme.of(context).textTheme.bodyMedium ?? const TextStyle();
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _Banner(
      key: ObjectKey(entry),
      banner: banner,
      stay: stay,
      font: TextStyle(fontFamily: font.fontFamily, fontFamilyFallback: font.fontFamilyFallback, decoration: TextDecoration.none),
      gone: () {
        if (_current != entry) return;
        _current = null;
        entry.remove();
      },
    ),
  );
  _current = entry;
  overlay.insert(entry);
}

class _Banner extends StatefulWidget {
  const _Banner({super.key, required this.banner, required this.stay, required this.font, required this.gone});
  final LiquidBanner banner;
  final Duration stay;
  final TextStyle font;
  final VoidCallback gone;
  @override
  State<_Banner> createState() => _BannerState();
}

class _BannerState extends State<_Banner> with SingleTickerProviderStateMixin, ClockMixin {
  late final Spring _wide = Spring(clock, 0), _tall = Spring(clock, 0), _down = Spring(clock, 0), _say = Spring(clock, 0);

  late final Spring _isle = Spring(clock, 0, response: .4, damping: .36);
  bool _out = true;
  int _turn = 0;
  double _pull = 0;

  @override
  void initState() {
    super.initState();
    // After the first build, once Reduce Motion is known.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!clock.reduceMotion) _isle.kick(5);
      _down.to(1, response: .46, damping: .66);
      _tall.to(.12, response: .3, damping: .8);
      final mine = ++_turn;
      _later(mine, .09, () {
        _wide.to(1, response: .5, damping: .62);
        _tall.to(1, response: .46, damping: .6);
      });
      _later(mine, .2, () => _say.to(1, response: .36, damping: .74));
      _later(mine, widget.stay.inMicroseconds / 1e6, _hide);
    });
  }

  void _later(int mine, double t, VoidCallback f) => clock.after(t, () {
    if (mine == _turn) f();
  });

  void _hide() {
    if (!_out) return;
    setState(() => _out = false);
    final mine = ++_turn;
    _say.to(0, response: .2, damping: 1);
    _tall.to(.9, response: .2, damping: 1);
    _later(mine, .05, () => _wide.to(0, response: .4, damping: .84));
    _later(mine, .11, () => _tall.to(0, response: .36, damping: .8));
    _later(mine, .17, () => _down.to(0, response: .44, damping: 1));
    _later(mine, .44, () {
      if (!clock.reduceMotion) _isle.kick(8);
      HapticFeedback.selectionClick();
    });
    _later(mine, 1.1, widget.gone);
  }

  void _release(double v) {
    final up = _pull < -12 || v < -300;
    _down
      ..snap(_down.x + _shift / _travel)
      ..to(1, response: .46, damping: .6);
    _pull = 0;
    if (up) _hide();
  }

  double get _shift => _pull < 0 ? _pull * .8 : _pull * .2;
  double _travel = 1;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context), top = media.viewPadding.top;
    final island = defaultTargetPlatform == TargetPlatform.iOS && !kIsWeb && top > 50 && media.orientation == Orientation.portrait;
    final full = m.min(media.size.width - 24, 420.0), rest = m.max(top, 6) + 6.0, from = island ? 14.0 : -96.0;
    _travel = rest - from;
    final b = widget.banner;
    const white = Color(0xFFFFFFFF);
    final lead = b.leading ?? (b.sticker == null ? null : Sticker(b.sticker!, size: 40, border: 2));
    final row = SizedBox(
      width: full,
      height: 78,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            if (lead != null)
              Container(
                width: 50,
                height: 50,
                margin: const EdgeInsetsDirectional.only(end: 13),
                alignment: Alignment.center,
                decoration: const BoxDecoration(color: Color(0xFF2C2C31), shape: BoxShape.circle),
                child: lead,
              ),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    b.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: white, fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                  if (b.body != null)
                    Text(
                      b.body!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Color(0xFFB4B4BC), fontSize: 14.5, fontWeight: FontWeight.w500),
                    ),
                ],
              ),
            ),
            if (b.time != null)
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 10),
                child: Text(
                  b.time!,
                  style: const TextStyle(color: Color(0xFF8E8E96), fontSize: 13, fontWeight: FontWeight.w500),
                ),
              ),
          ],
        ),
      ),
    );
    return Align(
      alignment: Alignment.topCenter,
      child: SizedBox(
        height: rest + 160,
        width: double.infinity,
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(child: CustomPaint(painter: _InkPainter(this, island, full, from, rest))),
              ),
            ),
            Positioned(
              top: rest,
              left: 0,
              right: 0,
              child: Center(
                child: IgnorePointer(
                  ignoring: !_out,
                  child: GestureDetector(
                    onTap: () {
                      b.onTap?.call();
                      _hide();
                    },
                    onVerticalDragUpdate: (d) => setState(() {
                      _pull = rubber(_pull + d.primaryDelta!, -30, 0, give: 40);
                      clock.wake();
                    }),
                    onVerticalDragEnd: (d) => _release(d.primaryVelocity!),
                    onVerticalDragCancel: () => _release(0),
                    child: Semantics(
                      container: true,
                      liveRegion: true,
                      button: b.onTap != null,
                      child: AnimatedBuilder(
                        animation: clock,
                        builder: (_, child) => Transform.translate(
                          offset: Offset(0, _shift - 8 * (1 - _say.x)),
                          child: Transform.scale(
                            scale: lerp(.82, 1, _say.x),
                            child: Opacity(opacity: unit(_say.x * 1.3 - .3), child: child),
                          ),
                        ),
                        child: DefaultTextStyle(style: widget.font, child: row),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InkPainter extends CustomPainter {
  _InkPainter(this.s, this.island, this.full, this.from, this.rest) : super(repaint: s.clock);
  final _BannerState s;
  final bool island;
  final double full, from, rest;
  static const _black = Color(0xFF000000);

  @override
  void paint(Canvas c, Size size) {
    final mid = size.width / 2, swell = s._isle.x, pull = s._pull, down = s._down, tall = s._tall, ink = Paint()..color = _black;
    final isle = Rect.fromCenter(center: Offset(mid, 32.5 + swell * 1.5), width: 126 + swell * 22, height: 37 + swell * 9);
    final h = lerp(37, 78, tall.x) + (pull > 0 ? pull * .5 : pull * .12), top = lerp(from, rest, down.x) + s._shift;
    final r = Rect.fromLTWH(mid - lerp(island ? 122 : 150, full, s._wide.x) / 2, top, lerp(island ? 122 : 150, full, s._wide.x), m.max(8, h)),
        round = Radius.circular(m.min(r.height / 2, 36.0));
    final away = unit((r.top - isle.bottom) / 24);
    c.drawRRect(
      RRect.fromRectAndRadius(r.deflate(4).translate(0, 12), round),
      Paint()
        ..color = Color.fromRGBO(20, 20, 45, .3 * unit(down.x) * unit(tall.x))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 17),
    );
    // Near each other and moving, the two are blurred together and sharpened
    // again, so that whatever is close enough flows into one, like ink.
    final still = down.settled && tall.settled && s._isle.settled;
    final runny = island && !still ? 8.5 * unit((1.35 - away) * 1.6) * unit(s._isle.v.abs() + down.v.abs() + (1 - down.x).abs() * 20) : 0.0;
    if (runny > .4) {
      final all = Rect.fromLTWH(0, 0, size.width, rest + 120);
      c
        ..saveLayer(all, Paint()..colorFilter = const ColorFilter.matrix([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 16, -1912]))
        ..saveLayer(all, Paint()..imageFilter = ui.ImageFilter.blur(sigmaX: runny, sigmaY: runny, tileMode: TileMode.decal));
    }
    c.drawRSuperellipse(RSuperellipse.fromRectAndRadius(r, round), ink);
    if (island) {
      c.drawRSuperellipse(RSuperellipse.fromRectAndRadius(isle, Radius.circular(isle.height / 2)), ink);
      if (away < 1 && (!s._out || down.x < .98 || tall.x < .9)) {
        final gap = r.top - isle.bottom, a = isle.width / 2, thin = 1 - unit(s._wide.x * 4), b = m.min(r.width / 2, a * 1.1);
        final neck = m.min(a, b) * m.pow(unit((24 - gap) / 40), 1.5) + .8, y0 = isle.center.dy, y1 = lerp(r.top + 8, r.center.dy, thin), ym = lerp(isle.bottom, r.top, .5);
        final reach = (isle.bottom - y0) * .55, foot = m.max(4.0, (y1 - r.top) * .55), bend = m.max(2.0, gap * .3);
        for (final side in const [-1.0, 1.0]) {
          c.drawPath(
            Path()
              ..moveTo(mid, y0)
              ..lineTo(mid + side * a, y0)
              ..cubicTo(mid + side * a, y0 + reach * 1.5, mid + side * neck, ym - bend, mid + side * neck, ym)
              ..cubicTo(mid + side * neck, ym + bend, mid + side * b, y1 - foot, mid + side * b, y1)
              ..lineTo(mid, y1)
              ..close(),
            ink,
          );
        }
        c.drawRect(Rect.fromLTRB(mid - .5, y0, mid + .5, y1), ink);
      }
    }
    if (runny > .4) {
      c
        ..restore()
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_InkPainter old) => true;
}
