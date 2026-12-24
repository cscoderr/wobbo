import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wobbo/wobbo.dart';

void main() {
  final sheet = GlobalKey();
  Future<Uint8List> look(WidgetTester t, [String? name]) async => (await t.runAsync(() async {
    final image = await (sheet.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2), out = Platform.environment['SHOTS'];
    if (out != null && name != null) File('$out/$name.png').writeAsBytesSync((await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    return (await image.toByteData())!.buffer.asUint8List();
  }))!;

  int ink(Uint8List px) {
    var n = 0;
    for (var i = 0; i < px.length; i += 4) {
      if (px[i] < 128) n++;
    }
    return n;
  }

  const style = TextStyle(fontSize: 22, color: Colors.black);
  Widget page(Widget w, {bool calm = false, TextDirection way = TextDirection.ltr}) => MaterialApp(
    debugShowCheckedModeBanner: false,
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: calm),
      child: Directionality(
        textDirection: way,
        child: Center(
          child: RepaintBoundary(
            key: sheet,
            child: Container(color: Colors.white, padding: const EdgeInsets.all(12), width: 300, child: w),
          ),
        ),
      ),
    ),
  );

  Future<void> run(WidgetTester t, double s) async {
    for (var i = 0; i < (s * 60).round(); i++) {
      await t.pump(const Duration(microseconds: 16667));
    }
  }

  testWidgets('comes in letter by letter, and ends as plain text', (t) async {
    for (final (name, words, way) in const [
      ('latin', 'Half an hour away from my screen, fi ffi 👩🏽‍🚀 AVAST', TextDirection.ltr),
      ('arabic', 'مرحبا بك في تطبيقنا الجديد', TextDirection.rtl),
    ]) {
      await t.pumpWidget(page(const Text('x', style: style), way: way));
      await t.pumpWidget(page(Text(words, style: style), way: way));
      final want = await look(t), room = t.getSize(find.text(words));
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(page(Letters(words, style: style), way: way));
      expect(t.getSize(find.text(words)), room, reason: 'it has its room at once');
      var was = -1;
      for (var i = 0; i < 9; i++) {
        final now = ink(await look(t, 'letters_${name}_$i'));
        expect(now, greaterThanOrEqualTo(was - 40), reason: 'only ever more of it');
        was = now;
        await run(t, .1);
      }
      await run(t, .6);
      expect(await look(t), want, reason: 'in the end it is the same picture as a Text');
      await t.pumpAndSettle();
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a new text starts again, even in the middle', (t) async {
    await t.pumpWidget(page(const Letters('The first one', style: style)));
    await run(t, .1);
    await t.pumpWidget(page(const Letters('The second one is longer', style: style)));
    await t.pump();
    final early = ink(await look(t));
    await run(t, 1.5);
    expect(ink(await look(t)), greaterThan(early * 2));
    await t.pumpWidget(page(const Letters('', style: style)));
    await t.pumpAndSettle();
    expect(t.takeException(), null);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('is simply there under Reduce Motion, and the dots rest', (t) async {
    await t.pumpWidget(page(const Text('Hello', style: style)));
    final want = await look(t);
    await t.pumpWidget(page(const Letters('Hello', style: style), calm: true));
    expect(await look(t), want);
    await t.pumpWidget(page(const TypingDots(semanticLabel: 'Mei is writing'), calm: true));
    await t.pumpAndSettle();
    expect(find.bySemanticsLabel('Mei is writing'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('words come and go, and end as plain text', (t) async {
    const words = 'They all watch you, wherever you go.';
    await t.pumpWidget(page(const Text(words, style: style)));
    final want = await look(t);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(page(const Letters.words(words, style: style)));
    final none = ink(await look(t));
    await run(t, .35);
    final half = ink(await look(t, 'words_in'));
    await run(t, 1.2);
    expect(await look(t), want);
    expect(half, inExclusiveRange(none, ink(want)));
    await t.pumpAndSettle();
    final handle = t.ensureSemantics();
    expect(find.semantics.byLabel(words), findsOne);
    await t.pumpWidget(page(const Letters.words(words, style: style, show: false)));
    await run(t, .2);
    await look(t, 'words_out');
    await t.pumpAndSettle();
    expect(ink(await look(t)), 0);
    expect(find.semantics.byLabel(words), findsNothing);
    await t.pumpWidget(page(const Letters.words(words, style: style)));
    await t.pumpAndSettle();
    expect(await look(t), want);
    handle.dispose();
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('can start away, and simply switches under Reduce Motion', (t) async {
    await t.pumpWidget(page(const Letters('Hello', style: style, show: false)));
    await t.pumpAndSettle();
    expect(ink(await look(t)), 0);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(page(const Letters.words('Hello', style: style), calm: true));
    expect(ink(await look(t)), greaterThan(0));
    await t.pumpWidget(page(const Letters.words('Hello', style: style, show: false), calm: true));
    expect(ink(await look(t)), 0);
    await t.pumpWidget(const SizedBox());
  });
}
