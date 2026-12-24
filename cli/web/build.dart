import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

const _sources = ['web/life.dart', 'web/preview.dart', 'web/preview.html'];

/// Which sources the page was built from, for the test that it is not behind.
String sourceHash() => sha256.convert([for (final f in _sources) ...utf8.encode(File(f).readAsStringSync().replaceAll('\r\n', '\n'))]).toString();

/// Puts the preview page into the package: `dart run web/build.dart`, in cli/.
void main() {
  final out = Directory.systemTemp.createTempSync('wobbo'), js = File('${out.path}/preview.js');
  final done = Process.runSync(Platform.resolvedExecutable, ['compile', 'js', '-O2', '--no-source-maps', '-o', js.path, 'web/preview.dart']);
  if (done.exitCode != 0) {
    stderr.write('${done.stdout}${done.stderr}');
    exit(1);
  }
  final script = base64.encode(GZipCodec(level: 9).encode(js.readAsBytesSync()));
  File('lib/src/preview_page.g.dart').writeAsStringSync('''
// Made by `dart run web/build.dart`. Change the files in web/ instead.
const previewSources = '${sourceHash()}';
const previewPage = r\'\'\'
${File('web/preview.html').readAsStringSync()}\'\'\';
const previewScript =
    '$script';
''');
  out.deleteSync(recursive: true);
}
