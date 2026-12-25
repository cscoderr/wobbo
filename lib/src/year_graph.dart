import 'dart:math' as m;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'drawing.dart';
import 'motion.dart';
import 'sticker.dart';

/// Twelve small months, and one of them large. Tap a month, and its days fly up
/// to become the large one.
///
/// With a [sticker], the days that were kept uncover it, tile by tile: a full
/// month shows all of it.
///
/// It fills the space it is given. In a list or a column it picks its own height.
///
/// ```dart
/// YearGraph(values: days, sticker: 'fox')                       // the last one is today
/// YearGraph(values: valuesByDay(runs), sticker: 'fox')          // from {DateTime: kilometres}
/// ```
class YearGraph extends StatefulWidget {
  const YearGraph({
    super.key,
    required this.values,
    this.until,
    this.most,
    this.sticker,
    this.colors = seasons,
    this.emptyColor,
    this.startOfWeek = DateTime.monday,
    this.months = const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'],
    this.onMonth,
    this.onDay,
    this.onTapDay,
  });

  /// A colour for each month, January first.
  static const seasons = [
    Color(0xFF4C8DFF),
    Color(0xFF7B6CF6),
    Color(0xFFB45CF0),
    Color(0xFFF059B4),
    Color(0xFFF2557A),
    Color(0xFFFF7347),
    Color(0xFFFFA51F),
    Color(0xFFE0B400),
    Color(0xFF7DB82B),
    Color(0xFF22B573),
    Color(0xFF10AEB4),
    Color(0xFF2E9BEF),
  ];

  /// One for each day, the oldest first.
  final List<num> values;

  /// The day of the last value. By default today.
  final DateTime? until;

  /// The value of a full day. By default the highest of [values].
  final num? most;

  /// The name of the sticker that the days uncover.
  final String? sticker;

  /// Twelve of them, January first, or fewer to go round. See [seasons].
  final List<Color> colors;
  final Color? emptyColor;

  /// [DateTime.monday] or [DateTime.sunday], say.
  final int startOfWeek;
  final List<String> months;

  /// Told the first day of the month that was picked.
  final ValueChanged<DateTime>? onMonth;

  /// Told which day is under the finger, and null when it leaves.
  final void Function(DateTime? day, num value)? onDay;

  /// Told the day that was tapped, and where its tile is on the screen, so that
  /// what opens can grow out of it.
  final void Function(DateTime day, num value, Rect tile)? onTapDay;

  @override
  State<YearGraph> createState() => _YearGraphState();
}

/// What the days are and look like, to turn from one to the next.
typedef _Look = ({YearGraph graph, num most, ui.Image? image, Rect drawn});

typedef _Fleet = ({int month, bool up, double since});

class _YearGraphState extends State<YearGraph> with SingleTickerProviderStateMixin, ClockMixin {
  static const _seconds = .42, _spread = .24;
  late final Spring _press = Spring(clock, 0, response: .28, damping: .65);
  final _fleets = <_Fleet>[];

  /// Which of the twelve is large: 11 is this month.
  int _at = 11, _change = 0;
  double _since = -9;
  Color Function(int month, int day)? _was;
  _Look? _old;
  Offset _finger = Offset.zero;
  int? _day;
  ui.Image? _image;
  Rect _drawn = Rect.zero;

  // Worked out once, as every frame asks for all of them, for every day.
  late DateTime _until;
  late List<DateTime> _months;
  late List<int> _lengths, _backs;
  void _count() {
    final d = widget.until ?? DateTime.now();
    _until = DateTime(d.year, d.month, d.day);
    _months = [for (var i = 0; i < 12; i++) DateTime(_until.year, _until.month - 11 + i)];
    _lengths = [for (final f in _months) DateTime(f.year, f.month + 1, 0).day];
    _backs = [for (final f in _months) _between(f, _until)];
  }

  DateTime _month(int i) => _months[i];
  int _length(int i) => _lengths[i];
  int _lead(int i) => (_month(i).weekday - widget.startOfWeek + 7) % 7;
  int _weeks(int i) => ((_lead(i) + _length(i)) / 7).ceil();
  static int _between(DateTime a, DateTime b) => DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

  /// Null for a day that is still to come.
  num? _value(int i, int day, [_Look? look]) {
    final back = _backs[i] - day + 1, values = (look?.graph ?? widget).values;
    if (back < 0) return null;
    return back >= values.length ? 0 : values[values.length - 1 - back];
  }

  _Look get _now => (graph: widget, most: _most, image: _image, drawn: _drawn);

  late num _most = _full();
  num _full() => widget.most ?? widget.values.fold<num>(0, (a, b) => m.max(a, b));
  double _share(int i, int day, [_Look? look]) {
    final most = look?.most ?? _most;
    return most <= 0 ? 0 : unit((_value(i, day, look) ?? 0) / most);
  }

