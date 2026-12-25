import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wobbo/wobbo.dart';

void main() {
  final until = DateTime(2026, 12, 24);

  Future<void> run(WidgetTester t, double seconds) async {
    for (var i = 0; i < seconds * 60; i++) {
      await t.pump(const Duration(microseconds: 16667));
    }
  }

  Future<void> show(WidgetTester t, Widget child, {double width = 360, double? height, bool still = false}) => t.pumpWidget(
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: still),
        child: Material(
          child: Center(
            child: SizedBox(width: width, height: height, child: child),
          ),
        ),
      ),
    ),
  );

  test('dates of any kind become a value for each day', () {
    final days = {DateTime(2026, 12, 24, 23): 2, DateTime(2026, 12, 21, 8): 1, DateTime(2026, 12, 21, 20): 3, DateTime(2026, 12, 26): 9};
    expect(valuesByDay(days, until: until), [4, 0, 0, 2]);
    expect(valuesByDay({DateTime(2026, 12, 22): 1}, until: until), [1, 0, 0]);
    expect(valuesByDay({}, until: until), isEmpty);
    // Over the night the clocks change.
    expect(valuesByDay({DateTime(2026, 3, 28): 1, DateTime(2026, 3, 30): 1}, until: DateTime(2026, 3, 30)), [1, 0, 1]);
  });

  testWidgets('a year finds its own height in a list', (t) async {
    await t.pumpWidget(
      MaterialApp(
        home: Material(
          child: ListView(
            children: const [
              YearGraph(values: [1, 2, 3], sticker: 'fox'),
              Text('below'),
            ],
          ),
        ),
      ),
    );
    await run(t, 1);
    expect(t.getSize(find.byType(YearGraph)).height, closeTo(800 * 1.6, 1));
    expect(t.takeException(), null);
  });

  group('DayGraph', () {
    testWidgets('tells the day under the finger, and rests', (t) async {
      final told = <(DateTime?, num)>[];
      await show(t, DayGraph(values: [for (var i = 0; i < 40; i++) i % 5], until: until, weeks: 12, onDay: (d, v) => told.add((d, v))));
      await run(t, 3);
      expect(t.binding.hasScheduledFrame, false);
      final box = t.getRect(find.byType(DayGraph)), pitch = (box.width + 4) / 12;
      // The last column, fourth row: a Thursday, today.
      final g = await t.startGesture(Offset(box.right - pitch / 2, box.top + 22 + pitch * 3.4));
      await run(t, .3);
      expect(told.last, (until, 4));
      await g.moveBy(Offset(-pitch, 0));
      await run(t, .1);
      await g.moveBy(Offset(-pitch, 0));
      await run(t, .1);
      expect(told.last.$1!.weekday, DateTime.thursday);
      expect(told.last.$1!.isBefore(until), true);
      await g.up();
      await run(t, .3);
      expect(told.last, (null, 0));
    });

    testWidgets('a tap opens a day, a drag does not', (t) async {
      final opened = <(DateTime, num)>[], tiles = <Rect>[];
      await show(
        t,
        DayGraph(
          values: [for (var i = 0; i < 40; i++) i % 5],
          until: until,
          weeks: 12,
          onTapDay: (d, v, tile) {
            opened.add((d, v));
            tiles.add(tile);
          },
        ),
      );
      await run(t, 3);
      final box = t.getRect(find.byType(DayGraph)), pitch = (box.width + 4) / 12, today = Offset(box.right - pitch / 2, box.top + 22 + pitch * 3.4);
      await t.tapAt(today);
      expect(opened, [(until, 4)]);
      expect(tiles.single.contains(today), true);
      final slow = await t.startGesture(today);
      await run(t, .4);
      await slow.up();
      expect(opened.length, 2);
      await t.dragFrom(today, Offset(-pitch * 4, 0));
      expect(opened.length, 2);
      await run(t, .5);
    });

    testWidgets('the year opens a day too', (t) async {
      final opened = <(DateTime, num)>[], tiles = <Rect>[];
      await show(
        t,
        YearGraph(
          values: [for (var i = 0; i < 40; i++) i % 5],
          until: until,
          onTapDay: (d, v, tile) {
            opened.add((d, v));
            tiles.add(tile);
          },
        ),
        height: 600,
      );
      await run(t, 2);
      // December 2026 begins on a Tuesday, the second tile.
      final box = t.getRect(find.byType(YearGraph));
      await t.tapAt(box.topLeft + Offset(box.width * 1.5 / 7, 10));
      expect(opened.single.$1, DateTime(2026, 12));
      expect(tiles.single.contains(box.topLeft + Offset(box.width * 1.5 / 7, 10)), true);
      expect(opened.single.$2, (39 - 23) % 5);
      final slow = await t.startGesture(box.topLeft + Offset(box.width * 1.5 / 7, 10));
      await run(t, .4);
      await slow.up();
      expect(opened.length, 2);
      await t.tapAt(box.topLeft + Offset(box.width * .5 / 7, 10));
      expect(opened.length, 2);
      await run(t, .5);
    });

    testWidgets('changes halfway, and takes nothing, one or too many days', (t) async {
      for (final n in [0, 1, 900]) {
        await show(t, DayGraph(values: List.filled(n, 1), until: until, color: n == 1 ? Colors.red : Colors.blue));
        await run(t, .2);
      }
      await show(t, DayGraph(values: List.filled(9, 0), until: until), width: 60);
      await run(t, 1);
      expect(t.takeException(), null);
    });
  });

  group('YearGraph', () {
    testWidgets('picks a month, also halfway, and tells its days', (t) async {
      final months = <DateTime>[], days = <DateTime?>[];
      Widget graph(String who) => YearGraph(values: List.filled(300, 1), until: until, sticker: who, onMonth: months.add, onDay: (d, _) => days.add(d));
      await show(t, graph('fox'), height: 600);
      await run(t, .1);
      await t.tap(find.bySemanticsLabel('Oct 2026, 31 / 31'));
      await run(t, .1);
      await t.tap(find.bySemanticsLabel('Jan 2026, 0 / 31'));
      await run(t, .1);
      await show(t, graph('panda'), height: 600);
      await run(t, .1);
      await show(t, graph('fox'), height: 600);
      await run(t, 2);
      expect(months, [DateTime(2026, 10), DateTime(2026)]);
      final box = t.getTopLeft(find.byType(YearGraph));
      // January 2026 begins on a Thursday.
      await t.tapAt(box + const Offset(360 / 7 * 3.5, 10));
      expect(days, [DateTime(2026), null]);
      await t.tapAt(box + const Offset(10, 10));
      expect(days.length, 2);
      expect(t.takeException(), null);
    });

    testWidgets('days to come cannot be picked, and Reduce Motion flies nothing', (t) async {
      final days = <DateTime?>[];
      await show(t, YearGraph(values: const [1, 0, .5], until: until, onDay: (d, _) => days.add(d)), height: 500, still: true);
      await run(t, 1);
      final box = t.getRect(find.byType(YearGraph));
      await t.tapAt(box.topLeft + Offset(box.width / 7 * 6.5, box.height * .4));
      expect(days, isEmpty);
      await show(t, YearGraph(values: const [], until: until), width: 200, height: 200);
      await run(t, 1);
      expect(t.takeException(), null);
    });
  });

  testWidgets('every backdrop and layout of a recap fits, small and with large letters', (t) async {
    t.view
      ..physicalSize = const Size(320, 480)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final pages = [
      for (final l in RecapLayout.values)
        for (final (i, b) in RecapBack.values.indexed)
          RecapPage(
            Colors.primaries[i],
            back: b,
            layout: l,
            title: 'A title of some length',
            caption: 'And a line below it that is long too',
            number: i.isEven ? 1234567 : null,
            suffix: ' things',
            sticker: i < 4 ? 'fox' : null,
            bars: i == 4 ? const [RecapBar('Somebody long', 0, sticker: 'cat'), RecapBar('B', 12), RecapBar('C', 40000, sticker: 'dog')] : const [],
            child: i == 5 ? const Placeholder() : null,
          ),
    ];
    await t.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(size: Size(320, 480), textScaler: TextScaler.linear(2)),
          child: Recap(pages: pages, onDone: () {}),
        ),
      ),
    );
    for (var i = 0; i < pages.length; i++) {
      await run(t, .5);
      expect(t.takeException(), null, reason: '${pages[i].layout} ${pages[i].back}');
      if (i < pages.length - 1) await t.tapAt(const Offset(280, 240));
    }
    expect(find.text('Done'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
}
