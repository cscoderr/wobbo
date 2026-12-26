import 'package:wobbo_core/wobbo_core.dart';

import 'stock.dart';

typedef Remark = ({int line, String text, String problem, bool wrong});

/// What there is to say about one file: mistakes that stop it from being read,
/// and things that can be read but are probably not meant.
({List<Art> arts, List<Remark> remarks}) check(String source) {
  final arts = <Art>[], remarks = <Remark>[], seen = <String>{};
  for (final d in split(source)) {
    final Art art;
    try {
      art = Art.parse(d.text).single;
    } on StickerFormatException catch (e) {
      // At the very end the reader names the line after the last.
      final last = d.text.trimRight().split('\n').length;
      remarks.add((line: d.before + (e.line > last ? last : e.line), text: e.text, problem: e.problem, wrong: true));
      continue;
    }
    arts.add(art);
    void odd(int line, String text, String problem) => remarks.add((line: line, text: text, problem: problem, wrong: false));
    final top = d.before + 1;
    if (!seen.add(art.name)) odd(top, '@${art.name}', 'there are two drawings called "${art.name}"; the last one wins');
    if (art.shapes.isEmpty) odd(top, '@${art.name}', 'nothing is drawn');
    final known = {'calm', ...standardStates.keys, ...art.states, for (final s in art.script.states) s.name};
    for (final (i, raw) in d.text.split('\n').indexed) {
      final line = raw.trim();
      for (final to in _leads(line.split(RegExp(r'\s+')))) {
        if (!known.contains(to)) odd(top + i, line, 'nothing here is called "$to", so it will look calm');
      }
    }
    for (final (:line, :says) in adviceFor(art)) {
      final at = d.text.split('\n').indexWhere((l) => l.trim().split(RegExp(r'\s+')).join(' ').startsWith(line));
      odd(at < 0 ? top : top + at, at < 0 ? '@${art.name}' : d.text.split('\n')[at].trim(), says);
    }
    final box = boundsOf(art.shapes.where((s) => s.kind != ShapeKind.clip));
    if (box != null && (box.r < 0 || box.b < 0 || box.l > art.width || box.t > art.height)) odd(top, '@${art.name}', 'all of it is off the canvas');
  }
  remarks.sort((a, b) => a.line.compareTo(b.line));
  return (arts: arts, remarks: remarks);
}

/// The states that a line sends the sticker to.
Iterable<String> _leads(List<String> t) {
  String? after(String word) {
    final i = t.indexOf(word);
    return i < 0 ? null : t.elementAtOrNull(i + 1);
  }

  return switch (t.first) {
    'start' => t.skip(1),
    'show' => [
      for (var i = 2; i < t.length; i++)
        if (double.tryParse(t.elementAtOrNull(i + 1) ?? '') != null) t[i],
    ],
    'when' => [t.last],
    'state' => [?after('then'), ?after('like')],
    'on' => t.length > 3 && t[t.length - 2] == 'show' ? t.skip(2).take(t.length - 4) : t.skip(2).takeWhile((w) => w != 'do'),
    _ => const [],
  };
}
