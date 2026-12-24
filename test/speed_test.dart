import 'dart:ui' show Picture;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wobbo/wobbo.dart';

const _busy = '@fan 100 100\npart blade 50,50\nmove spin 2 blade turn 0 90 0\n~blade f 111113 E 50,50 40 10 0';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await Stickers.load();
    Stickers.add(_busy);
  });

  Future<bool> moving(WidgetTester t) async {
    for (var i = 0; i < 80; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
    return t.binding.hasScheduledFrame;
  }

  const fan = Sticker('fan', blinks: false);
  Widget app(Widget w) => MaterialApp(home: Scaffold(body: w));

  testWidgets('moves while it can be seen', (t) async {
    await t.pumpWidget(app(const Center(child: fan)));
    expect(await moving(t), isTrue);
  });

  testWidgets('rests in a hidden tab, and goes on when the tab is shown', (t) async {
    Widget tab(int i) => app(IndexedStack(index: i, children: const [Text('one'), fan]));
    await t.pumpWidget(tab(1));
    expect(await moving(t), isTrue);
    await t.pumpWidget(tab(0));
    expect(await moving(t), isFalse);
    await t.pumpWidget(tab(1));
    expect(await moving(t), isTrue);
  });

  testWidgets('rests in a tab that was never shown', (t) async {
    Widget tab(int i) => app(IndexedStack(index: i, children: const [Text('one'), fan]));
    await t.pumpWidget(tab(0));
    expect(await moving(t), isFalse);
    await t.pumpWidget(tab(1));
    expect(await moving(t), isTrue);
  });

  testWidgets('rests when scrolled away, and goes on when scrolled back', (t) async {
    final c = ScrollController();
    addTearDown(c.dispose);
    await t.pumpWidget(
      app(
        SingleChildScrollView(
          controller: c,
          child: const Column(children: [fan, SizedBox(height: 3000)]),
        ),
      ),
    );
    expect(await moving(t), isTrue);
    c.jumpTo(1500);
    expect(await moving(t), isFalse);
    c.jumpTo(0);
    expect(await moving(t), isTrue);
  });

  testWidgets('still obeys its controller out of sight', (t) async {
    final c = ScrollController(), who = StickerController(), told = <String>[];
    addTearDown(c.dispose);
    await t.pumpWidget(
      app(
        SingleChildScrollView(
          controller: c,
          child: Column(
            children: [
              Sticker('mei', blinks: false, controller: who, onState: told.add),
              const SizedBox(height: 3000),
            ],
          ),
        ),
      ),
    );
    c.jumpTo(1500);
    await moving(t);
    who.go('happy');
    await moving(t);
    expect(who.state, 'happy');
    expect(told, ['happy']);
  });

  testWidgets('blinks again once it is back', (t) async {
    final c = ScrollController();
    addTearDown(c.dispose);
    await t.pumpWidget(
      app(
        SingleChildScrollView(
          controller: c,
          child: const Column(children: [Sticker('mei'), SizedBox(height: 3000)]),
        ),
      ),
    );
    c.jumpTo(1500);
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(seconds: 1));
      await moving(t);
    }
    var frames = 0;
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(seconds: 1));
      if (t.binding.hasScheduledFrame) frames++;
    }
    expect(frames, 0);
    c.jumpTo(0);
    await t.pump();
    for (var i = 0; i < 20 && frames == 0; i++) {
      await t.pump(const Duration(milliseconds: 500));
      if (t.binding.hasScheduledFrame) frames++;
    }
    expect(frames, greaterThan(0));
  });

  test('moves ease out when they are switched off, and begin again from rest', () {
    final clock = Clock(), life = StickerLife(clock, blinks: false)..meet(Stickers.find('fan')!.script);
    double turn() {
      final c = _Turns();
      life.paint(c, const Size(100, 100), Stickers.find('fan')!);
      return c.turn;
    }

    clock.step(.7);
    final was = turn();
    expect(was.abs(), greaterThan(.3));
    life.moves = false;
    clock.step(1 / 60);
    expect(turn(), isNot(0));
    expect((turn() - was).abs(), lessThan(.15));
    for (var i = 0; i < 90; i++) {
      clock.step(1 / 60);
    }
    expect(turn(), 0);
    life.moves = true;
    clock.step(1 / 60);
    expect(turn().abs(), lessThan(.05));
  });

  testWidgets('blinks can be switched without losing the state it is in', (t) async {
    final who = StickerController();
    Widget mei(bool on) => app(Sticker('mei', blinks: on, controller: who));
    await t.pumpWidget(mei(false));
    who.go('happy');
    await t.pumpWidget(mei(true));
    expect(who.state, 'happy');
    var blinked = false;
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 500));
      blinked |= t.binding.hasScheduledFrame;
    }
    expect(blinked, isTrue);
  });

  test('every drawing that comes with the package can be found', () {
    expect(Stickers.names.length, greaterThan(130));
    for (final n in Stickers.names) {
      expect(Stickers.find(n)!.name, n);
    }
  });
}

class _Turns extends Fake implements Canvas {
  final _all = <double>[];
  double get turn => _all.length > 2 ? _all[2] : 0;
  @override
  void rotate(double r) => _all.add(r);
  @override
  void save() {}
  @override
  void restore() {}
  @override
  void translate(double x, double y) {}
  @override
  void scale(double x, [double? y]) {}
  @override
  void drawPicture(Picture p) {}
}
