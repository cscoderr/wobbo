import 'package:wobbo_core/wobbo_core.dart';

/// [art] as it stands [at] seconds into its moves, with its parts where
/// [inputs] put them. The state is [mood], or the one the inputs call for.
({Art art, String mood}) pose(Art art, {String? mood, Map<String, double> inputs = const {}, double at = 0}) {
  final script = art.script, still = art.copy(), state = mood ?? script.called(inputs) ?? script.start ?? 'calm', playing = script.playing(state);
  for (final part in script.parts) {
    var turn = 0.0, dx = 0.0, dy = 0.0, wide = 1.0, tall = 1.0;
    void add(Way way, double v) {
      final k = v <= -100 ? 0.0 : 1 + v / 100;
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
    for (final s in still.shapes.where((s) => s.part == part.name)) {
      s.transform(dx: dx, dy: dy, sx: wide, sy: tall, turn: turn, about: (x: part.x, y: part.y));
    }
  }
  return (art: still, mood: state);
}
