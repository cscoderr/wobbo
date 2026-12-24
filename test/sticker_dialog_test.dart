import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wobbo/wobbo.dart';

void main() {
  final sheet = GlobalKey();
  Object? answer;
  setUpAll(() {
    for (final f in Stickers.files) {
      Stickers.add(File('assets/$f.sticker').readAsStringSync());
    }
  });

  Future<void> run(WidgetTester t, [double s = 1.5]) async {
    for (var i = 0; i < (s * 60).round(); i++) {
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

  Future<void> page(WidgetTester t, {Size size = const Size(402, 700), bool calm = false, double letters = 1, String sticker = 'mei', bool dismissible = true}) async {
    t.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    answer = 'open';
    await t.pumpWidget(
      RepaintBoundary(
        key: sheet,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: calm, textScaler: TextScaler.linear(letters)),
            child: child!,
          ),
          home: Scaffold(
            body: Builder(
              builder: (c) => Align(
                alignment: Alignment.topLeft,
                child: TextButton(
                  onPressed: () async => answer = await showStickerDialog<bool>(
                    c,
                    sticker: sticker,
                    title: 'Save before you go?',
                    body: 'You changed three things, and they are only on this phone until you save them.',
                    dismissible: dismissible,
                    choices: const [StickerChoice('Not now', false), StickerChoice('Save', true, main: true)],
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await t.pump();
    await t.tap(find.text('Open'));
    await t.pump();
  }

  Future<void> end(WidgetTester t) async {
    expect(t.takeException(), null);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  }

  testWidgets('springs up, answers and leaves', (t) async {
    await page(t);
    for (var i = 0; i < 16; i++) {
      await shot(t, 'dialog_in_${'$i'.padLeft(2, '0')}');
      await run(t, 1 / 15);
    }
    await run(t);
    await shot(t, 'dialog');
    await t.tap(find.text('Save'));
    await t.pump();
    for (var i = 0; i < 8; i++) {
      await shot(t, 'dialog_out_$i');
      await run(t, 1 / 20);
    }
    await run(t, .2);
    expect((answer, find.text('Save').evaluate().length), (true, 0));
    await end(t);
  });

  testWidgets('closes with Esc and a tap beside it, even on its way in', (t) async {
    await page(t);
    await run(t, .2);
    await t.tapAt(const Offset(200, 5));
    await run(t);
    expect(answer, null);
    await t.tap(find.text('Open'));
    await run(t);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await run(t);
    expect(find.text('Save'), findsNothing);
    await t.tap(find.text('Open'));
    await run(t);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await run(t);
    expect(answer, true);
    await end(t);
  });

  testWidgets('can insist on an answer', (t) async {
    await page(t, dismissible: false);
    await run(t);
    await t.tapAt(const Offset(200, 5));
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await run(t);
    await t.tap(find.text('Not now'));
    await run(t);
    expect(answer, false);
    await end(t);
  });

  testWidgets('fits every size, with big letters and Reduce Motion', (t) async {
    for (final (size, letters) in const [(Size(320, 480), 2.0), (Size(320, 568), 1.0), (Size(700, 360), 1.0), (Size(1300, 850), 1.0)]) {
      await page(t, size: size, letters: letters, calm: true, sticker: 'panda');
      await run(t);
      for (final f in [find.byType(Sticker), find.text('Save'), find.text('Not now')]) {
        expect((Offset.zero & size).expandToInclude(t.getRect(f)), Offset.zero & size, reason: '$size');
      }
      await shot(t, 'dialog_${size.width.round()}_${size.height.round()}');
      await t.tap(find.text('Save'));
      await run(t);
    }
    await end(t);
  });

  testWidgets('goes quiet when nothing moves', (t) async {
    await page(t);
    await run(t, 4);
    var frames = 0;
    for (var i = 0; i < 60; i++) {
      if (t.binding.hasScheduledFrame) frames++;
      await t.pump(const Duration(microseconds: 16667));
    }
    expect(frames, lessThan(45), reason: 'only a blink now and then');
    await end(t);
  });
}
