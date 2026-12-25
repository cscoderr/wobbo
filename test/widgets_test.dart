import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wobbo/wobbo.dart';

Widget app(Widget w, {bool calm = false}) => MaterialApp(
  debugShowCheckedModeBanner: false,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: calm),
    child: LookAtPointer(child: child!),
  ),
  home: Scaffold(
    backgroundColor: Colors.white,
    body: RepaintBoundary(
      key: const ValueKey('shot'),
      child: ColoredBox(
        color: Colors.white,
        child: Center(child: w),
      ),
    ),
  ),
);

extension on WidgetTester {
  Future<void> run(double s) async {
    for (var i = 0; i < s * 60; i++) {
      await pump(const Duration(microseconds: 16667));
    }
  }

  /// With SHOTS set, keeps a picture to look at.
  Future<void> shot(String name) async {
    final out = Platform.environment['SHOTS'];
    if (out == null) return;
    final r = binding.renderViews.first;
    await runAsync(() async {
      final image = await (r.debugLayer! as OffsetLayer).toImage(Offset.zero & r.size * view.devicePixelRatio);
      File('$out/$name.png').writeAsBytesSync((await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    });
  }
}

void phone(WidgetTester t) {
  t.view
    ..physicalSize = const Size(402 * 2, 874 * 2)
    ..devicePixelRatio = 2
    ..viewPadding = const FakeViewPadding(top: 62 * 2, bottom: 34 * 2)
    ..padding = const FakeViewPadding(top: 62 * 2, bottom: 34 * 2);
  addTearDown(t.view.reset);
}

void main() {
  group('Sticker', () {
    testWidgets('does what its drawing says on a tap and after a while, and rests again', (t) async {
      final d = Drawing(Art.parse('@box\nf 00aa00 R 0,0 300 300 0\nf ff0000 R 0,0 300 60 0\nstate calm then calm 2 do flip\non tap do spin').single);
      for (final calm in [false, true]) {
        final seen = <String>[];
        await t.pumpWidget(
          app(
            Sticker.drawing(d, key: ValueKey(calm), onState: seen.add),
            calm: calm,
          ),
        );
        await t.run(.2);
        final life = t.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')));
        Future<List<int>> look() async => (await t.runAsync(() async => (await (await life.toImage()).toByteData())!.buffer.asUint8List().toList()))!;
        final rest = await look();
        await t.tap(find.byType(Sticker));
        await t.run(.15);
        expect(listEquals(await look(), rest), calm, reason: 'spinning, unless less motion is wanted');
        await t.run(2.1);
        expect(listEquals(await look(), rest), calm, reason: 'flipping by itself');
        expect(seen, isEmpty);
      }
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('each act moves it and lets it settle', (t) async {
      final c = StickerController();
      await t.pumpWidget(app(Sticker('dollar', controller: c, blinks: false)));
      for (final a in Act.values) {
        c.play(a);
        await t.pump();
        await t.run(.1);
        expect(t.binding.hasScheduledFrame, true, reason: a.name);
        await t.run(4);
        expect(t.binding.hasScheduledFrame, false, reason: '${a.name} comes to rest');
      }
    });

    testWidgets('takes its size from the drawing', (t) async {
      await t.pumpWidget(app(const Sticker('note', size: 120)));
      expect(t.getSize(find.byType(Sticker)), const Size(120, 62));
    });

    testWidgets('an unknown name says what to do', (t) async {
      await t.pumpWidget(app(const Sticker('unicorn')));
      expect(t.takeException().toString(), allOf(contains('"unicorn"'), contains('Stickers.load')));
    });

    testWidgets('sleeps between blinks', (t) async {
      await t.pumpWidget(app(const Sticker('lion')));
      await t.pumpAndSettle();
      expect(t.binding.hasScheduledFrame, false);
    });

    testWidgets('a blink repaints that sticker and nothing else', (t) async {
      final c = StickerController();
      var around = 0;
      await t.pumpWidget(
        app(
          CustomPaint(
            painter: _Count(() => around++),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Sticker('ada', controller: c),
                const Sticker('kofi'),
              ],
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      around = 0;
      c.blink();
      await t.run(.1);
      expect(around, 0);
    });

    testWidgets('a tap hops and calls back', (t) async {
      var taps = 0;
      final c = StickerController();
      await t.pumpWidget(app(Sticker('lion', size: 120, controller: c, onTap: () => taps++)));
      await t.tap(find.byType(Sticker));
      await t.run(.1);
      expect(taps, 1);
      expect(t.hasRunningAnimations, true);
      c
        ..cheer()
        ..shake();
      await t.run(3);
      await t.pumpWidget(const SizedBox());
      c.cheer();
    });

    testWidgets('Reduce Motion keeps it still', (t) async {
      await t.pumpWidget(app(Sticker('ada', onTap: () {}), calm: true));
      await t.pumpAndSettle();
      await t.tap(find.byType(Sticker));
      await t.pump();
      await t.pump(const Duration(milliseconds: 32));
      expect(t.hasRunningAnimations, false);
    });

    testWidgets('your own drawing works without registering', (t) async {
      final d = Drawing.parse('@dot 10 10\nf ff0000 E 5,5 5 5').single;
      await t.pumpWidget(app(Sticker.drawing(d, size: 40)));
      expect(t.getSize(find.byType(Sticker)), const Size(40, 40));
    });

    testWidgets('screen readers skip decoration and hear buttons', (t) async {
      final h = t.ensureSemantics();
      await t.pumpWidget(
        app(
          Column(
            children: [
              const Sticker('ada'),
              Sticker('kofi', onTap: () {}, semanticLabel: 'Kofi'),
            ],
          ),
        ),
      );
      expect(find.semantics.byLabel('ada'), findsNothing);
      expect(find.semantics.byLabel('Kofi'), findsOne);
      h.dispose();
    });
  });

  group('RollingMoney', () {
    test('writes amounts', () {
      expect(const RollingMoney(284500).text, r'$284,500');
      expect(const RollingMoney(1999, symbol: r'$', decimals: 2).text, r'$19.99');
      expect(const RollingMoney(5, symbol: '€', decimals: 2).text, '€0.05');
      expect(const RollingMoney(-1234567, symbol: '₦').text, '-₦1,234,567');
      expect(const RollingMoney(0, symbol: '').text, '0');
    });

    testWidgets('ends exactly as if it had always said so', (t) async {
      Future<Size> size(int v) async {
        await t.pumpWidget(app(RollingMoney(v, key: ValueKey(v))));
        return t.getSize(find.byType(RollingMoney));
      }

      final want = await size(1204);
      await t.pumpWidget(app(const RollingMoney(98)));
      await t.pumpWidget(app(const RollingMoney(1204)));
      await t.run(.1);
      expect(t.hasRunningAnimations, true);
      await t.pumpAndSettle();
      expect(t.getSize(find.byType(RollingMoney)).width, closeTo(want.width, .5));
      await t.pumpWidget(app(const RollingMoney(7)));
      await t.pumpAndSettle();
      final small = t.getSize(find.byType(RollingMoney)).width;
      expect(small, closeTo((await size(7)).width, .5));
      expect(small, lessThan(want.width));
    });

    testWidgets('is read out, unless hidden', (t) async {
      final h = t.ensureSemantics();
      await t.pumpWidget(app(const RollingMoney(4500)));
      expect(find.semantics.byLabel(r'$4,500'), findsOne);
      await t.pumpWidget(app(const RollingMoney(4500, hidden: true)));
      expect(find.semantics.byLabel(r'$4,500'), findsNothing);
      h.dispose();
    });

    testWidgets('looks right on the way', (t) async {
      phone(t);
      Widget all(int v, {bool hidden = false}) => app(
        Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 20,
          children: [
            RollingMoney(
              v,
              hidden: hidden,
              style: const TextStyle(fontSize: 54, fontWeight: FontWeight.w800),
            ),
            RollingMoney(-v, symbol: r'$', decimals: 2, style: const TextStyle(fontSize: 40)),
            SizedBox(width: 90, child: RollingMoney(v, style: const TextStyle(fontSize: 40))),
          ],
        ),
      );
      await t.pumpWidget(all(98500));
      await t.shot('money0');
      await t.pumpWidget(all(1204650));
      await t.run(.12);
      await t.shot('money1');
      await t.pumpAndSettle();
      await t.shot('money2');
      await t.pumpWidget(all(1204650, hidden: true));
      await t.pumpAndSettle();
      await t.shot('money3');
    });
  });

  group('FlipCard', () {
    testWidgets('tap, throw, controller and callback agree', (t) async {
      final c = FlipCardController(), told = <bool>[];
      await t.pumpWidget(
        app(
          FlipCard(
            controller: c,
            onFlip: told.add,
            front: Container(
              width: 300,
              height: 180,
              color: Colors.green,
              child: const Text('front', style: TextStyle(fontSize: 40)),
            ),
            back: Container(
              width: 300,
              height: 180,
              color: Colors.black,
              child: const Text('back', style: TextStyle(fontSize: 40, color: Colors.white)),
            ),
          ),
        ),
      );
      await t.tap(find.byType(FlipCard));
      await t.run(.2);
      await t.shot('flip');
      await t.pumpAndSettle();
      expect(c.showingBack, true);
      expect(told, [true]);
      await t.fling(find.byType(FlipCard), const Offset(-120, 0), 900);
      await t.pumpAndSettle();
      expect(c.showingBack, false);
      c.showBack();
      await t.pumpAndSettle();
      await t.drag(find.byType(FlipCard), const Offset(30, 0));
      await t.pumpAndSettle();
      expect(c.showingBack, true);
      expect(told, [true, false, true]);
    });
  });

  group('CoinJar', () {
    testWidgets('every coin lands once and a full jar says so', (t) async {
      var landed = 0, full = 0;
      Widget jar(int n) => app(CoinJar(coins: n, icon: 'plane', onCoinLanded: () => landed++, onFull: () => full++));
      await t.pumpWidget(jar(4));
      await t.pumpWidget(jar(10));
      await t.run(.45);
      await t.shot('jar1');
      await t.pumpAndSettle();
      expect(landed, 6);
      await t.pumpWidget(jar(99));
      await t.pumpAndSettle();
      expect((landed, full), (36, 1));
      await t.shot('jar2');
      await t.pumpWidget(jar(3));
      await t.pumpAndSettle();
      expect((landed, full), (36, 1));
    });

    testWidgets('Reduce Motion fills it at once', (t) async {
      await t.pumpWidget(app(const CoinJar(coins: 1), calm: true));
      await t.pumpWidget(app(const CoinJar(coins: 20), calm: true));
      await t.pump();
      expect(find.byType(CoinJar), findsOne);
      expect(t.takeException(), null);
    });
  });

  group('PeekingPassword', () {
    testWidgets('covers, peeps, is caught, shows, fails and opens', (t) async {
      phone(t);
      final c = TextEditingController();
      String? error;
      var open = false, sent = '';
      late StateSetter set;
      await t.pumpWidget(
        app(
          Padding(
            padding: const EdgeInsets.all(24),
            child: StatefulBuilder(
              builder: (_, s) {
                set = s;
                return PeekingPassword(controller: c, errorText: error, unlocked: open, onSubmitted: (v) => sent = v);
              },
            ),
          ),
        ),
      );
      await t.run(.8);
      await t.shot('lock0');
      await t.enterText(find.byType(TextField), 'jollof');
      await t.run(.6);
      await t.shot('lock1');
      await t.run(1.2);
      await t.shot('lock2');
      await t.enterText(find.byType(TextField), 'jollof2');
      await t.run(.5);
      await t.tap(find.byTooltip('Show password'));
      await t.run(.6);
      expect(t.widget<TextField>(find.byType(TextField)).obscureText, false);
      await t.shot('lock3');
      await t.tap(find.byTooltip('Hide password'));
      await t.testTextInput.receiveAction(TextInputAction.done);
      expect(sent, 'jollof2');
      set(() => error = 'That is not it');
      await t.run(.5);
      await t.shot('lock4');
      set(() {
        error = null;
        open = true;
      });
      await t.run(.5);
      await t.shot('lock5');
      await t.run(4);
    });

    testWidgets('makes and frees its own controller', (t) async {
      await t.pumpWidget(app(const PeekingPassword()));
      await t.enterText(find.byType(TextField), 'abc');
      await t.pumpWidget(app(const SizedBox()));
      expect(t.takeException(), null);
    });
  });

  group('LiquidBanner', () {
    for (final island in [true, false]) {
      testWidgets('comes, stays and leaves (${island ? 'island' : 'no island'})', (t) async {
        phone(t);
        if (!island) t.view.viewPadding = const FakeViewPadding(top: 40);
        debugDefaultTargetPlatformOverride = island ? TargetPlatform.iOS : TargetPlatform.android;
        await t.pumpWidget(app(const SizedBox()));
        final context = t.element(find.byType(Scaffold));
        var taps = 0;
        void show() => showLiquidBanner(context, LiquidBanner(title: 'Baba sent you ₦15,000', body: 'Spend it well', sticker: 'baba', time: 'Now', onTap: () => taps++));
        show();
        for (final (i, s) in const [.1, .1, .15, 1.0, 2.35, .1, .1, .1, .1].indexed) {
          await t.run(s);
          await t.shot('banner$i${island ? '' : 'n'}');
        }
        await t.run(2);
        expect(find.text('Spend it well'), findsNothing);
        show();
        await t.run(.5);
        show();
        await t.run(1);
        expect(find.text('Spend it well'), findsOne);
        await t.tap(find.text('Spend it well'));
        await t.run(2);
        expect((taps, find.text('Spend it well').evaluate().length), (1, 0));
        show();
        await t.run(1);
        await t.fling(find.text('Spend it well'), const Offset(0, -40), 800);
        await t.run(2);
        expect(find.text('Spend it well'), findsNothing);
        debugDefaultTargetPlatformOverride = null;
      });
    }
  });

  group('showBouncySheet', () {
    testWidgets('returns a value, and can be thrown or tapped away', (t) async {
      phone(t);
      await t.pumpWidget(app(const Text('page')));
      final context = t.element(find.text('page'));
      Future<int?> open() => showBouncySheet<int>(
        context,
        builder: (c) => SizedBox(
          height: 300,
          child: Center(
            child: TextButton(onPressed: () => Navigator.of(c).pop(7), child: const Text('seven')),
          ),
        ),
      );
      int? got;
      open().then((v) => got = v);
      await t.run(.12);
      await t.shot('sheet0');
      await t.run(.12);
      await t.shot('sheet1');
      await t.pumpAndSettle();
      await t.shot('sheet2');
      await t.tap(find.text('seven'));
      await t.pumpAndSettle();
      expect((got, find.text('seven').evaluate().length), (7, 0));
      open();
      await t.pumpAndSettle();
      await t.fling(find.text('seven'), const Offset(0, 160), 1500);
      await t.pumpAndSettle();
      expect(find.text('seven'), findsNothing);
      open();
      await t.pumpAndSettle();
      await t.drag(find.text('seven'), const Offset(0, 30));
      await t.pumpAndSettle();
      expect(find.text('seven'), findsOne);
      await t.tapAt(const Offset(200, 100));
      await t.pumpAndSettle();
      expect(find.text('seven'), findsNothing);
    });
  });

  testWidgets('Bouncy passes its tap on', (t) async {
    var taps = 0;
    await t.pumpWidget(app(Bouncy(onTap: () => taps++, child: const SizedBox(width: 80, height: 50))));
    await t.tap(find.byType(Bouncy));
    await t.pumpAndSettle();
    expect(taps, 1);
  });

  group('States and moves', () {
    Drawing parse(String s) => Drawing.parse(s).single;
    final bot = parse(
      '@bot\nstart asleep\npart arm 10,10\nmove wave 1 arm turn 0 40\nstate awake eyes 1 play wave then asleep 2\non tap asleep awake\non poke angry\nf ff0000 E 60,60 40 40\n~arm f 00ff00 E 10,10 9 9\neye 60,60 9,9 0 5',
    );

    testWidgets('starts where the drawing says, answers a tap, and goes back by itself', (t) async {
      final hand = StickerController(), seen = <String>[];
      await t.pumpWidget(app(Sticker.drawing(bot, controller: hand, onState: seen.add)));
      expect(hand.state, 'asleep');
      await t.tap(find.byType(Sticker));
      await t.run(1);
      expect(hand.state, 'awake');
      expect(t.binding.hasScheduledFrame, true, reason: 'the arm waves');
      await t.run(2);
      expect(hand.state, 'asleep');
      hand.fire('nobody listens');
      expect(hand.state, 'asleep');
      hand.fire('poke');
      hand.go(Mood.wink);
      expect(seen, ['awake', 'asleep', 'angry', 'wink']);
    });

    testWidgets('sleeps again once the waving stops', (t) async {
      await t.pumpWidget(app(Sticker.drawing(bot, blinks: false)));
      await t.tap(find.byType(Sticker));
      await t.run(4);
      expect(t.binding.hasScheduledFrame, false);
    });

    for (final (why, calm, moves) in [('Reduce Motion', true, true), ('moves: false', false, false)]) {
      testWidgets('nothing waves with $why', (t) async {
        await t.pumpWidget(
          app(
            Sticker.drawing(bot, mood: 'awake', blinks: false, moves: moves),
            calm: calm,
          ),
        );
        await t.run(1);
        expect(t.binding.hasScheduledFrame, false);
      });
    }

    testWidgets('a new mood goes to that state', (t) async {
      final hand = StickerController();
      await t.pumpWidget(app(Sticker('padlock', controller: hand)));
      expect(hand.state, 'calm');
      var told = 0;
      await t.pumpWidget(app(Sticker('padlock', controller: hand, mood: Mood.asleep, onState: (_) => told++)));
      expect((hand.state, told), ('asleep', 0));
    });
  });

  group('Reveal', () {
    Widget w(bool show, VoidCallback tap, {bool calm = false}) => app(
      SizedBox(
        width: 300,
        height: 200,
        child: Reveal(
          show: show,
          from: Alignment.bottomRight,
          child: GestureDetector(
            onTap: tap,
            child: const ColoredBox(
              color: Colors.black,
              child: Center(child: Text('next')),
            ),
          ),
        ),
      ),
      calm: calm,
    );
    double seen(WidgetTester t) => t.widget<Opacity>(find.ancestor(of: find.text('next'), matching: find.byType(Opacity)).first).opacity;

    testWidgets('grows from its corner, closes again, and rests', (t) async {
      var taps = 0;
      await t.pumpWidget(w(true, () => taps++));
      await t.run(.15);
      final box = t.getRect(find.byType(Reveal));
      await t.tapAt(box.topLeft + const Offset(8, 8));
      expect(taps, 0, reason: 'the circle has not come that far');
      await t.tapAt(box.bottomRight - const Offset(8, 8));
      expect(taps, 1);
      await t.shot('reveal');
      await t.pumpAndSettle();
      await t.tapAt(box.topLeft + const Offset(8, 8));
      expect(taps, 2);
      await t.pumpWidget(w(false, () => taps++));
      await t.run(.1);
      await t.pumpWidget(w(true, () => taps++));
      await t.pumpAndSettle();
      expect(seen(t), 1, reason: 'it can turn round halfway');
      await t.pumpWidget(w(false, () => taps++));
      await t.pumpAndSettle();
      expect(seen(t), 0);
      await t.tapAt(box.center);
      expect(taps, 2);
      expect(t.binding.hasScheduledFrame, false);
    });

    testWidgets('fades with Reduce Motion', (t) async {
      await t.pumpWidget(w(true, () {}, calm: true));
      await t.run(.08);
      expect(seen(t), inExclusiveRange(0, 1));
      await t.pumpAndSettle();
      expect(seen(t), 1);
    });
  });

  group('Enter', () {
    double seen(WidgetTester t, String s) => t.widget<Opacity>(find.ancestor(of: find.text(s), matching: find.byType(Opacity)).first).opacity;

    testWidgets('brings children in one after another, then rests', (t) async {
      await t.pumpWidget(app(Column(children: Enter.all(const [Text('one'), Text('two'), Text('three')]))));
      expect(seen(t, 'one'), 0);
      await t.run(.12);
      expect(seen(t, 'one'), greaterThan(seen(t, 'two')));
      expect(seen(t, 'three'), 0);
      await t.pumpAndSettle();
      expect(seen(t, 'three'), 1);
      expect(t.binding.hasScheduledFrame, false);
    });

    testWidgets('goes out again, and cannot be tapped while it is out', (t) async {
      var taps = 0;
      Widget w(bool show) => app(
        Enter(
          show: show,
          child: TextButton(onPressed: () => taps++, child: const Text('go')),
        ),
      );
      await t.pumpWidget(w(true));
      await t.pumpAndSettle();
      await t.tap(find.text('go'));
      await t.pumpWidget(w(false));
      await t.pumpAndSettle();
      expect(seen(t, 'go'), 0);
      await t.tap(find.text('go'), warnIfMissed: false);
      expect(taps, 1);
    });

    testWidgets('only fades with Reduce Motion', (t) async {
      await t.pumpWidget(app(const Enter(child: Text('hi')), calm: true));
      final at = t.getTopLeft(find.text('hi'));
      await t.pumpAndSettle();
      expect(t.getTopLeft(find.text('hi')), at);
    });
  });

  group('Recap', () {
    const pages = [
      RecapPage(Color(0xFFFF7A3D), title: 'You ran', number: 312.5, suffix: ' km', sticker: 'baller', caption: 'That is a lot of socks', rain: 'sun'),
      RecapPage(
        Color(0xFF7A4BEB),
        title: 'Your people',
        caption: 'Mei made you laugh the most',
        bars: [
          RecapBar('Finn', 38, sticker: 'finn'),
          RecapBar('Mei', 64, sticker: 'mei'),
          RecapBar('Sofia', 12, sticker: 'sofia'),
        ],
      ),
      RecapPage(Color(0xFFFFE08A), title: 'You saved', number: 38000, prefix: '\$', sticker: 'penguin', caption: 'Drinks are on you'),
    ];
    Future<List<int>> open(WidgetTester t, {bool calm = false}) async {
      phone(t);
      final seen = <int>[];
      await t.pumpWidget(
        app(
          Builder(
            builder: (c) => TextButton(
              onPressed: () => showRecap(c, pages: pages, onPage: seen.add),
              child: const Text('Open'),
            ),
          ),
          calm: calm,
        ),
      );
      await t.tap(find.text('Open'));
      await t.run(.2);
      await t.shot('recap-open');
      return seen;
    }

    testWidgets('tells its pages, back and forth, and closes at the end', (t) async {
      final seen = await open(t);
      await t.run(1.4);
      await t.shot('recap-1');
      expect(find.text('You ran'), findsOneWidget);
      expect(t.widget<RollingMoney>(find.byType(RollingMoney)).text, '312.5');
      await t.tapAt(const Offset(300, 500));
      await t.run(.15);
      await t.shot('recap-wipe');
      await t.run(1.6);
      await t.shot('recap-2');
      expect(find.text('Your people'), findsOneWidget);
      await t.tapAt(const Offset(30, 500));
      await t.run(1);
      expect(find.text('You ran'), findsOneWidget);
      await t.tapAt(const Offset(300, 500));
      await t.run(.3);
      await t.tapAt(const Offset(300, 500));
      await t.run(1.6);
      await t.shot('recap-3');
      expect(find.text('You saved'), findsOneWidget);
      expect(seen, [0, 1, 0, 1, 2]);
      await t.tap(find.text('Done'));
      await t.run(1);
      expect(find.byType(Recap), findsNothing);
      expect(find.text('Open'), findsOneWidget);
    });

    testWidgets('a small pull comes back, a long one closes it', (t) async {
      await open(t);
      await t.run(1);
      await t.timedDragFrom(const Offset(200, 300), const Offset(0, 90), const Duration(milliseconds: 600));
      await t.run(1);
      expect(find.byType(Recap), findsOneWidget);
      await t.timedDragFrom(const Offset(200, 300), const Offset(0, 320), const Duration(milliseconds: 400));
      await t.run(1);
      expect(find.byType(Recap), findsNothing);
    });

    testWidgets('fits a small phone with big letters, and rests under Reduce Motion', (t) async {
      final seen = await open(t, calm: true);
      t.view
        ..physicalSize = const Size(320, 480)
        ..devicePixelRatio = 1
        ..viewPadding = const FakeViewPadding(top: 20)
        ..padding = const FakeViewPadding(top: 20);
      t.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      for (var i = 0; i < 2; i++) {
        await t.run(4);
        await t.shot('recap-small-$i');
        expect(t.takeException(), null);
        await t.tapAt(const Offset(280, 300));
      }
      await t.run(4);
      await t.shot('recap-small-2');
      expect(t.takeException(), null);
      expect(seen, [0, 1, 2]);
    });
  });

  testWidgets('Bouncy says what it is, whether it is chosen, and when it is off', (t) async {
    final sem = t.ensureSemantics();
    var taps = 0;
    Widget row(VoidCallback? onTap) => MaterialApp(
      home: Center(
        child: Bouncy(semanticLabel: 'Blue', selected: true, onTap: onTap, child: const Text('inside')),
      ),
    );
    await t.pumpWidget(row(() => taps++));
    expect(find.bySemanticsLabel('inside'), findsNothing);
    t.semantics.tap(find.semantics.byLabel('Blue'));
    await t.tap(find.bySemanticsLabel('Blue'));
    expect(taps, 2);
    expect(
      t.getSemantics(find.bySemanticsLabel('Blue')),
      isSemantics(label: 'Blue', isButton: true, hasEnabledState: true, isEnabled: true, hasSelectedState: true, isSelected: true),
    );
    await t.pumpWidget(row(null));
    await t.tap(find.bySemanticsLabel('Blue'), warnIfMissed: false);
    expect(taps, 2);
    expect(t.getSemantics(find.bySemanticsLabel('Blue')), isSemantics(label: 'Blue', isButton: true, hasEnabledState: true, isEnabled: false));
    await t.pump(const Duration(seconds: 1));
    sem.dispose();
  });
}

class _Count extends CustomPainter {
  _Count(this.f);
  final VoidCallback f;
  @override
  void paint(Canvas canvas, Size size) => f();
  @override
  bool shouldRepaint(_Count old) => false;
}