  Color _hue(int i, [_Look? look]) {
    final colors = (look?.graph ?? widget).colors;
    return colors[(_month(i).month - 1) % colors.length];
  }

  Color _empty = const Color(0x1A111113);
  Color _dot(int i, int day) {
    if (_value(i, day) == null) return _empty.withValues(alpha: _empty.a * .45);
    final s = _share(i, day);
    return s <= 0 ? _empty : _hue(i).withValues(alpha: lerp(.35, 1, s));
  }

  @override
  void initState() {
    super.initState();
    _count();
    Stickers.changes.addListener(_stickers);
    if (widget.sticker != null && !Stickers.ready) Stickers.load();
    _record();
    _fly(11, up: true);
  }

  @override
  void dispose() {
    Stickers.changes.removeListener(_stickers);
    _image?.dispose();
    _old?.image?.dispose();
    for (final t in _names) {
      t.dispose();
    }
    super.dispose();
  }

  void _stickers() => setState(_record);

  void _record({bool keep = false}) {
    if (!keep) _image?.dispose();
    _image = null;
    final d = widget.sticker == null ? null : Stickers.find(widget.sticker!);
    assert(d != null || widget.sticker == null || !Stickers.ready, 'There is no sticker called "${widget.sticker}".');
    if (d == null) return;
    // An image, as up to 62 tiles show their part of it in every frame.
    final r = ui.PictureRecorder(), k = _side / d.bounds.longestSide;
    d.paint(
      Canvas(r)
        ..scale(k)
        ..translate(-d.bounds.left, -d.bounds.top),
      mood: Mood.happy,
    );
    final picture = r.endRecording();
    _image = picture.toImageSync((d.bounds.width * k).ceil(), (d.bounds.height * k).ceil());
    picture.dispose();
    _drawn = d.bounds;
  }

  static const _side = 1100.0;

  var _names = <TextPainter>[];
  (TextStyle, List<String>, int)? _namedFor;

  /// The names of the months, the picked one darker.
  List<TextPainter> _named(TextStyle words) {
    final now = (words, widget.months, _at);
    if (now == _namedFor) return _names;
    _namedFor = now;
    for (final t in _names) {
      t.dispose();
    }
    return _names = [
      for (var i = 0; i < 12; i++)
        TextPainter(
          text: TextSpan(
            text: widget.months[_month(i).month - 1],
            style: words.copyWith(color: words.color?.withValues(alpha: i == _at ? 1 : .5)),
          ),
          textDirection: TextDirection.ltr,
        )..layout(),
    ];
  }

  void _fly(int month, {required bool up}) {
    if (clock.reduceMotion) return;
    _fleets.removeWhere((f) => f.month == month);
    final fleet = (month: month, up: up, since: clock.now);
    _fleets.add(fleet);
    clock
      ..busy(_fleets, true)
      ..after(_seconds + _spread + .02, () {
        _fleets.remove(fleet);
        if (_fleets.isEmpty) clock.busy(_fleets, false);
      });
  }

  void _pick(int i) {
    if (i == _at) return;
    HapticFeedback.selectionClick();
    _fly(_at, up: false);
    _fly(i, up: true);
    setState(() => _at = i);
    widget.onMonth?.call(_month(i));
  }

  @override
  void didUpdateWidget(YearGraph old) {
    super.didUpdateWidget(old);
    _count();
    _namedFor = null;
    final days = old.values.length != widget.values.length || [for (var i = 0; i < old.values.length; i++) old.values[i] != widget.values[i]].contains(true);
    final colors = old.colors.length != widget.colors.length || [for (var i = 0; i < old.colors.length; i++) old.colors[i] != widget.colors[i]].contains(true);
    if (!days && !colors && old.sticker == widget.sticker) {
      _most = _full();
      return;
    }
    if (_old?.image case final p? when p != _image) p.dispose();
    _old = (graph: old, most: _most, image: _image, drawn: _drawn);
    _record(keep: true);
    _most = _full();
    final change = ++_change, was = _seen;
    _was = was;
    _since = clock.now;
    clock
      ..busy(this, true)
      ..after(.9, () {
        if (change != _change) return;
        _was = null;
        _old?.image?.dispose();
        _old = null;
        clock.busy(this, false);
      });
  }

  /// The colours of the small days as last painted, to change from.
  Color Function(int, int) get _seen {
    final now = {for (final e in _painted.entries) e.key: e.value};
    return (i, d) => now[(i, d)] ?? _empty;
  }

  final _painted = <(int, int), Color>{};

  int? _dayAt(Offset at, _Plan g) {
    if (!g.large.contains(at)) return null;
    final weeks = _weeks(_at),
        column = ((at.dx - g.large.left) / g.large.width * 7).floor().clamp(0, 6),
        row = ((at.dy - g.large.top) / g.large.height * weeks).floor().clamp(0, weeks - 1);
    final day = row * 7 + column - _lead(_at) + 1;
    return day < 1 || day > _length(_at) || _value(_at, day) == null ? null : day;
  }

