import 'dart:convert';
import 'dart:js_interop';

import 'package:web/web.dart';
import 'package:wobbo_core/wobbo_core.dart';

import 'life.dart';

HTMLElement _at(String id) => document.getElementById(id)! as HTMLElement;

/// What `wobbo preview` shows. The file comes from the command, and comes again
/// each time it is saved.
void main() {
  final lives = <Life>[], stage = _at('stage'), values = <String, double>{};
  var arts = <Art>[];
  String? shown;

  void all(void Function(Life) act) => lives.forEach(act);

  HTMLButtonElement button(String text, void Function() act) => HTMLButtonElement()
    ..type = 'button'
    ..textContent = text
    ..onclick = ((Event _) => act()).toJS;

  void mark() {
    final state = lives.first.state, chips = _at('states').children;
    for (var i = 0; i < chips.length; i++) {
      chips.item(i)!.setAttribute('aria-pressed', '${chips.item(i)!.textContent == state}');
    }
  }

  void fill(String id, Iterable<HTMLElement> children) {
    final box = _at(id)..textContent = '';
    for (final c in children) {
      box.append(c);
    }
    (box.closest('section')! as HTMLElement).hidden = (box.childElementCount == 0).toJS;
  }

  void show(Art art) {
    final same = art.name == shown, state = same && lives.isNotEmpty ? lives.first.state : null;
    if (!same) values.clear();
    shown = art.name;
    if (lives.isEmpty) {
      for (final size in [340, 96, 48, 28]) {
        final host = HTMLDivElement()..className = size == 340 ? 'big' : 'small';
        if (size != 340) host.style.width = '${size}px';
        (size == 340 ? stage : _at('sizes')).append(host);
        lives.add(Life(host, art));
      }
      Life.all.addAll(lives);
      lives.first
        ..onState = ((_) => mark())
        ..host.onclick = ((Event _) => all((l) => l.fire('tap'))).toJS;
    } else {
      all((l) => l.show(art));
    }
    values.removeWhere((name, _) => art.script.input(name) == null);
    values.forEach((name, v) => all((l) => l.set(name, v)));
    if (state != null && {'calm', ...art.states}.contains(state)) all((l) => l.go(state));

    fill('states', [
      for (final s in {'calm', ...art.states}) button(s, () => all((l) => l.go(s))),
    ]);
    fill('events', [
      for (final e in {'tap', for (final t in art.script.triggers) t.event}) button(e, () => all((l) => l.fire(e))),
    ]);
    fill('shows', [for (final s in art.script.shows) button(s.name, () => all((l) => l.perform(s.name)))]);
    fill('choices', [
      for (final c in art.script.choices)
        () {
          final box = HTMLDivElement()
            ..className = 'chips'
            ..setAttribute('role', 'group')
            ..setAttribute('aria-label', c.name)
            ..append(document.createElement('span')..textContent = c.name);
          for (final o in c.options) {
            final b = button(o, () {
              all((l) => l.choose(c.name, o));
              for (var i = 1; i < box.children.length; i++) {
                box.children.item(i)!.setAttribute('aria-pressed', '${box.children.item(i)!.textContent == o}');
              }
            });
            box.append(b..setAttribute('aria-pressed', '${o == (lives.first.chosen(c.name) ?? c.options.first)}'));
          }
          return box;
        }(),
    ]);
    fill('acts', [for (final a in Act.values) button(a.name, () => all((l) => l.play(a)))]);
    fill('inputs', [
      for (final i in art.script.inputs)
        () {
          final low = i.from < i.to ? i.from : i.to, high = i.from < i.to ? i.to : i.from, start = values[i.name] ?? i.start;
          String text(double v) => v.toStringAsFixed(high - low < 20 && v != v.roundToDouble() ? 1 : 0);
          final said = document.createElement('output')..textContent = text(start);
          final slider = HTMLInputElement()
            ..type = 'range'
            ..min = '$low'
            ..max = '$high'
            ..step = high - low < 20 ? '0.1' : '1'
            ..value = '$start';
          slider.oninput = ((Event _) {
            final v = values[i.name] = double.parse(slider.value);
            said.textContent = text(v);
            all((l) => l.set(i.name, v));
          }).toJS;
          return HTMLLabelElement()
            ..append(document.createElement('span')..textContent = i.name)
            ..append(slider)
            ..append(said);
        }(),
    ]);
    fill('names', [
      if (arts.length > 1)
        for (final a in arts) button(a.name, () => show(a))..setAttribute('aria-pressed', '${a.name == art.name}'),
    ]);
    mark();
    _at('panel').hidden = false.toJS;
  }

  final source = EventSource('/changes');
  source.onmessage = ((MessageEvent e) {
    final news = jsonDecode((e.data! as JSString).toDart) as Map;
    _at('file').textContent = document.title = news['title'] as String;
    final remarks = news['remarks'] as List;
    _at('remarks')
      ..textContent = ''
      ..hidden = remarks.isEmpty.toJS;
    for (final r in remarks) {
      _at('remarks').append(document.createElement('p')..textContent = '$r');
    }
    arts = Art.parse(news['text'] as String);
    // With a mistake in it, the last good drawing stays.
    final next = arts.where((a) => a.name == shown).firstOrNull ?? (remarks.isEmpty || shown == null ? arts.firstOrNull : null);
    if (next != null) show(next);
    _at('live').textContent = 'Follows the file';
  }).toJS;
  source.onerror = ((Event _) => _at('live').textContent = 'Stopped. Run wobbo preview again.').toJS;

  document
    ..onpointermove = ((PointerEvent e) {
      all((l) => l.look(e.atX, e.atY));
      Life.wake();
    }).toJS
    ..documentElement!.addEventListener(
      'pointerleave',
      ((Event _) {
        all((l) => l.lookAhead());
        Life.wake();
      }).toJS,
    );
  window.onresize = ((Event _) => all((l) => l.size())).toJS;
  _at('dark').onclick = ((Event _) => _at('dark').setAttribute('aria-pressed', '${document.body!.classList.toggle('dark')}')).toJS;
}
