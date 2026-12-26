// Measures every part of the package while it moves.
//   flutter run --profile -d macos -t lib/speed.dart
// Prints milliseconds per frame, then quits. Few frames mean that the system slowed down
// a window nobody saw: measure those parts again, with ONLY.
import 'dart:io';
import 'dart:math';
import 'dart:ui';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:wobbo/wobbo.dart';

/// Set ONLY=year,recap to measure only the parts with one of these in their name.
final _only = (Platform.environment['ONLY'] ?? '').toLowerCase().split(',');

typedef _Part = (String name, Widget Function(int beat) page, List<Offset> taps);

final _days = [for (var i = 0; i < 400; i++) Random(i).nextInt(6)];
final _card = FlipCardController();
const _middle = Offset(.5, .5);
Widget _button(Widget w) => Padding(
  padding: const EdgeInsets.symmetric(horizontal: 24),
  child: Center(child: w),
);

/// Looks somewhere else at every beat, so that heads turn and ears swing.
final _eyes = ValueNotifier<Offset?>(null);
final _party = Drawing.parse('@party\nf ffb020 E 150,200 60 60 0\nbits confetti 150,140 50\n').single;

final _parts = <_Part>[
  ('30 stickers', (_) => Wrap(children: [for (final n in Stickers.names.take(30)) Sticker(n, size: 64)]), const [Offset(.1, .05), Offset(.4, .2)]),
  (
    '30 foxes that look round',
    (b) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _eyes.value = Offset(b.isEven ? 2000 : -2000, 100));
      return Wrap(
        children: [
          for (var i = 0; i < 30; i++) Sticker('fox', size: 64, lookAt: _eyes, colors: {'fur': Colors.primaries[i % 10]}),
        ],
      );
    },
    const [],
  ),
  ('12 with confetti', (_) => Wrap(children: [for (var i = 0; i < 12; i++) Sticker.drawing(_party, size: 90)]), const []),
  (
    'YearGraph, another month',
    (_) => Padding(
      padding: const EdgeInsets.fromLTRB(24, 60, 24, 60),
      child: YearGraph(values: _days, sticker: 'sun'),
    ),
    const [Offset(.18, .7), Offset(.4, .78), Offset(.6, .86), Offset(.82, .7)],
  ),
  (
    'YearGraph, other days',
    (b) => Padding(
      padding: const EdgeInsets.all(24),
      child: YearGraph(values: b.isEven ? _days : _days.reversed.toList(), sticker: b.isEven ? 'sun' : 'fox'),
    ),
    const [],
  ),
  (
    'DayGraph',
    (b) => Center(
      child: DayGraph(values: b.isEven ? _days : _days.reversed.toList(), color: Colors.green, weeks: 26),
    ),
    const [_middle],
  ),
  ('StickerButton', (_) => _button(StickerButton('Go', sticker: 'fox', onTap: () {})), const [_middle]),
  ('ReachButton', (_) => _button(ReachButton('Hold', sticker: 'fox', onDone: () {})), const [_middle]),
  ('HoldButton', (_) => _button(HoldButton('Hold', sticker: 'fox', onRelease: (_) {})), const [_middle]),
  ('SlideButton', (_) => _button(SlideButton('Slide', sticker: 'fox', onDone: () {})), const [Offset(.2, .5)]),
  (
    'Letters',
    (b) => Center(
      child: Letters('Every habit is a tower, every day a block $b', key: ValueKey(b), style: const TextStyle(fontSize: 34)),
    ),
    const [],
  ),
  (
    'Letters.words',
    (b) => Center(
      child: Letters.words('Every habit is a tower, every day a block $b', key: ValueKey(b), style: const TextStyle(fontSize: 34)),
    ),
    const [],
  ),
  ('RollingMoney', (b) => Center(child: RollingMoney(b * 98765, style: const TextStyle(fontSize: 48))), const []),
  ('CoinJar', (b) => Center(child: CoinJar(coins: 10 + b * 6)), const []),
  (
    'FlipCard',
    (b) {
      if (b > 0) WidgetsBinding.instance.addPostFrameCallback((_) => _card.flip());
      return Center(
        child: SizedBox(
          width: 260,
          height: 360,
          child: FlipCard(
            controller: _card,
            front: const ColoredBox(color: Colors.blue),
            back: const ColoredBox(color: Colors.pink),
          ),
        ),
      );
    },
    const [],
  ),
  (
    'Reveal',
    (b) => Reveal(
      show: b.isEven,
      child: const ColoredBox(
        color: Colors.indigo,
        child: Center(child: Sticker('fox', size: 200)),
      ),
    ),
    const [],
  ),
  (
    'Enter',
    (b) => Column(
      key: ValueKey(b),
      children: [
        for (var i = 0; i < 12; i++)
          Enter(
            order: i,
            child: const SizedBox(
              height: 60,
              child: Card(child: Center(child: Text('One of many'))),
            ),
          ),
      ],
    ),
    const [],
  ),
  (
    'Dialog',
    (_) => _opens(
      'dialog',
      (c) => showStickerDialog<int>(c, sticker: 'panda', title: 'Save before you go?', body: 'You changed three things.', choices: const [StickerChoice('Save', 1)]),
    ),
    const [_middle],
  ),
  ('Banner', (_) => _opens('banner', (c) => showLiquidBanner(c, const LiquidBanner(title: 'Saved', sticker: 'fox'))), const [_middle]),
  ('Sheet', (_) => _opens('sheet', (c) => showBouncySheet<void>(c, builder: (_) => const SizedBox(height: 300))), const [_middle]),
  for (final b in RecapBack.values)
    (
      'Recap, ${b.name}',
      (beat) => Recap(
        key: ValueKey(beat ~/ 3),
        pages: [
          RecapPage(Colors.deepPurple, title: 'You put up', number: 712, suffix: ' blocks', sticker: 'penguin', back: b),
          RecapPage(
            Colors.orange,
            title: 'The race',
            back: b,
            bars: const [
              RecapBar('Water', 255, sticker: 'penguin'),
              RecapBar('Walk', 244, sticker: 'dog'),
              RecapBar('Read', 124, sticker: 'octopus'),
            ],
          ),
        ],
      ),
      const [Offset(.8, .5)],
    ),
];

