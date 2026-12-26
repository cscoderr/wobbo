import 'package:wobbo_core/wobbo_core.dart';

import 'picture.dart';
import 'pose.dart';

const _moods = ['calm', 'happy', 'sad', 'angry', 'surprised', 'sleepy', 'asleep', 'wink', 'laugh'];

/// One picture to judge a sticker by, and what is on it, row by row.
({Picture picture, List<String> rows}) sheet(Art art, {double border = 6}) {
  final script = art.script, moods = {if (art.all.any((s) => s.kind == ShapeKind.eye)) ..._moods, ...art.states}.toList();
  const wide = 1080, big = 320, one = wide ~/ 9, fifth = wide ~/ 5;
  final follows = script.follows.isNotEmpty,
      frames = script.moves.isNotEmpty,
      tall = big + (moods.length / 9).ceil() * one + (script.inputs.length + script.choices.length + (follows ? 1 : 0)) * fifth + (frames ? fifth : 0);
  final out = Picture(wide, tall, 0xffffff)..fill(big, 0, wide - big, big, 0x1b1b20);

  void put(double x, double y, double size, {String? mood, Map<String, double> inputs = const {}, Map<String, String> choices = const {}, double at = 0, Spot? look}) {
    final p = pose(art, mood: mood, inputs: inputs, choices: choices, at: at, look: look), pad = size * .05;
    out.draw(p.art.toSvg(mood: p.mood, border: border, look: look ?? script.rule(p.mood).look ?? (x: 0, y: 0)), x + pad, y + pad, size - pad * 2, size - pad * 2);
  }

  put(0, 0, big.toDouble());
  var x = big + 20.0;
  for (final size in [300.0, 180.0, 96.0, 56.0]) {
    put(x, (big - size) / 2, size);
    x += size + 20;
  }
  final rows = ['its start on white, and at four sizes on dark'];
  var y = big.toDouble();
  for (final (i, mood) in moods.indexed) {
    put(i % 9 * one.toDouble(), y + i ~/ 9 * one, one.toDouble(), mood: mood);
  }
  for (var i = 0; i < moods.length; i += 9) {
    rows.add(moods.skip(i).take(9).join(', '));
    y += one;
  }
  if (frames) {
    final seconds = script.moves.map((t) => t.seconds).reduce((a, b) => a > b ? a : b);
    for (var i = 0; i < 5; i++) {
      put(i * fifth.toDouble(), y, fifth.toDouble(), at: seconds * i / 5);
    }
    rows.add('its moves, at ${[for (var i = 0; i < 5; i++) '${(seconds * i / 5).toStringAsFixed(2)}s'].join(', ')}');
    y += fifth;
  }
  if (follows) {
    for (final (i, look) in const [(x: -1.0, y: 0.0), (x: 0.0, y: -1.0), (x: 0.0, y: 0.0), (x: 0.0, y: 1.0), (x: 1.0, y: 0.0)].indexed) {
      put(i * fifth.toDouble(), y, fifth.toDouble(), look: look);
    }
    rows.add('looking left, up, ahead, down and right');
    y += fifth;
  }
  for (final c in script.choices) {
    final some = c.options.take(5).toList();
    for (final (i, o) in some.indexed) {
      put(i * fifth.toDouble(), y, fifth.toDouble(), choices: {c.name: o});
    }
    rows.add('${c.name}: ${some.join(', ')}${c.options.length > 5 ? ', and ${c.options.length - 5} more' : ''}');
    y += fifth;
  }
  for (final input in script.inputs) {
    final values = [for (var i = 0; i < 5; i++) input.from + (input.to - input.from) * i / 4];
    for (final (i, v) in values.indexed) {
      put(i * fifth.toDouble(), y, fifth.toDouble(), inputs: {input.name: v});
    }
    rows.add('${input.name} at ${values.map((v) => v.toStringAsFixed(v == v.roundToDouble() ? 0 : 2)).join(', ')}');
    y += fifth;
  }
  return (picture: out, rows: rows);
}
