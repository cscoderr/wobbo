import 'art.dart';
import 'script.dart';

/// What would make the movement of [art] better, in words, with the start of
/// the line each is about. Nothing here is a mistake that stops it from working.
List<({String line, String says})> adviceFor(Art art) {
  final out = <({String line, String says})>[], script = art.script, moves = script.moves;
  String n(double v) => v == v.roundToDouble() ? '${v.round()}' : '$v';
  // A move whose states all end before it comes round again plays once, so
  // where it begins may be anywhere.
  bool once(Track t) {
    final by = [
      for (final r in script.states)
        if (r.plays.contains(t.move)) r,
    ];
    return by.isNotEmpty && by.every((r) => r.then != null && r.then != r.name && r.after <= t.seconds * 1.05);
  }

  for (final t in moves.where((t) => !once(t))) {
    final line = 'move ${t.move} ${n(t.seconds)} ${t.part} ${t.way.name}', v = t.values, far = v.map((x) => (x - t.rest).abs()).reduce((a, b) => a > b ? a : b);
    void say(String s) => out.add((line: line, says: s));
    final gap = (v.first - v.last).abs(), whole = gap == 0 ? 0.0 : 360 / gap, each = t.seconds / (v.length - 1);
    // Rays and wheels look the same a few degrees on, and what streams past
    // begins and ends out of the way.
    final wheel = t.way == Way.turn && (gap % 360 < .5 || t.seconds >= 4 && (whole - whole.round()).abs() < .05);
    final stream = v.length == 2 && v.first != t.rest && v.last != t.rest;
    if (gap > .5 && !wheel && !stream) say('it ends at ${n(v.last)} and begins at ${n(v.first)}, so it will jump; end where it began');
    if (t.way == Way.turn && far > 25 && far < 180 && each < .12) say('it turns that far in ${each.toStringAsFixed(2)} s, too quick to see; give it more time');
    final holds = [for (var i = 1; i < v.length; i++) v[i] == v[i - 1]].contains(true);
    if (!holds && v.length > 4 && !t.way.scales && far > (t.way == Way.turn ? 24 : 40)) say('it never holds still, so no pose can be read; write its best value twice');
  }
  // Parts that all do the same at the same time look like cardboard.
  final alike = <String, Set<String>>{};
  for (final t in moves) {
    final peak = t.values.indexed.reduce((a, b) => (b.$2 - t.rest).abs() > (a.$2 - t.rest).abs() ? b : a).$1 / (t.values.length - 1);
    alike.putIfAbsent('${t.move} ${t.seconds} ${peak.toStringAsFixed(2)}', () => {}).add(t.part);
  }
  for (final MapEntry(key: k, value: parts) in alike.entries) {
    if (parts.length >= 3) out.add((line: 'move ${k.split(' ').first} ', says: '${parts.join(', ')} all peak at the same moment; let the smaller ones come a little later'));
  }
  return out;
}
