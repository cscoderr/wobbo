import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wobbo/wobbo.dart';

/// What one frame may take here, in milliseconds. Tests run several times slower
/// than a released app, so a part that does not fit here is far too slow.
const _most = 8.0;

/// Looks somewhere else at every beat, so that heads turn and ears swing.
final _eyes = ValueNotifier<Offset?>(null);
final _party = Drawing.parse('@party\nf ffb020 E 150,200 60 60 0\nbits confetti 150,140 50\n').single;

void main() {
  final days = [for (var i = 0; i < 400; i++) (i * 7) % 6], other = days.reversed.toList();
  final parts = <String, Widget Function(int beat)>{
    '30 stickers': (_) => Wrap(children: [for (final n in Stickers.names.take(30)) Sticker(n, size: 64)]),
    '30 foxes that look round': (b) {
      _eyes.value = Offset(b.isEven ? 2000 : -2000, 100);
      return Wrap(
        children: [
          for (var i = 0; i < 30; i++) Sticker('fox', size: 64, lookAt: _eyes, colors: {'fur': Colors.primaries[i % 10]}),
        ],
      );
    },
    '12 with confetti': (_) => Wrap(children: [for (var i = 0; i < 12; i++) Sticker.drawing(_party, size: 90)]),
    'YearGraph': (b) => YearGraph(values: b.isEven ? days : other, sticker: b.isEven ? 'sun' : 'fox'),
    'DayGraph': (b) => DayGraph(values: b.isEven ? days : other, color: Colors.green, weeks: 26),
    'StickerButton': (_) => Center(
      child: StickerButton('Go', sticker: 'fox', onTap: () {}),
    ),
    'ReachButton': (_) => Center(
      child: ReachButton('Go', sticker: 'fox', onDone: () {}),
    ),
    'HoldButton': (_) => Center(
      child: HoldButton('Go', sticker: 'fox', onRelease: (_) {}),
    ),
    'SlideButton': (_) => Center(
      child: SlideButton('Go', sticker: 'fox', onDone: () {}),
    ),
    'Letters': (b) => Letters('Every habit is a tower, every day a block $b', key: ValueKey(b)),
    'Letters.words': (b) => Letters.words('Every habit is a tower, every day a block $b', key: ValueKey(b)),
    'RollingMoney': (b) => RollingMoney(b * 98765),
    'CoinJar': (b) => Center(child: CoinJar(coins: 10 + b * 6)),
    'Reveal': (b) => Reveal(show: b.isEven, child: const Sticker('fox', size: 200)),
    for (final back in RecapBack.values)
      'Recap, ${back.name}': (b) => Recap(
        key: ValueKey(b),
        pages: [RecapPage(Colors.deepPurple, title: 'You put up', number: 712, sticker: 'penguin', back: back)],
      ),
  };

  for (final MapEntry(key: name, value: page) in parts.entries) {
    testWidgets('$name moves in less than $_most ms a frame', (t) async {
      Future<void> show(int beat) => t.pumpWidget(MaterialApp(home: Material(child: page(beat))));
      await show(0);
      await t.pump(const Duration(seconds: 1));
      final times = <int>[], watch = Stopwatch();
      for (var beat = 1; beat <= 3; beat++) {
        await show(beat);
        final finger = await t.startGesture(const Offset(400, 300));
        for (var i = 0; i < 25; i++) {
          watch
            ..reset()
            ..start();
          await t.pump(const Duration(microseconds: 16667));
          times.add(watch.elapsedMicroseconds);
        }
        await finger.up();
      }
      times.sort();
      expect(times[times.length ~/ 2] / 1000, lessThan(_most));
      await t.pumpWidget(const SizedBox());
      t.takeException();
    });
  }
}
