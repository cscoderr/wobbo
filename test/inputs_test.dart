import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wobbo/wobbo.dart';

final _tank = Drawing(
  Art.parse(
    '@tank\ninput charge 0 100\npart level 150,300\n~level f ff0000 R 0,0 300 300 0\n?sad f 0000ff R 0,0 40 40 0\n?happy f 00ff00 R 0,0 40 40 0\n'
    'tie charge level tall 0 100\nwhen charge < 20 sad\nwhen charge >= 100 happy\non tap laugh\nstate laugh then calm 1\n',
  ).single,
);

void main() {
  Widget app(Widget w, {bool calm = false}) => MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: calm),
      child: Center(
        child: RepaintBoundary(key: const ValueKey('shot'), child: w),
      ),
    ),
  );

  Widget tank(StickerController c, {Map<String, num> inputs = const {}, String? mood, ValueChanged<String>? onState}) =>
      Sticker.drawing(_tank, size: 100, border: 0, blinks: false, controller: c, inputs: inputs, mood: mood, onState: onState);

  /// How many of the 100 rows are red, down the middle.
  Future<int> red(WidgetTester t) async {
    final box = t.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')));
    final data = (await t.runAsync(() async => (await box.toImage()).toByteData(format: ui.ImageByteFormat.rawRgba)))!;
    return [for (var y = 0; y < 100; y++) data.getUint8((y * 100 + 50) * 4 + 3)].where((a) => a > 127).length;
  }

  Future<void> run(WidgetTester t, double s) async {
    for (var i = 0; i < s * 60; i++) {
      await t.pump(const Duration(microseconds: 16667));
    }
  }

  testWidgets('starts where the app says, follows on a spring, and rests', (t) async {
    final c = StickerController();
    await t.pumpWidget(app(tank(c, inputs: {'charge': 50})));
    expect(await red(t), closeTo(50, 1));
    c.set('charge', 90);
    await run(t, .1);
    final midway = await red(t);
    expect(midway, inExclusiveRange(51, 89));
    await run(t, 3);
    expect(await red(t), closeTo(90, 1));
    expect(SchedulerBinding.instance.hasScheduledFrame, false);
    c.set('charge', 500);
    await run(t, 3);
    expect(await red(t), 100);
    expect(c.value('charge'), 100);
  });

  testWidgets('goes to the state its number calls for, and comes back to it', (t) async {
    final c = StickerController(), told = <String>[];
    var charge = 50;
    late StateSetter set;
    var builds = 0;
    await t.pumpWidget(
      app(
        StatefulBuilder(
          builder: (_, s) {
            set = s;
            builds++;
            return tank(c, inputs: {'charge': charge}, onState: (to) => set(() => told.add(to)));
          },
        ),
      ),
    );
    expect(c.state, 'calm');
    set(() => charge = 10);
    await run(t, .5);
    expect(c.state, 'sad');
    expect(told, ['sad']);
    expect(builds, 3);
    await t.tap(find.byType(Sticker));
    expect(c.state, 'laugh');
    await run(t, 1.5);
    expect(c.state, 'sad', reason: 'its "then calm" means back to rest');
    set(() => charge = 100);
    await run(t, .5);
    expect(c.state, 'happy');
    set(() => charge = 60);
    await run(t, .5);
    expect(c.state, 'calm');
  });

  testWidgets('is in the right state at once, and a mood of your own wins', (t) async {
    final c = StickerController();
    await t.pumpWidget(app(tank(c, inputs: {'charge': 5})));
    expect(c.state, 'sad');
    await t.pumpWidget(app(tank(c, inputs: {'charge': 5}, mood: 'happy')));
    expect(c.state, 'happy');
    await t.pumpWidget(app(tank(c, inputs: {'charge': 5})));
    expect(c.state, 'sad');
  });

  testWidgets('still shows its number under Reduce Motion', (t) async {
    final c = StickerController();
    await t.pumpWidget(app(tank(c, inputs: {'charge': 25}), calm: true));
    expect(await red(t), closeTo(25, 1));
    c.set('charge', 75);
    await run(t, 2);
    expect(await red(t), closeTo(75, 1));
  });

  testWidgets('a wrong name gets a suggestion, once', (t) async {
    final said = <String?>[], usual = debugPrint;
    debugPrint = (m, {wrapWidth}) => said.add(m);
    try {
      final c = StickerController();
      await t.pumpWidget(app(tank(c, inputs: {'chrage': 5})));
      c.set('chrage', 6);
      expect(said, ['Wobbo: "tank" has no input called "chrage". Did you mean "charge"?']);
      expect(c.value('chrage'), null);
    } finally {
      debugPrint = usual;
    }
  });

  testWidgets('the battery', (t) async {
    t.view
      ..physicalSize = const Size(1000, 260)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      app(
        ColoredBox(
          color: const Color(0xFFFFFFFF),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final v in [0, 12, 40, 75, 100]) Sticker('battery', size: 180, inputs: {'charge': v}, blinks: false),
            ],
          ),
        ),
      ),
    );
    await run(t, 1);
    expect(t.takeException(), null);
    final out = Platform.environment['SHOTS'];
    if (out == null) return;
    final box = t.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')));
    await t.runAsync(() async => File('$out/battery.png').writeAsBytesSync((await (await box.toImage()).toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List()));
  });
}
