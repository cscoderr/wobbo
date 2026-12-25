import 'dart:math' as m;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'motion.dart';

/// The values that [DayGraph] and [YearGraph] want, out of what an app has:
/// some days, in any order, with or without a time. Days in between are 0, and
/// more than one value on a day is added up.
///
/// ```dart
/// DayGraph(values: valuesByDay({for (final r in runs) r.date: r.kilometres}))
/// DayGraph(values: valuesByDay({for (final d in checkIns) d: 1}))
/// ```
///
/// The last value is that of [until], by default today. Later days are left out.
List<num> valuesByDay(Map<DateTime, num> days, {DateTime? until}) {
  int day(DateTime d) => DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
  final last = day(until ?? DateTime.now()), sums = <int, num>{};
  for (final MapEntry(key: at, :value) in days.entries) {
    final d = day(at);
    if (d <= last) sums[d] = (sums[d] ?? 0) + value;
  }
  if (sums.isEmpty) return const [];
  return [for (var d = sums.keys.reduce(m.min); d <= last; d++) sums[d] ?? 0];
}

/// Every day as a small tile, a week to a column: a habit, a training plan or
/// a year of work at a glance.
///
/// The tiles come in as a wave, swell under the finger, and turn over when the
/// days or the colour change.
///
/// ```dart
/// DayGraph(values: [2, 0, 5, 3], color: Colors.green)   // the last one is today
/// ```
class DayGraph extends StatefulWidget {
  const DayGraph({
    super.key,
    required this.values,
    this.until,
    this.most,
    this.color = const Color(0xFF2FB765),
    this.emptyColor,
    this.colorOf,
    this.weeks,
    this.gap = 4,
    this.maxTile = 30,
    this.startOfWeek = DateTime.monday,
    this.months = const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'],
    this.onDay,
    this.onTapDay,
    this.semanticLabel,
  });

  /// One for each day, the oldest first.
  final List<num> values;

  /// The day of the last value. By default today.
  final DateTime? until;

  /// The value with the full [color]. By default the highest of [values].
  final num? most;

  /// Of a full day. Lesser days are paler.
  final Color color;

  /// Of a day with nothing. By default a faint shade of the text around it.
  final Color? emptyColor;

  /// Colours days by a rule of your own, in place of [color]. Not asked for days with nothing.
  final Color Function(DateTime day, num value)? colorOf;

  /// How many columns. By default as many as fit well.
  final int? weeks;
  final double gap, maxTile;

  /// [DateTime.monday] or [DateTime.sunday], say.
  final int startOfWeek;

  /// Written above the week a month begins in. Empty for none.
  final List<String> months;

  /// Told which day is under the finger, and null when it leaves.
  final void Function(DateTime? day, num value)? onDay;

  /// Told the day that was tapped, and where its tile is on the screen, so that
  /// what opens can grow out of it.
  final void Function(DateTime day, num value, Rect tile)? onTapDay;

  /// What screen readers say about all of it.
  final String? semanticLabel;

  @override
  State<DayGraph> createState() => _DayGraphState();
}

/// What a graph looks like at one time.
typedef _Look = ({List<num> values, DateTime until, num most, Color color, Color Function(DateTime, num)? colorOf});

class _DayGraphState extends State<DayGraph> with SingleTickerProviderStateMixin, ClockMixin {
  static const _step = .022, _turn = .42;
  late final Spring _press = Spring(clock, 0, response: .28, damping: .7);
  late _Look _now = _look();
  _Look? _before;
  double _since = 0;
  int _wave = 0;
  Offset _finger = Offset.zero;
  DateTime? _day;

  _Look _look() {
    final d = widget.until ?? DateTime.now();
    return (
      values: [...widget.values],
      until: DateTime(d.year, d.month, d.day),
      most: widget.most ?? widget.values.fold<num>(0, (a, b) => m.max(a, b)),
      color: widget.color,
      colorOf: widget.colorOf,
    );
  }