Widget _opens(String name, void Function(BuildContext) open) => Navigator(
  key: ValueKey(name),
  onGenerateRoute: (_) => MaterialPageRoute(
    builder: (context) => Center(
      child: Builder(
        builder: (c) => TextButton(onPressed: () => open(c), child: const Text('Open')),
      ),
    ),
  ),
);

/// Goes on drawing when another window covers this one.
class _Awake extends WidgetsFlutterBinding {
  @override
  void handleAppLifecycleStateChanged(AppLifecycleState state) => super.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
}

Future<void> main() async {
  _Awake();
  await Stickers.load();
  final beat = ValueNotifier(0),
      part = ValueNotifier(0),
      chosen = [
        for (final p in _parts)
          if (_only.any(p.$1.toLowerCase().contains)) p,
      ];
  runApp(
    MaterialApp(
      home: Material(
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 402,
            child: ListenableBuilder(
              listenable: Listenable.merge([beat, part]),
              builder: (_, _) => KeyedSubtree(key: ValueKey(part.value), child: chosen[part.value].$2(beat.value)),
            ),
          ),
        ),
      ),
    ),
  );
  final rows = <String>[], view = WidgetsBinding.instance.platformDispatcher.views.first, height = view.physicalSize.height / view.devicePixelRatio;
  var finger = 1;
  for (final (i, p) in chosen.indexed) {
    beat.value = 0;
    part.value = i;
    final times = <FrameTiming>[];
    await Future<void>.delayed(const Duration(milliseconds: 500));
    void keep(List<FrameTiming> t) => times.addAll(t);
    WidgetsBinding.instance.addTimingsCallback(keep);
    for (var round = 0; round < 3; round++) {
      final at = p.$3.isEmpty ? null : p.$3[round % p.$3.length];
      if (at == null) {
        beat.value++;
      } else {
        final to = Offset(at.dx * 402, at.dy * height), id = finger++;
        GestureBinding.instance.handlePointerEvent(PointerDownEvent(pointer: id, position: to));
        for (var m = 0; m < 6; m++) {
          await Future<void>.delayed(const Duration(milliseconds: 16));
          GestureBinding.instance.handlePointerEvent(PointerMoveEvent(pointer: id, position: to + Offset(m * 1.5, 0)));
        }
        GestureBinding.instance.handlePointerEvent(PointerUpEvent(pointer: id, position: to));
      }
      await Future<void>.delayed(const Duration(milliseconds: 650));
    }
    // Timings arrive up to a second late.
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    WidgetsBinding.instance.removeTimingsCallback(keep);
    String mid(Duration Function(FrameTiming) f) {
      final v = [for (final t in times) f(t).inMicroseconds]..sort();
      return v.isEmpty ? '- | -' : '${(v[v.length ~/ 2] / 1000).toStringAsFixed(1)} | ${(v[v.length * 95 ~/ 100] / 1000).toStringAsFixed(1)}';
    }

    rows.add('| ${p.$1} | ${mid((t) => t.buildDuration)} | ${mid((t) => t.rasterDuration)} | ${times.length} |');
  }
  stdout.writeln('SPEED | Moving | Dart, usual | Dart, 1 in 20 | Drawing, usual | Drawing, 1 in 20 | Frames |');
  for (final r in rows) {
    stdout.writeln('SPEED $r');
  }
  exit(0);
}
