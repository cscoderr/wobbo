import 'dart:math' as m;

import 'art.dart';
import 'geometry.dart';

String _n(double v) {
  final s = v.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
  return s == '-0' ? '0' : s;
}

extension SvgPath on Outline {
  String get svg => [
    for (final s in steps)
      switch (s) {
        MoveStep() => 'M${_n(s.x)} ${_n(s.y)}',
        LineStep() => 'L${_n(s.x)} ${_n(s.y)}',
        CubicStep() => 'C${[s.x1, s.y1, s.x2, s.y2, s.x, s.y].map(_n).join(' ')}',
        CloseStep() => 'Z',
      },
  ].join();
}

extension ToSvg on Art {
  /// A standalone picture of one state, looking straight ahead and standing
  /// still.
  ///
  /// [look] turns the eyes, each way from -1 to 1. For other colours or another
  /// outfit, begin with [Art.dressed].
  String toSvg({String mood = 'calm', double border = 0, Spot look = (x: 0, y: 0)}) {
    if (dresses && all.any((s) => s.pick != null || s.color != script.hex(s.color))) return dressed().toSvg(mood: mood, border: border, look: look);
    final rule = script.rule(mood);
    var eye = 0;
    mood = face(mood);
    final box = frameOf(this, mood, border), out = <String>[];
    // Named after the drawing, so that several can share one web page.
    var clips = 0;
    String paint(String what, String c) =>
        '$what="#${c.substring(0, 6)}"${c.length == 8 ? ' $what-opacity="${(int.parse(c.substring(6), radix: 16) / 255).toStringAsFixed(3)}"' : ''}';
    void draw(Shape s) {
      if (!s.shows(mood)) return;
      final d = s.outline.svg;
      switch (s.kind) {
        case ShapeKind.fill:
          out.add('<path d="$d" ${paint('fill', s.color)}/>');
        case ShapeKind.line || ShapeKind.dash:
          out.add(
            '<path d="$d" fill="none" ${paint('stroke', s.color)} stroke-width="${_n(s.width)}"${s.kind == ShapeKind.dash ? ' stroke-dasharray="${_n(s.on)} ${_n(s.off)}"' : ''}/>',
          );
        case ShapeKind.clip:
          final id = '$name-${clips++}';
          out.add('<clipPath id="$id"><path d="$d"/></clipPath><g clip-path="url(#$id)">');
          s.inside.forEach(draw);
          out.add('</g>');
        case ShapeKind.eye:
          final id = '$name-${clips++}', o = s.outline, t = o.c * m.pi / 180;
          final far = m.min(1.0, m.sqrt(look.x * look.x + look.y * look.y)), a = m.atan2(look.y, look.x) - t;
          final px = m.cos(a) * (o.a - s.pupil * .7) * far, py = m.sin(a) * (o.b - s.pupil * .7) * far, u = px + s.pupil * .32, v = py - s.pupil * .36;
          final open = (eye++).isEven ? rule.left ?? 1 : rule.right ?? 1;
          if (open <= .08) {
            final h = o.b * (open < -.08 ? -.42 : .42);
            out.add(
              '<path d="M${_n(-o.a)} 0Q0 ${_n(h * 2)} ${_n(o.a)} 0" transform="translate(${_n(o.x)} ${_n(o.y)}) rotate(${_n(o.c)})" fill="none" stroke="#241a1c" stroke-width="${_n(o.a * .34)}"/>',
            );
            return;
          }
          if (open != 1) out.add('<g transform="translate(${_n(o.x)} ${_n(o.y)}) rotate(${_n(o.c)}) scale(1 ${_n(open)}) rotate(${_n(-o.c)}) translate(${_n(-o.x)} ${_n(-o.y)})">');
          out.add(
            '<clipPath id="$id"><path d="$d"/></clipPath><path d="$d" fill="#fff"/><g clip-path="url(#$id)"><circle cx="${_n(o.x + px * m.cos(t) - py * m.sin(t))}" cy="${_n(o.y + px * m.sin(t) + py * m.cos(t))}" r="${_n(s.pupil)}" fill="#241a1c"/>'
            '<circle cx="${_n(o.x + u * m.cos(t) - v * m.sin(t))}" cy="${_n(o.y + u * m.sin(t) + v * m.cos(t))}" r="${_n(s.pupil * .26)}" fill="#fff"/></g>${open != 1 ? '</g>' : ''}',
          );
      }
    }

    if (border > 0) {
      for (final (w, c) in [(border * 2 + 3.2, '#e2e2e8'), (border * 2, '#fff')]) {
        for (final s in shapes) {
          if ((s.kind != ShapeKind.fill && s.kind != ShapeKind.line) || !s.shows(mood)) continue;
          out.add('<path d="${s.outline.svg}" fill="none" stroke="$c" stroke-width="${_n(w + (s.stroked ? s.width : 0))}"/>');
        }
      }
    }
    shapes.forEach(draw);
    return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="${[box.l, box.t, box.w, box.h].map(_n).join(' ')}" stroke-linecap="round" stroke-linejoin="round">\n${out.join('\n')}\n</svg>\n';
  }
}
