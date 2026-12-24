import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wobbo/wobbo.dart';

void main() {
  String problem(String s) {
    try {
      Drawing.parse(s);
    } on StickerFormatException catch (e) {
      return '${e.line}: ${e.problem}';
    }
    return 'fine';
  }

  test('reads a drawing', () {
    final d = Drawing.parse('# hi\n@egg 120 60\nf ff0000 E 60,30 40 20 0\n?sad s 000000 4 L 0,0 10,10\neye 60,30 9,12 0 6').single;
    expect((d.name, d.width, d.height), ('egg', 120, 60));
    expect(d.moods, {'sad'});
    expect(d.bounds.contains(const Offset(60, 30)), true);
  });

  test('colours may carry an alpha', () async {
    final rec = ui.PictureRecorder();
    Drawing.parse('@a\nf ff000080 R 0,0 9 9').single.paint(Canvas(rec));
    final pixel = (await (await rec.endRecording().toImage(1, 1)).toByteData(format: ui.ImageByteFormat.rawStraightRgba))!;
    expect(pixel.getUint32(0), 0xFF000080);
  });

  test('says which line is wrong, and why', () {
    expect(problem('f ff0000 E 1,1 1 1'), startsWith('1: start a drawing'));
    expect(problem('@a\nf red E 1,1 1 1'), startsWith('2: "red" is not a colour'));
    expect(problem('@a\nf ff0000 Q 1,1 1 1'), contains('"Q" is not one of'));
    expect(problem('@a\nf ff0000 S 1,1 2,2'), contains('at least 3 points'));
    expect(problem('@a\nf ff0000 S 1,1 2,2 3'), contains('points as x,y'));
    expect(problem('@a\nf ff0000 S 1,1 2,2 3,x'), contains('"x" is not a number'));
    expect(problem('@a\nf'), contains('missing'));
    expect(problem('@a\nclip E 1,1 1 1\nf ff0000 E 1,1 1 1'), contains('missing its endclip'));
    expect(problem('@a\nendclip'), contains('without a clip'));
    expect(problem('@a\nclip E 1,1 1 1\neye 1,1 1,1 0 1\nendclip'), contains('cannot be clipped'));
    expect(problem('@a\nd 000000 3 0 0 L 0,0 9,9'), contains('above 0'));
    expect(problem('@a 0 9'), contains('two numbers'));
    expect(problem('@a\nblob 3'), contains('"blob"'));
  });

  test('nothing in the package is broken or doubled', () {
    final names = [for (final f in Stickers.files) ...Drawing.parse(File('assets/$f.sticker').readAsStringSync()).map((d) => d.name)];
    expect(names.toSet().length, names.length);
    expect(names.length, greaterThan(30));
  });

  test('pictures for the editor to match', () async {
    final out = Platform.environment['PICTURES'];
    if (out == null) return;
    for (final f in [for (final f in Stickers.files) 'assets/$f.sticker']) {
      for (final d in Drawing.parse(File(f).readAsStringSync())) {
        for (final mood in d.moods.isEmpty ? {'calm'} : d.moods) {
          final rec = ui.PictureRecorder(), c = Canvas(rec)..drawColor(const Color(0xFFFFFFFF), BlendMode.src);
          c.translate(30, 30);
          d.paint(c, mood: mood, gaze: .6, reach: .7, blink: .1, border: 6);
          final image = await rec.endRecording().toImage(360, 360);
          File('$out/${d.name}-$mood.png').writeAsBytesSync((await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
        }
      }
    }
  });
}