  @override
  void initState() {
    super.initState();
    _roll();
  }

  void _roll() {
    final wave = ++_wave;
    _since = clock.now;
    clock.busy(this, true);
    clock.after(2.4, () {
      if (wave != _wave) return;
      _before = null;
      clock.busy(this, false);
    });
  }

  @override
  void didUpdateWidget(DayGraph old) {
    super.didUpdateWidget(old);
    final next = _look();
    final same = next.until == _now.until && next.color == _now.color && next.most == _now.most && _same(next.values, _now.values);
    if (same) {
      _now = next;
      return;
    }
    _before = _now;
    _now = next;
    _roll();
  }

  static bool _same(List<num> a, List<num> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  int _row(DateTime d) => (d.weekday - widget.startOfWeek + 7) % 7;
  static DateTime _back(DateTime d, int days) => DateTime(d.year, d.month, d.day - days);
  static num _valueOf(_Look l, int back) => back < 0 || back >= l.values.length ? 0 : l.values[l.values.length - 1 - back];

  /// How many days before the last one the tile at [column] and [row] is. Below 0 is the future.
  int _daysBack(int column, int row, int weeks) => (weeks - 1 - column) * 7 + _row(_now.until) - row;

  void _touch(Offset at, _Grid g) {
    _finger = at;
    _press.to(1);
    final column = ((at.dx - g.left) / g.pitch).floor().clamp(0, g.weeks - 1), row = ((at.dy - g.top) / g.pitch).floor().clamp(0, 6), back = _daysBack(column, row, g.weeks);
    final day = back < 0 ? null : _back(_now.until, back);
    if (day == _day) return;
    _day = day;
    HapticFeedback.selectionClick();
    widget.onDay?.call(day, back < 0 ? 0 : _valueOf(_now, back));
  }

  void _open(_Grid g) {
    final day = _day;
    _leave();
    if (day == null) return;
    final u = _now.until, back = DateTime.utc(u.year, u.month, u.day).difference(DateTime.utc(day.year, day.month, day.day)).inDays;
    final at = (g.weeks - 1) * 7 + _row(u) - back, box = context.findRenderObject()! as RenderBox;
    final tile = Rect.fromLTWH(g.left + at ~/ 7 * g.pitch, g.top + at % 7 * g.pitch, g.tile, g.tile);
    widget.onTapDay?.call(day, _valueOf(_now, back), MatrixUtils.transformRect(box.getTransformTo(null), tile));
  }

  void _leave() {
    _press.to(0);
    if (_day == null) return;
    _day = null;
    widget.onDay?.call(null, 0);
  }

  @override
  Widget build(BuildContext context) {
    final ink = DefaultTextStyle.of(context).style.color ?? const Color(0xFF111113), empty = widget.emptyColor ?? ink.withValues(alpha: .1);
    return LayoutBuilder(
      builder: (_, box) {
        final wide = box.hasBoundedWidth ? box.maxWidth : 320.0, gap = widget.gap;
        final weeks = m.max(1, widget.weeks ?? ((wide + gap) / (22 + gap)).floor());
        final tile = m.max(1.0, m.min(widget.maxTile, (wide - gap * (weeks - 1)) / weeks)), pitch = tile + gap, top = widget.months.isEmpty ? 0.0 : 22.0;
        final g = _Grid(weeks, tile, pitch, (wide - pitch * weeks + gap) / 2, top);
        final touch = widget.onDay != null || widget.onTapDay != null;
        Widget graph = CustomPaint(
          size: Size(wide, top + pitch * 7 - gap),
          painter: _DayPainter(this, g, empty, DefaultTextStyle.of(context).style.copyWith(fontSize: 12, height: 1, color: ink.withValues(alpha: .6), fontWeight: FontWeight.w600)),
        );
        if (touch) {
          graph = GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => _touch(d.localPosition, g),
            onTapUp: (_) => _open(g),
            onTapCancel: _leave,
            onHorizontalDragStart: (d) => _touch(d.localPosition, g),
            onHorizontalDragUpdate: (d) => _touch(d.localPosition, g),
            onHorizontalDragEnd: (_) => _leave(),
            child: graph,
          );
        }
        return Semantics(label: widget.semanticLabel, image: widget.semanticLabel != null, child: graph);
      },
    );
  }
}

