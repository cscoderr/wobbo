import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wobbo/src/slab.dart' show feetOf, inkOn;
import 'package:wobbo/wobbo.dart';

void main() {
  Future<void> show(WidgetTester t, Widget w, {bool calm = false, double width = 340, double text = 1}) => t.pumpWidget(
    MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: calm, textScaler: TextScaler.linear(text)),
        child: child!,
      ),
      home: Scaffold(
        backgroundColor: const Color(0xFFE9E5FF),
        body: Center(
          child: SizedBox(width: width, child: w),
        ),
      ),
    ),
  );
  Future<void> run(WidgetTester t, double s) async {
    for (var i = 0; i < s * 60; i++) {
      await t.pump(const Duration(microseconds: 16667));
    }
  }

  Future<void> shot(WidgetTester t, String name) async {
    final out = Platform.environment['SHOTS'];
    if (out == null) return;
    final r = t.binding.renderViews.first;
    await t.runAsync(() async {
      final image = await (r.debugLayer! as OffsetLayer).toImage(Offset.zero & r.size * t.view.devicePixelRatio);
      File('$out/$name.png').writeAsBytesSync((await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    });
  }

  Finder label(String s) => find.bySemanticsLabel(s);
  bool enabled(WidgetTester t, String s) => t.getSemantics(label(s)).flagsCollection.isEnabled == ui.Tristate.isTrue;

  for (final (name, button) in [
    ('StickerButton', StickerButton('Go', sticker: 'fox', onTap: () {})),
    ('ReachButton', ReachButton('Go', sticker: 'fox', onDone: () => fail('done'))),
    ('HoldButton', HoldButton('Go', sticker: 'fox', onRelease: (_) => fail('released'))),
    ('SlideButton', SlideButton('Go', sticker: 'fox', onDone: () => fail('done'))),
  ]) {
    testWidgets('$name can be taken away from under a finger', (t) async {
      await show(t, button);
      await run(t, .3);
      final g = await t.startGesture(t.getCenter(find.byWidget(button)));
      await run(t, .3);
      await show(t, const SizedBox());
      await g.moveBy(const Offset(9, 3));
      await g.moveBy(const Offset(90, 3));
      await g.up();
      await run(t, .3);
      expect(t.takeException(), null);
    });
  }

  testWidgets('a tap calls back once, a drag away does not, and it can be switched off', (t) async {
    final sem = t.ensureSemantics();
    var taps = 0;
    await show(t, StickerButton('Start', note: 'Free', sticker: 'whale', onTap: () => taps++));
    await t.tap(find.byType(StickerButton));
    await run(t, .1);
    await t.tap(find.byType(StickerButton));
    await run(t, 1);
    expect(taps, 2);
    final g = await t.startGesture(t.getCenter(find.byType(StickerButton)));
    await run(t, .1);
    await g.moveBy(const Offset(0, 300));
    await g.up();
    expect(taps, 2);
    expect(enabled(t, 'Start, Free'), true);
    await show(t, const StickerButton('Start', sticker: 'whale', onTap: null));
    await t.tap(find.byType(StickerButton));
    expect((taps, enabled(t, 'Start')), (2, false));
    expect(t.widget<Sticker>(find.byType(Sticker)).mood, Mood.asleep);
    sem.dispose();
  });

  for (final calm in [false, true]) {
    testWidgets('holding charges, letting go releases, sliding away does not${calm ? ', with less motion' : ''}', (t) async {
      final out = <double>[], charge = <double?>[];
      var taps = 0;
      await show(
        t,
        HoldButton('Launch', sticker: 'moon_rocket', seconds: 1, onRelease: out.add, onCharge: charge.add, onTap: () => taps++),
        calm: calm,
      );
      final at = t.getCenter(find.byType(HoldButton));
      await t.tapAt(at);
      expect(taps, 1);
      expect(out, isEmpty);
      await run(t, .5);
      var g = await t.startGesture(at);
      await run(t, .72);
      await g.up();
      expect(out.single, closeTo(.5, .08));
      expect(charge.last, null);
      expect(charge.whereType<double>().every((c) => c >= 0 && c <= 1), true);
      g = await t.startGesture(at);
      await run(t, 3);
      await g.up();
      expect(out.last, 1, reason: 'again at once, while the first one is still flying');
      await run(t, .3);
      g = await t.startGesture(at);
      await run(t, .6);
      await g.moveBy(const Offset(0, 200));
      await g.up();
      await run(t, 3);
      expect((out.length, taps), (2, 1));
      expect(t.takeException(), null);
    });
  }

  testWidgets('the hand has to get there: letting go snaps it back, and it counts once', (t) async {
    var done = 0;
    await show(t, ReachButton('Delete', sticker: 'ape', seconds: 1, onDone: () => done++));
    final at = t.getCenter(find.byType(ReachButton));
    for (final hold in [.05, .6]) {
      final g = await t.startGesture(at);
      await run(t, hold);
      await shot(t, 'reach_$hold');
      await g.up();
      await run(t, 1.5);
      expect(done, 0);
    }
    var g = await t.startGesture(at);
    await run(t, .5);
    await g.moveBy(const Offset(0, 200));
    await run(t, 1);
    expect(done, 0, reason: 'slid away');
    await g.up();
    await run(t, 1);
    g = await t.startGesture(at);
    await run(t, 1.1);
    expect(done, 1);
    for (var i = 0; i < 4; i++) {
      await run(t, .12);
      await shot(t, 'reach_done$i');
    }
    await run(t, 4);
    expect(done, 1, reason: 'still held');
    await g.up();
    await run(t, 1);
    g = await t.startGesture(at);
    await run(t, 1.3);
    await g.up();
    expect(done, 2);
    await run(t, 3);
  });

  for (final way in Crossing.values) {
    testWidgets('crosses with every tap, also when tapped again halfway: ${way.name}', (t) async {
      var taps = 0;
      await show(t, StickerButton('Send', sticker: 'rocket', crossing: way, onTap: () => taps++));
      double x() => t.getCenter(find.byType(Sticker)).dx;
      final start = x(), middle = t.getCenter(find.byType(StickerButton)).dx;
      await t.tap(find.byType(StickerButton));
      for (var i = 0; i < 6; i++) {
        await run(t, .08);
        await shot(t, 'cross_${way.name}$i');
      }
      await run(t, 1.5);
      expect(x() - middle, closeTo(middle - start, 12));
      await t.tap(find.byType(StickerButton));
      await run(t, .15);
      await t.tap(find.byType(StickerButton));
      await run(t, 2);
      expect(x() - middle, closeTo(middle - start, 12));
      expect(taps, 3);
    });
  }

  testWidgets('a held button does not scroll the page away', (t) async {
    final out = <double>[];
    await show(
      t,
      ListView(
        children: [
          const SizedBox(height: 200),
          HoldButton('Launch', sticker: 'moon_rocket', seconds: 1, onRelease: out.add),
          const SizedBox(height: 2000),
        ],
      ),
    );
    final g = await t.startGesture(t.getCenter(find.byType(HoldButton)));
    await run(t, .8);
    await g.moveBy(const Offset(0, -25));
    await run(t, .1);
    await g.up();
    expect(out, hasLength(1));
  });

  testWidgets('sliding all the way counts once, halfway goes back', (t) async {
    var done = 0;
    await show(t, SlideButton('Send', sticker: 'shiba', onDone: () => done++));
    final from = t.getTopLeft(find.byType(SlideButton)) + const Offset(36, 36);
    await t.timedDragFrom(from, const Offset(120, 0), const Duration(milliseconds: 600));
    await run(t, 1);
    expect(done, 0);
    await t.timedDragFrom(from, const Offset(320, 0), const Duration(milliseconds: 400));
    await run(t, .1);
    await t.timedDragFrom(from, const Offset(320, 0), const Duration(milliseconds: 400));
    expect(done, 1);
    await run(t, 3);
    await show(t, const SlideButton('Send', sticker: 'shiba', onDone: null));
    await t.timedDragFrom(from, const Offset(320, 0), const Duration(milliseconds: 400));
    await run(t, 1);
    expect(done, 1);
  });

  testWidgets('work shows how it went, takes no second tap, and may outlive the page', (t) async {
    final sem = t.ensureSemantics();
    var asked = 0;
    late Completer<bool> c;
    final w = WorkButton('Pay', done: 'Paid', failed: 'Try again', sticker: 'frog', onTap: () => (asked++, c = Completer<bool>()).$2.future);
    await show(t, w);
    for (final (ok, says) in [(true, 'Paid'), (false, 'Try again')]) {
      await t.tap(find.byType(WorkButton));
      await run(t, .8);
      await t.tap(find.byType(WorkButton));
      expect(label('Pay, working'), findsOneWidget);
      ok ? c.complete(true) : c.completeError('no network');
      await run(t, .8);
      expect(label(says), findsOneWidget);
      await run(t, 2);
      expect(label('Pay'), findsOneWidget);
    }
    expect(asked, 2);
    await t.tap(find.byType(WorkButton));
    await run(t, .2);
    await t.pumpWidget(const SizedBox());
    c.complete(true);
    await t.pump(const Duration(seconds: 3));
    expect(t.takeException(), null);
    sem.dispose();
  });

  testWidgets('switch and coin', (t) async {
    var on = false;
    final sides = <bool>[];
    await show(
      t,
      StatefulBuilder(
        builder: (_, set) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            StickerSwitch(label: 'Alerts', sticker: 'bear', value: on, onChanged: (v) => set(() => on = v)),
            const SizedBox(height: 80),
            StickerCoin(label: 'Toss', sticker: 'ape', back: const Text('5'), onFlip: sides.add),
          ],
        ),
      ),
    );
    Sticker bear() => t.widget(find.descendant(of: find.byType(StickerSwitch), matching: find.byType(Sticker)));
    expect(bear().mood, Mood.asleep);
    await t.tap(find.byType(StickerSwitch));
    await run(t, .5);
    expect((on, bear().mood), (true, Mood.happy));
    await t.tap(find.byType(StickerCoin));
    await run(t, 3);
    expect(sides, [false]);
    expect(find.text('5'), findsOneWidget);
    await t.tap(find.byType(StickerCoin));
    await run(t, 3);
    expect(sides, [false, true]);
    expect(find.text('5'), findsNothing);
  });

  Widget all(void Function(String) did) => Column(
    mainAxisSize: MainAxisSize.min,
    spacing: 70,
    children: [
      StickerButton('Get started with a rather long label', sticker: 'whale', color: const Color(0xFF2F7BFF), onTap: () => did('stand')),
      StickerButton('Go long', sticker: 'bull', stickerSize: 116, perch: Perch.top, color: const Color(0xFFD9434A), onTap: () => did('peep')),
      StickerButton('Lean', sticker: 'fox', perch: Perch.left, color: const Color(0xFF12A366), onTap: () => did('left')),
      StickerButton('Hang on', sticker: 'panda', perch: Perch.bottom, color: const Color(0xFFFFC91F), onTap: () => did('bottom')),
      const SizedBox(height: 10),
      StickerButton('Next', sticker: 'cat', crossing: Crossing.hop, color: const Color(0xFF111827), onTap: () => did('cross')),
      StickerButton('Send', sticker: 'rocket', crossing: Crossing.shoot, color: const Color(0xFF2B2550), onTap: () => did('shoot')),
      ReachButton('Hold to reach', sticker: 'ape', color: const Color(0xFFFF6FAE), onDone: () => did('reach')),
      HoldButton('Launch', note: 'Hold', sticker: 'moon_rocket', color: const Color(0xFF7A5BF0), onRelease: (_) => did('hold')),
      SlideButton('Slide to send', sticker: 'shiba', color: const Color(0xFFFF9838), onDone: () => did('slide')),
      WorkButton(
        'Confirm',
        done: 'Confirmed',
        failed: 'Try again',
        sticker: 'frog',
        color: const Color(0xFF231B4D),
        onTap: () async {
          did('work');
          return true;
        },
      ),
      StickerSwitch(label: 'Alerts', sticker: 'bear', value: true, color: const Color(0xFF2FB765), onChanged: (_) => did('switch')),
      StickerCoin(label: 'Toss', sticker: 'ape', back: const Text('5'), onFlip: (_) => did('coin')),
      const StickerButton('Sold out', sticker: 'bear', color: Color(0xFF2F7BFF), onTap: null),
    ],
  );
  const kinds = ['stand', 'peep', 'left', 'bottom', 'cross', 'shoot', 'reach', 'hold', 'slide', 'work', 'switch', 'coin'];

  testWidgets('a keyboard and a screen reader can use every one', (t) async {
    t.view
      ..physicalSize = const Size(400, 2300)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final did = <String>[];
    await show(t, all(did.add));
    await run(t, 1);
    await shot(t, 'buttons');
    for (final _ in kinds) {
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await run(t, .2);
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await run(t, .2);
    }
    expect(did, kinds);
    await shot(t, 'buttons_busy');
    await run(t, 3);
    did.clear();
    final sem = t.ensureSemantics();
    await t.pump();
    for (final s in [
      'Get started with a rather long label',
      'Go long',
      'Lean',
      'Hang on',
      'Next',
      'Send',
      'Hold to reach',
      'Launch, Hold',
      'Slide to send',
      'Confirm',
      'Alerts',
      'Toss',
    ]) {
      t.semantics.tap(find.semantics.byLabel(s));
      await run(t, .1);
    }
    expect(did, kinds);
    await run(t, 3);
    sem.dispose();
  });

  testWidgets('fits a small phone with large letters', (t) async {
    t.view
      ..physicalSize = const Size(320, 2300)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await show(t, all((_) {}), width: 280, text: 2);
    await run(t, 1);
    await shot(t, 'buttons_small');
    expect(t.takeException(), null);
  });

  testWidgets('goes quiet when nothing moves', (t) async {
    Stickers.add('@stone\nf 888888 R 60,60 180 240 40\n');
    await show(t, HoldButton('Launch', sticker: 'stone', seconds: 1, onRelease: (_) {}));
    final g = await t.startGesture(t.getCenter(find.byType(HoldButton)));
    await run(t, .6);
    await g.up();
    await run(t, 4);
    var quiet = false;
    // A blink may be passing just now.
    for (var i = 0; i < 60 && !quiet; i++) {
      await run(t, .02);
      quiet = !t.binding.hasScheduledFrame;
    }
    expect(quiet, true);
  });

  test('feet are where a drawing ends, and words can be read', () {
    Stickers.add('@floating\nf 888888 R 60,30 180 120 0\n@plank 200 100\nf 888888 R 0,0 200 100 0\n');
    expect(feetOf('floating'), closeTo(.5, .001));
    expect(feetOf('plank'), closeTo(.75, .001));
    expect(feetOf('nobody'), .92);
    for (final c in [...Colors.primaries, Colors.white, Colors.black]) {
      final ink = inkOn(c), l = [c.computeLuminance(), ink.computeLuminance()]..sort();
      expect((l[1] + .05) / (l[0] + .05), greaterThan(2.9), reason: '$c');
    }
  });
}