  void _touch(Offset at, _Plan g) {
    _finger = at;
    final day = _dayAt(at, g);
    _press.to(day == null ? 0 : 1);
    if (day == _day) return;
    _day = day;
    if (day != null) HapticFeedback.selectionClick();
    final first = _month(_at);
    widget.onDay?.call(day == null ? null : DateTime(first.year, first.month, day), day == null ? 0 : _value(_at, day)!);
  }

  void _open(_Plan g) {
    final day = _day, first = _month(_at);
    _leave();
    if (day != null) {
      final tile = g.tile(_lead(_at) + day - 1, _weeks(_at)), box = context.findRenderObject()! as RenderBox;
      widget.onTapDay?.call(DateTime(first.year, first.month, day), _value(_at, day)!, MatrixUtils.transformRect(box.getTransformTo(null), tile));
    }
  }

  void _leave() {
    _press.to(0);
    if (_day == null) return;
    _day = null;
    widget.onDay?.call(null, 0);
  }

  @override
  Widget build(BuildContext context) {
    final ink = DefaultTextStyle.of(context).style;
    _empty = widget.emptyColor ?? (ink.color ?? const Color(0xFF111113)).withValues(alpha: .1);
    return LayoutBuilder(
      builder: (_, box) {
        // In a list or a column it takes the height that suits its width.
        final wide = box.hasBoundedWidth ? box.maxWidth : 360.0, g = _Plan(Size(wide, box.hasBoundedHeight ? box.maxHeight : wide * 1.6));
        return SizedBox.fromSize(
          size: g.size,
          child: Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (d) => _touch(d.localPosition, g),
                  onTapUp: (_) => _open(g),
                  onTapCancel: _leave,
                  onHorizontalDragStart: (d) => _touch(d.localPosition, g),
                  onHorizontalDragUpdate: (d) => _touch(d.localPosition, g),
                  onHorizontalDragEnd: (_) => _leave(),
                  child: CustomPaint(
                    painter: _YearPainter(this, g, ink.copyWith(fontSize: g.words, height: 1, fontWeight: FontWeight.w700)),
                  ),
                ),
              ),
              for (var i = 0; i < 12; i++)
                Positioned.fromRect(
                  rect: g.small(i).inflate(5),
                  child: Semantics(
                    button: true,
                    selected: i == _at,
                    label:
                        '${widget.months[_month(i).month - 1]} ${_month(i).year}, ${[for (var d = 1; d <= _length(i); d++)
                          if (_share(i, d) > 0) d].length} / ${_length(i)}',
                    excludeSemantics: true,
                    onTap: () => _pick(i),
                    child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => _pick(i)),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Where everything goes: the large month above, four by three small ones below.
class _Plan {
  _Plan(this.size);
  final Size size;

  late final double words = (size.width / 28).clamp(9, 16);
  late final double _between = size.width * .062, _wide = (size.width - _between * 3) / 4, _dot = _wide / 7;
  late final double _title = words + 7, _tall = _title + _dot * 6;
  late final double _apart = m.min(16, size.height * .02);
  late final Rect large = Rect.fromLTWH(0, 0, size.width, m.max(40, size.height - _tall * 3 - _apart * 2 - size.height * .035));

  Rect small(int i) => Rect.fromLTWH((i % 4) * (_wide + _between), size.height - _tall * 3 - _apart * 2 + (i ~/ 4) * (_tall + _apart), _wide, _tall);
  Rect dot(int month, int slot) {
    final s = small(month);
    return Rect.fromLTWH(s.left + (slot % 7) * _dot, s.top + _title + (slot ~/ 7) * _dot, _dot * .84, _dot * .84);
  }

  Rect tile(int slot, int weeks) {
    const gap = 5.0;
    final w = (large.width - gap * 6) / 7, h = (large.height - gap * (weeks - 1)) / weeks;
    return Rect.fromLTWH(large.left + (slot % 7) * (w + gap), large.top + (slot ~/ 7) * (h + gap), w, h);
  }
}

class _YearPainter extends CustomPainter {
  _YearPainter(this.s, this.g, this.words) : super(repaint: s.clock);
  final _YearGraphState s;
  final _Plan g;
  final TextStyle words;

  @override
  void paint(Canvas c, Size size) {
    final now = s.clock.now, turned = s._was == null || s.clock.reduceMotion ? 1.0 : smooth(unit((now - s._since) / .5)), paint = Paint(), names = s._named(words);
    for (var i = 0; i < 12; i++) {
      final on = i == s._at, box = g.small(i);
      names[i].paint(c, box.topLeft);
      final away = on || s._fleets.any((f) => f.month == i);
      for (var d = 1; d <= s._length(i); d++) {
        var color = away ? s._empty : s._dot(i, d);
        if (s._was case final was? when turned < 1) color = Color.lerp(was(i, d), color, turned)!;
        s._painted[(i, d)] = color;
        final r = g.dot(i, s._lead(i) + d - 1);
        c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(r.width * .3)), paint..color = color);
      }
    }
    for (final f in s._fleets.where((f) => !f.up)) {
      _fleet(c, f.month, f);
    }
    _fleet(c, s._at, s._fleets.where((f) => f.up && f.month == s._at).firstOrNull);
  }

