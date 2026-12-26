import 'script.dart';

/// Moves to put on any part or drawing, each with a few numbers behind it that
/// took a while to get right.
enum ReadyMove {
  wave('Say hello', 2.8, true, [
    (Way.turn, [0, 22, -6, 22, 0, 0, 0]),
  ]),
  nod('Nod', 2.4, false, [
    (Way.y, [0, 6, 0, 6, 0, 0, 0]),
  ]),
  breathe('Breathe', 3.4, true, [
    (Way.tall, [100, 103.5, 103.5, 100, 100]),
    (Way.wide, [100, 98.8, 98.8, 100, 100]),
  ]),
  float('Float', 3.6, false, [
    (Way.y, [0, -9, -9, 0, 0]),
    (Way.turn, [0, 2.5, 0, -2.5, 0]),
  ]),
  heartbeat('Heartbeat', 1.3, false, [
    (Way.size, [100, 112, 102, 109, 100, 100, 100, 100, 100]),
  ]),
  giggle('Giggle', 1.8, true, [
    (Way.tall, [100, 94, 101, 95, 101, 96, 100, 100, 100, 100]),
    (Way.turn, [0, -2, 2, -2, 2, -1, 0, 0, 0, 0]),
  ]),
  sneeze('Sneeze', 3, true, [
    (Way.turn, [0, -5, -9, -9, 14, 14, 0, 0, 0, 0, 0]),
    (Way.tall, [100, 103, 107, 107, 88, 90, 100, 100, 100, 100, 100]),
  ]),
  dizzy('Dizzy', 2.6, true, [
    (Way.turn, [0, 6, 0, -6, 0]),
    (Way.x, [0, 5, 0, -5, 0]),
  ]),
  melt('Melt', 4, true, [
    (Way.tall, [100, 100, 62, 58, 62, 108, 98, 100, 100]),
    (Way.wide, [100, 100, 122, 126, 122, 94, 101, 100, 100]),
  ]),
  boing('Boing', 2, true, [
    (Way.y, [0, 0, -34, -34, 0, 0, 0, 0]),
    (Way.tall, [100, 84, 108, 102, 84, 105, 100, 100]),
    (Way.wide, [100, 110, 95, 99, 110, 97, 100, 100]),
  ]),
  shiver('Shiver', 1.6, false, [
    (Way.x, [0, 3, -3, 3, -3, 3, -3, 0, 0, 0, 0, 0, 0]),
  ]),
  wiggle('Wiggle', 2.2, true, [
    (Way.turn, [0, 9, -9, 7, -5, 0, 0, 0]),
  ]);

  const ReadyMove(this.label, this.seconds, this.stands, this.lines);
  final String label;
  final double seconds;

  /// Whether it turns and stretches from its foot, rather than from its middle.
  final bool stands;
  final List<(Way, List<double>)> lines;

  /// Its lines for [part], under the name [move].
  List<Track> on(String part, [String? move]) => [
    for (final (way, values) in lines) Track(move ?? name, seconds, part, way, [...values]),
  ];

  /// The one that the lines of a move are, or null when somebody changed more
  /// than their size and speed.
  static ReadyMove? of(Iterable<Track> tracks) {
    final all = tracks.toList();
    bool like(Track t, (Way, List<double>) line) {
      final (way, values) = line;
      if (t.way != way || t.values.length != values.length) return false;
      double? k;
      for (final (i, v) in values.indexed) {
        final was = v - way.rest, now = t.values[i] - way.rest;
        if (was == 0) {
          if (now.abs() > .06) return false;
        } else {
          k ??= now / was;
          if ((now - was * k).abs() > .3 + .02 * was.abs()) return false;
        }
      }
      return true;
    }

    for (final r in values) {
      if (r.lines.length == all.length && [for (final (i, l) in r.lines.indexed) like(all[i], l)].every((ok) => ok)) return r;
    }
    return null;
  }
}
