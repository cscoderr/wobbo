import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wobbo/wobbo.dart';

Drawing draw(String s) => Drawing.parse(s).single;

/// A red head that follows, with a blue plumb line hanging from it.
final _puppet = draw(
  '@puppet\ncolor skin ff0000\ncolor dark skin -50\nchoice hat none cap\npart head 150,150\npart lace 150,150 on head\n'
  '~head f skin R 100,100 100 100 0\n~lace f 0000ff R 145,150 10 120 0\n?hat=cap ~head f 00ff00 R 100,60 100 40 0\n?wild f dark R 0,0 40 40 0\n'
  'follow head 40 0\nswing lace 30\nshow go wild .5 calm .5 wild .5\non cue show go\n',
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

  /// The colour at x, y on the drawing's own canvas.
  Future<Color Function(double, double)> look(WidgetTester t) async {
    final box = t.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')));
    final data = (await t.runAsync(() async => (await box.toImage()).toByteData(format: ui.ImageByteFormat.rawRgba)))!;
    final w = box.size.width.round();
    return (x, y) {
      final i = ((y * w / 300).floor() * w + (x * w / 300).floor()) * 4;
      return Color.fromARGB(data.getUint8(i + 3), data.getUint8(i), data.getUint8(i + 1), data.getUint8(i + 2));
    };
  }

  Future<void> run(WidgetTester t, double s) async {
    for (var i = 0; i < s * 60; i++) {
      await t.pump(const Duration(microseconds: 16667));
    }
  }

  const red = Color(0xFFFF0000), blue = Color(0xFF0000FF), green = Color(0xFF00FF00), none = Color(0x00000000), dark = Color(0xFF800000);
  Widget puppet({
    StickerController? c,
    ValueNotifier<Offset?>? at,
    Map<String, Color> colors = const {},
    Map<String, String> choices = const {},
    bool moves = true,
    ValueChanged<String>? onState,
  }) => Sticker.drawing(_puppet, size: 300, border: 0, blinks: false, controller: c, lookAt: at, colors: colors, choices: choices, moves: moves, onState: onState);

  testWidgets('a part follows the eyes, takes along what hangs from it, and rests', (t) async {
    final at = ValueNotifier<Offset?>(null);
    await t.pumpWidget(app(puppet(at: at)));
    await run(t, .2);
    var px = await look(t);
    expect([px(102, 120), px(198, 120), px(150, 260)], [red, red, blue]);
    at.value = const Offset(5000, 300);
    await run(t, .12);
    px = await look(t);
    // The end of the lace is still behind the head.
    final end = [
      for (var x = 100.0; x < 240; x++)
        if (px(x, 255) == blue) x,
    ];
    final top = [
      for (var x = 100.0; x < 240; x++)
        if (px(x, 205) == blue) x,
    ];
    expect(end.first, lessThan(top.first - 1));
    await run(t, 6);
    px = await look(t);
    expect([px(138, 120), px(142, 120), px(238, 120), px(190, 260)], [none, red, red, blue]);
    expect(SchedulerBinding.instance.hasScheduledFrame, false);
    at.value = null;
    await run(t, 6);
    expect((await look(t))(102, 120), red);
    expect(SchedulerBinding.instance.hasScheduledFrame, false);
  });

  testWidgets('nothing follows with less motion, or when it should not move', (t) async {
    final at = ValueNotifier<Offset?>(const Offset(5000, 300));
    for (final (calm, moves) in [(true, true), (false, false)]) {
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(
        app(
          puppet(at: at, moves: moves),
          calm: calm,
        ),
      );
      at.value = Offset(4000, calm ? 300 : 301);
      await run(t, 2);
      final px = await look(t);
      expect([px(102, 120), px(202, 120), px(150, 260)], [red, none, blue]);
      expect(SchedulerBinding.instance.hasScheduledFrame, false);
    }
  });

  testWidgets('a loose part swings when the whole thing hops', (t) async {
    final c = StickerController();
    final flag = draw('@flag\npart flag 100,150\nf ff0000 R 90,150 20 150 0\n~flag f 0000ff R 100,140 150 20 0\nswing flag 40\n');
    await t.pumpWidget(app(Sticker.drawing(flag, size: 300, border: 0, blinks: false, controller: c)));
    await run(t, .2);
    c.jump();
    var most = 0.0;
    for (var i = 0; i < 40; i++) {
      await run(t, 1 / 60);
      final px = await look(t);
      double middle(double x) {
        final ys = [
          for (var y = 20.0; y < 290; y++)
            if (px(x, y) == blue) y,
        ];
        return ys.isEmpty ? 0 : ys.reduce((a, b) => a + b) / ys.length;
      }

      most = [most, (middle(220) - middle(120)).abs()].reduce((a, b) => a > b ? a : b);
    }
    expect(most, greaterThan(8));
    await run(t, 6);
    expect(SchedulerBinding.instance.hasScheduledFrame, false);
  });

  testWidgets('wears the colours and the hat an app asks for', (t) async {
    final c = StickerController();
    await t.pumpWidget(app(puppet(c: c)));
    expect((await look(t))(150, 80), none);
    await t.pumpWidget(app(puppet(c: c, colors: {'skin': const Color(0xFF00FF00)}, choices: {'hat': 'cap'})));
    var px = await look(t);
    expect([px(150, 80), px(110, 120)], [green, green]);
    expect(c.chosen('hat'), 'cap');
    c.choose('hat', 'none');
    await t.pump();
    expect((await look(t))(150, 80), none);
    c.go('wild');
    await t.pumpWidget(app(puppet(c: c, choices: {'hat': 'cap'})));
    px = await look(t);
    expect([px(20, 20), px(110, 120)], [dark, red]);
    expect(c.chosen('shoes'), null);
  });

  testWidgets('two of one kind do not share their clothes', (t) async {
    await t.pumpWidget(
      app(
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final c in [green, blue]) Sticker.drawing(_puppet, size: 100, border: 0, blinks: false, colors: {'skin': c}),
          ],
        ),
      ),
    );
    final box = t.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')));
    final data = (await t.runAsync(() async => (await box.toImage()).toByteData(format: ui.ImageByteFormat.rawRgba)))!;
    Color at(int x, int y) => Color.fromARGB(255, data.getUint8((y * 200 + x) * 4), data.getUint8((y * 200 + x) * 4 + 1), data.getUint8((y * 200 + x) * 4 + 2));
    expect([at(36, 40), at(136, 40)], [green, blue]);
  });

  testWidgets('plays a show and goes back to where it was', (t) async {
    final c = StickerController(), states = <String>[];
    await t.pumpWidget(app(puppet(c: c, onState: states.add)));
    c.go('happy');
    expect(c.show('nope'), false);
    expect(c.show('go'), true);
    expect([c.state, c.showing], ['wild', 'go']);
    await run(t, .6);
    expect(c.state, 'calm');
    await run(t, .5);
    expect(c.state, 'wild');
    // Once more from the start still ends where the first one would have.
    expect(c.fire('cue'), true);
    await run(t, 1.7);
    expect([c.state, c.showing], ['happy', null]);
    expect(states, ['happy', 'wild', 'calm', 'wild', 'calm', 'wild', 'happy']);
  });

  testWidgets('a show ends when something else happens', (t) async {
    final c = StickerController();
    await t.pumpWidget(app(puppet(c: c)));
    c.show('go');
    await run(t, .2);
    c.go('wild');
    expect(c.showing, null);
    await run(t, 3);
    expect(c.state, 'wild');
  });

  testWidgets('bits fly while their state lasts, and then it is quiet', (t) async {
    final c = StickerController(), d = draw('@bed\nf eeeeee R 100,250 100 50 0\neye 150,275 10,10 0 5\nbits confetti 150,200 40 party\n');
    Widget bed({bool calm = false}) => app(Sticker.drawing(d, size: 300, border: 0, blinks: false, controller: c), calm: calm);
    int seen(Color Function(double, double) px) => [
      for (var y = 0.0; y < 240; y += 4)
        for (var x = 0.0; x < 300; x += 4)
          if (px(x, y).a > .3) 1,
    ].length;
    await t.pumpWidget(bed());
    expect(seen(await look(t)), 0);
    c.go('party');
    await run(t, .8);
    expect(seen(await look(t)), greaterThan(5));
    c.go('calm');
    await run(t, 2);
    expect(seen(await look(t)), 0);
    expect(SchedulerBinding.instance.hasScheduledFrame, false);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(bed(calm: true));
    c.go('party');
    await run(t, 1);
    expect(seen(await look(t)), greaterThan(5));
    expect(SchedulerBinding.instance.hasScheduledFrame, false);
  });
}