  void _fleet(Canvas c, int month, _Fleet? f) {
    final weeks = s._weeks(month), lead = s._lead(month), from = g.small(month).center, press = s._press.x, near = <(double, int, Rect, Rect)>[];
    for (var d = 1; d <= s._length(month); d++) {
      final slot = lead + d - 1, to = g.tile(slot, weeks), dot = g.dot(month, slot);
      var k = 1.0;
      if (f != null) {
        final far = unit((to.center - from).distance / g.size.height), t = unit((s.clock.now - f.since - far * _YearGraphState._spread) / _YearGraphState._seconds);
        k = const Cubic(.42, .02, .16, 1).transform(t);
        if (!f.up) k = 1 - k;
      }
      if (k <= 0) continue;
      // Size trails position, so that they travel small.
      final big = k * k * lerp(k, 1, k);
      var r = Rect.fromCenter(center: Offset.lerp(dot.center, to.center, k)!, width: lerp(dot.width, to.width, big), height: lerp(dot.height, to.height, big));
      if (f == null && press > 0) {
        final away = (to.center - s._finger).distance / to.width, swell = press * .26 * m.exp(-away * away / 1.1);
        if (swell > .01) {
          r = Rect.fromCenter(center: r.center, width: r.width * (1 + swell), height: r.height * (1 + swell));
          near.add((swell, d, r, to));
          continue;
        }
      }
      if (s._old case final old? when f == null && !s.clock.reduceMotion) {
        final t = unit((s.clock.now - s._since - (slot % 7 + slot ~/ 7) * .03) / .5), wide = _turn(t);
        if (wide > .01) _tile(c, month, d, Rect.fromCenter(center: r.center, width: r.width * wide, height: r.height), to, 1, t < .5 ? old : null);
        continue;
      }
      _tile(c, month, d, r, to, big);
    }
    near.sort((a, b) => a.$1.compareTo(b.$1));
    for (final (_, d, r, to) in near) {
      _tile(c, month, d, r, to, 1);
    }
  }

  /// How wide a tile looks while it turns over.
  static double _turn(double t) => m.cos(t * m.pi).abs();

  void _tile(Canvas c, int month, int day, Rect r, Rect home, double big, [_Look? before]) {
    final look = before ?? s._now, drawn = look.drawn;
    final shape = RRect.fromRectAndRadius(r, Radius.circular(m.min(r.width * .3, lerp(2, 13, big)))), share = s._share(month, day, look), art = look.image;
    if (share <= 0 || art == null) {
      final empty = s._value(month, day) == null ? s._empty.withValues(alpha: s._empty.a * .45) : s._empty;
      c.drawRRect(shape, Paint()..color = share <= 0 ? empty : s._hue(month, look).withValues(alpha: lerp(.35, 1, share)));
      return;
    }
    final color = s._hue(month, look), show = ramp(big, .02, .3), checker = (day + s._lead(month)).isEven ? .0 : .07;
    c.drawRRect(shape, Paint()..color = Color.lerp(color, Colors.white, checker)!.withValues(alpha: lerp(.35, 1, share)));
    if (show <= 0) return;
    // Every tile shows the part of the picture that is behind its place.
    final room = g.large.deflate(g.large.shortestSide * .05), k = m.min(room.width / drawn.width, room.height / drawn.height);
    final all = Rect.fromCenter(center: room.center, width: drawn.width * k, height: drawn.height * k), part = all.intersect(home);
    if (part.width <= 0 || part.height <= 0) return;
    final wide = r.width / home.width, tall = r.height / home.height, dots = art.width / all.width;
    c
      ..save()
      ..clipRRect(shape)
      ..drawImageRect(
        art,
        Rect.fromLTWH((part.left - all.left) * dots, (part.top - all.top) * dots, part.width * dots, part.height * dots),
        Rect.fromLTWH(r.left + (part.left - home.left) * wide, r.top + (part.top - home.top) * tall, part.width * wide, part.height * tall),
        Paint()
          ..filterQuality = FilterQuality.low
          ..color = Color.fromRGBO(0, 0, 0, show * lerp(.4, 1, share)),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_YearPainter old) => true;
}
