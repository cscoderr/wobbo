import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wobbo/wobbo.dart';

void main() {
  final top = GlobalKey(), far = GlobalKey(), gone = GlobalKey(), sheet = GlobalKey();
  late List<int> seen;
  bool? finished;
  setUpAll(() {
    for (final f in Stickers.files) {
      Stickers.add(File('assets/$f.sticker').readAsStringSync());
    }
  });

  Future<void> run(WidgetTester t, [double s = 1.5]) async {
    for (var i = 0; i < s * 60; i++) {
      await t.pump(const Duration(microseconds: 16667));
    }
  }

  Future<void> shot(WidgetTester t, String name) async {
    final out = Platform.environment['SHOTS'];
    if (out == null) return;
    await t.runAsync(() async {
      final image = await (sheet.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
      File('$out/$name.png').writeAsBytesSync((await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    });
  }

  Future<void> open(
    WidgetTester t, {
    Size size = const Size(402, 874),
    bool calm = false,
    double letters = 1,
    bool inner = false,
    String guide = 'panda',
    TourPose pose = TourPose.stand,
    List<TourStep>? steps,
  }) async {
    t.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    seen = [];
    finished = null;
    steps ??= [
      const TourStep('Hello', body: 'Let me show you round.'),
      TourStep('The top', body: 'Everything starts here.', target: top),
      TourStep('Far below', body: 'You have to scroll for this one.', target: far),
      TourStep('Not here', target: gone, mood: Mood.laugh),
    ];
    final home = Builder(
      builder: (c) => Scaffold(
        backgroundColor: Colors.white,
        body: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.topLeft,
                child: FilledButton(
                  key: top,
                  onPressed: () async => finished = await showTour(c, guide: guide, pose: pose, steps: steps!, onStep: seen.add, useRootNavigator: !inner),
                  child: const Text('Open'),
                ),
              ),
              const SizedBox(height: 1400),
              Container(key: far, height: 90, margin: const EdgeInsets.all(20), color: Colors.orange),
              const SizedBox(height: 600),
            ],
          ),
        ),
      ),
    );
    await t.pumpWidget(
      RepaintBoundary(
        key: sheet,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: calm, textScaler: TextScaler.linear(letters)),
            child: child!,
          ),
          home: inner
              ? Center(
                  child: SizedBox(
                    width: 300,
                    height: 500,
                    child: Navigator(onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (_) => home)),
                  ),
                )
              : home,
        ),
      ),
    );
    await t.pump();
    await t.tap(find.text('Open'));
    await run(t);
  }

  Future<void> end(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  }

  testWidgets('walks from part to part, scrolling to what is far away', (t) async {
    await open(t);
    expect(find.text('Hello'), findsOneWidget);
    expect((find.text('Back').evaluate().length, find.text('Skip').evaluate().length), (0, 1));
    await shot(t, 'tour1');
    await t.tap(find.text('Next'));
    await run(t, .2);
    await shot(t, 'tour1_going');
    await run(t);
    expect(t.getTopLeft(find.text('The top')).dy, greaterThan(t.getBottomLeft(find.byKey(top)).dy));
    await shot(t, 'tour2');
    await t.tap(find.text('Next'));
    await run(t);
    final target = t.getRect(find.byKey(far)), card = t.getRect(find.widgetWithText(Material, 'Far below').last);
    expect(target.top >= 0 && target.bottom <= 874, true);
    expect(card.overlaps(target), false);
    await shot(t, 'tour3');
    await t.tap(find.text('Back'));
    await run(t);
    expect(find.text('The top'), findsOneWidget);
    await t.tapAt(t.getCenter(find.byKey(top)));
    await run(t);
    expect(find.text('Far below'), findsOneWidget, reason: 'a tap on the light goes on');
    await t.tapAt(const Offset(5, 5));
    await run(t, .5);
    expect(find.text('Far below'), findsOneWidget, reason: 'a tap in the dark does not');
    await t.tap(find.text('Next'));
    await run(t);
    expect(find.text('Not here'), findsOneWidget, reason: 'a part that is missing does not stop the tour');
    await t.tap(find.text('Done'));
    await run(t);
    expect((finished, find.text('Not here').evaluate().length), (true, 0));
    expect(seen, [0, 1, 2, 1, 2, 3]);
    await end(t);
  });

  testWidgets('can be skipped, and driven from the keyboard', (t) async {
    await open(t);
    await t.tap(find.text('Skip'));
    await run(t);
    expect(finished, false);
    await t.tap(find.text('Open'));
    await run(t);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await run(t);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await run(t);
    expect(find.text('Far below'), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await run(t);
    expect(find.text('The top'), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await run(t);
    expect((finished, find.text('The top').evaluate().length), (false, 0));
    await end(t);
  });

  testWidgets('follows its part when the window changes', (t) async {
    await open(t);
    await t.tap(find.text('Next'));
    await run(t);
    t.view.physicalSize = const Size(800, 500);
    await t.pump();
    await run(t);
    expect(t.takeException(), null);
    final card = t.getRect(find.widgetWithText(Material, 'The top').last);
    expect(const Rect.fromLTWH(0, 0, 800, 500).expandToInclude(card), const Rect.fromLTWH(0, 0, 800, 500));
    await end(t);
  });

  testWidgets('fits a small phone with big letters, and rests under Reduce Motion', (t) async {
    await open(t, size: const Size(320, 480), calm: true, letters: 2, pose: TourPose.peek);
    await t.tap(find.text('Next'));
    await run(t);
    await shot(t, 'tour_small');
    expect(t.takeException(), null);
    expect(find.text('The top'), findsOneWidget);
    await end(t);
  });

  testWidgets('goes quiet when nothing moves', (t) async {
    await open(t, guide: 'mei');
    await run(t, 3);
    var frames = 0;
    for (var i = 0; i < 60; i++) {
      if (t.binding.hasScheduledFrame) frames++;
      await t.pump(const Duration(microseconds: 16667));
    }
    expect(frames, lessThan(45), reason: 'only a blink now and then');
    await end(t);
  });

  testWidgets('peeks round the side nearest to its part, and changes sides', (t) async {
    final left = GlobalKey(), right = GlobalKey();
    late BuildContext page;
    t.view
      ..physicalSize = const Size(1000, 600)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      RepaintBoundary(
        key: sheet,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            backgroundColor: Colors.white,
            body: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(key: left, width: 180, color: Colors.amber),
                Builder(
                  builder: (c) {
                    page = c;
                    return const SizedBox();
                  },
                ),
                Container(key: right, width: 180, color: Colors.teal),
              ],
            ),
          ),
        ),
      ),
    );
    for (final guide in ['mei', 'ada', 'panda']) {
      showTour(
        page,
        guide: guide,
        steps: [
          TourStep('On the left', body: 'This one is over here.', target: left),
          TourStep('On the right', body: 'And this one over there.', target: right),
        ],
      ).ignore();
      await run(t, 2);
      Rect card(String title) => t.getRect(find.widgetWithText(Material, title).last);
      double head() => t.getCenter(find.byType(Sticker)).dx;
      expect(head(), lessThan(card('On the left').left));
      expect(head(), greaterThan(180), reason: 'it does not stand on the part');
      await shot(t, 'peek_${guide}_left');
      await t.tap(find.text('Next'));
      await run(t, .22);
      await shot(t, 'peek_${guide}_going');
      await run(t, 2);
      expect((head() > card('On the right').right, head() < 820), (true, true));
      await shot(t, 'peek_${guide}_right');
      await t.tap(find.text('Done'));
      await run(t);
    }
    expect(t.takeException(), null);
    await end(t);
  });

  test('knows the colour of a face', () {
    expect(Stickers.find('mei')!.skin, const Color(0xFFF2C19A));
    expect(Stickers.find('ada')!.skin, const Color(0xFF7A482C));
    expect(Stickers.find('plane')?.skin, null);
  });

  testWidgets('stays inside a navigator of its own when asked', (t) async {
    await open(t, size: const Size(800, 700), inner: true);
    final page = t.getRect(find.byType(Navigator).last), card = t.getRect(find.widgetWithText(Material, 'Hello').last);
    expect(page.expandToInclude(card), page);
    await end(t);
  });
}
