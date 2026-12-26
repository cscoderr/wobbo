import 'dart:math' as m;

import 'package:wobbo_core/wobbo_core.dart';

/// [art] as it stands [at] seconds into its moves, with its parts where
/// [inputs] put them, wearing what [choices] say, and looking at [look]. The
/// state is [mood], or the one the inputs call for. Loose parts hang still.
({Art art, String mood}) pose(Art art, {String? mood, Map<String, double> inputs = const {}, Map<String, String> choices = const {}, double at = 0, Spot? look}) {
  final script = art.script, still = art.dressed(choices: choices), state = mood ?? script.called(inputs) ?? script.start ?? 'calm', playing = script.playing(state);
  final eyes = look ?? script.rule(state).look ?? (x: 0.0, y: 0.0);
  for (final b in script.bits) {
    if (b.shows(state)) still.shapes.addAll(b.shapes(at == 0 ? restingTime(b.kind) : at));
  }
  final moved = <String, void Function(Shape)>{};
  for (final part in script.parts) {
    var turn = 0.0, dx = 0.0, dy = 0.0, wide = 1.0, tall = 1.0;
    void add(Way way, double v) {
      final k = m.max(0.0, 1 + v / 100);
      switch (way) {
        case Way.turn:
          turn += v;
        case Way.x:
          dx += v;
        case Way.y:
          dy += v;
        case Way.size:
          wide *= k;
          tall *= k;
        case Way.wide:
          wide *= k;
        case Way.tall:
          tall *= k;
      }
    }

    for (final t in script.ties.where((t) => t.part == part.name)) {
      final input = script.input(t.input)!;
      add(t.way, t.at(input.along(inputs[t.input] ?? input.start)) - t.way.rest);
    }
    for (final t in script.moves.where((t) => t.part == part.name && playing.contains(t.move))) {
      add(t.way, t.at(at) - t.rest);
    }
    for (final f in script.follows.where((f) => f.part == part.name)) {
      add(Way.x, f.x * eyes.x);
      add(Way.y, f.y * eyes.y);
    }
    moved[part.name] = (s) => s.transform(dx: dx, dy: dy, sx: wide, sy: tall, turn: turn, about: (x: part.x, y: part.y));
  }
  for (final s in still.shapes) {
    for (final p in script.chain(s.part).reversed) {
      moved[p.name]!(s);
    }
  }
  return (art: still, mood: state);
}