class _Grid {
  const _Grid(this.weeks, this.tile, this.pitch, this.left, this.top);
  final int weeks;
  final double tile, pitch, left, top;
}

class _DayPainter extends CustomPainter {
  _DayPainter(this.s, this.g, this.empty, this.words) : super(repaint: s.clock);
  final _DayGraphState s;
  final _Grid g;
  final Color empty;
  final TextStyle words;

  Color _color(_Look l, int back) {
    final v = _DayGraphState._valueOf(l, back);
    if (v <= 0 || l.most <= 0) return empty;
    if (l.colorOf case final of?) return of(_DayGraphState._back(l.until, back), v);
    // Four steps, as nobody can tell more of them apart.
    final level = (v / l.most * 4).ceil().clamp(1, 4) / 4;
    return Color.lerp(empty.withValues(alpha: 1), l.color, level)!.withValues(alpha: lerp(.45, 1, level) * l.color.a);
  }

  @override
  void paint(Canvas c, Size size) {
    final still = s.clock.reduceMotion, age = still ? 99.0 : s.clock.now - s._since, press = s._press.x, near = <(double, Rect, Color)>[];
    void tile(Rect r, Color color) => c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(r.shortestSide * .28)), Paint()..color = color);

    for (var x = 0; x < g.weeks; x++) {
      for (var y = 0; y < 7; y++) {
        final back = s._daysBack(x, y, g.weeks);
        if (back < 0) continue;
        final t = unit((age - (x + y * .7) * _DayGraphState._step * m.min(1, 24 / g.weeks)) / _DayGraphState._turn);
        final at = Offset(g.left + x * g.pitch + g.tile / 2, g.top + y * g.pitch + g.tile / 2);
        final double wide, tall;
        final Color color;
        if (s._before case final before?) {
          wide = m.cos(t * m.pi).abs();
          tall = 1;
          color = _color(t < .5 ? before : s._now, back);
        } else {
          final u = t - 1;
          wide = tall = m.max(0, 1 + 2.4 * u * u * u + 1.4 * u * u);
          color = _color(s._now, back);
        }
        if (wide <= 0) continue;
        final far = (at - s._finger).distance / g.pitch, swell = press <= 0 ? 0.0 : press * .8 * m.exp(-far * far / 2.2);
        final r = Rect.fromCenter(center: at, width: g.tile * wide * (1 + swell), height: g.tile * tall * (1 + swell));
        if (swell > .05) {
          near.add((swell, r, color.a < 1 ? Color.alphaBlend(color, const Color(0xFFFFFFFF)) : color));
        } else {
          tile(r, color);
        }
      }
    }
    near.sort((a, b) => a.$1.compareTo(b.$1));
    for (final (_, r, color) in near) {
      tile(r, color);
    }
    if (s.widget.months.isNotEmpty) _months(c, size, unit(age * 2));
  }

  void _months(Canvas c, Size size, double show) {
    var free = -1.0;
    int? was;
    for (var x = 0; x < g.weeks; x++) {
      final month = _DayGraphState._back(s._now.until, m.max(0, s._daysBack(x, 0, g.weeks))).month;
      final begins = was != null && month != was, left = g.left + x * g.pitch;
      was = month;
      if (!begins || left < free || month > s.widget.months.length) continue;
      final t = TextPainter(
        text: TextSpan(
          text: s.widget.months[month - 1],
          style: words.copyWith(color: words.color!.withValues(alpha: words.color!.a * show)),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      if (left + t.width <= size.width) t.paint(c, Offset(left, 0));
      free = left + t.width + 8;
      t.dispose();
    }
  }

  @override
  bool shouldRepaint(_DayPainter old) => true;
}
