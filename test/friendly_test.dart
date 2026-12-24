import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wobbo/wobbo.dart';

Widget app(Widget w) => MaterialApp(home: Scaffold(body: w));

void main() {
  testWidgets('a name that is nearly right gets a suggestion', (t) async {
    await t.pumpWidget(app(const Sticker('barrista')));
    expect('${t.takeException()}', contains('Did you mean "barista"?'));
    await t.pumpWidget(app(const Sticker('zzzzzzzzzz')));
    expect('${t.takeException()}', isNot(contains('Did you mean')));
  });

  testWidgets('a released app keeps going without it, and reports it once', (t) async {
    Stickers.strict = false;
    final told = <String>[], was = FlutterError.onError;
    FlutterError.onError = (d) => told.add('${d.exception}');
    await t.pumpWidget(app(const Center(child: Sticker('nobody_here', size: 80))));
    await t.pumpWidget(app(const Column(children: [Sticker('nobody_here'), Text('still here')])));
    final size = t.getSize(find.byType(Sticker));
    FlutterError.onError = was;
    Stickers.strict = true;
    expect((told.length, size.width, find.text('still here').evaluate().length), (1, 96, 1));
    expect(t.takeException(), null);
  });

  testWidgets('a state with a typing mistake is mentioned once', (t) async {
    final said = <String>[], was = debugPrint;
    debugPrint = (m, {wrapWidth}) => said.add('$m');
    final c = StickerController();
    await t.pumpWidget(app(Sticker('mei', mood: 'hapy', controller: c)));
    await t.pumpWidget(app(Sticker('mei', mood: Mood.happy, controller: c)));
    c
      ..go('hapy')
      ..go('sleepi')
      ..go(Mood.sleepy);
    await t.pumpWidget(app(const Sticker('plane', mood: Mood.happy)));
    debugPrint = was;
    expect(said, [contains('Did you mean "happy"?'), contains('Did you mean "sleepy"?')]);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('StickerEmpty fits anywhere, and its button works', (t) async {
    addTearDown(t.view.reset);
    t.view.devicePixelRatio = 1;
    var pressed = 0;
    Widget empty([double size = 160]) => StickerEmpty(
      sticker: 'nap',
      size: size,
      title: 'Nothing to do',
      body: 'New tasks turn up here.',
      action: FilledButton(onPressed: () => pressed++, child: const Text('Add one')),
    );
    for (final size in const [Size(320, 480), Size(640, 240), Size(1200, 800)]) {
      t.view.physicalSize = size;
      await t.pumpWidget(app(empty()));
      await t.pump(const Duration(seconds: 1));
      await t.ensureVisible(find.text('Add one'));
      await t.tap(find.text('Add one'));
      expect(t.takeException(), null, reason: '$size');
    }
    await t.pumpWidget(app(ListView(children: [empty(60)])));
    await t.pump(const Duration(seconds: 1));
    expect((pressed, t.takeException()), (3, null));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('what the README says about testing is true', (t) async {
    await t.pumpWidget(app(const Sticker('panda', moves: false)));
    await t.pumpAndSettle();
    await t.pumpWidget(
      MaterialApp(
        home: MediaQuery(data: const MediaQueryData(disableAnimations: true), child: const Sticker('panda')),
      ),
    );
    await t.pumpAndSettle();
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('screen readers can hear other languages', (t) async {
    final h = t.ensureSemantics();
    await t.pumpWidget(
      app(
        const Column(
          children: [
            SizedBox(
              height: 100,
              child: FlipCard(front: SizedBox(), back: SizedBox(), semanticLabel: 'Carte', frontLabel: 'Recto', backLabel: 'Verso'),
            ),
            RollingMoney(5, hidden: true, hiddenLabel: 'Montant masqué'),
          ],
        ),
      ),
    );
    expect(t.getSemantics(find.byType(FlipCard)).value, 'Recto');
    expect(find.bySemanticsLabel('Montant masqué'), findsOneWidget);
    h.dispose();
    await t.pumpWidget(const SizedBox());
  });

  test('STICKERS.md shows every sticker', () {
    final page = File('STICKERS.md').readAsStringSync();
    expect(
      [
        for (final n in Stickers.names)
          if (!n.endsWith('_face') && !n.endsWith('_body') && !page.contains('`$n`')) n,
      ],
      isEmpty,
      reason: 'run: flutter test tool/catalogue.dart',
    );
  });
}
