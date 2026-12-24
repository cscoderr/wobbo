import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

/// Something went wrong that the person at the keyboard can put right.
class Trouble implements Exception {
  Trouble(this.message);
  final String message;
  @override
  String toString() => message;
}

final _version = RegExp(r'^wobbo-(\d+)\.(\d+)\.(\d+)$');

/// The stickers that come with wobbo, by name, as text. They are those of the
/// app round [from], or else those of the newest wobbo in pub's cache.
Map<String, ({String file, String text})> stock(String from) {
  final assets = _ofApp(from) ?? _ofCache();
  if (assets == null) throw Trouble('Could not find the wobbo package. Run this in a Flutter app, after: flutter pub add wobbo');
  final files = assets.listSync().whereType<File>().where((f) => f.path.endsWith('.sticker')).toList()..sort((a, b) => a.path.compareTo(b.path));
  return {
    for (final f in files)
      for (final d in split(f.readAsStringSync())) d.name: (file: p.basenameWithoutExtension(f.path), text: d.text),
  };
}

Directory? _ofApp(String from) {
  for (var at = Directory(p.absolute(from)); ; at = at.parent) {
    final config = File(p.join(at.path, '.dart_tool', 'package_config.json'));
    if (config.existsSync()) {
      final packages = (jsonDecode(config.readAsStringSync()) as Map)['packages'] as List;
      for (final one in packages.cast<Map>()) {
        if (one['name'] != 'wobbo') continue;
        final assets = Directory(p.join(p.fromUri(config.uri.resolve(one['rootUri'] as String)), 'assets'));
        if (assets.existsSync()) return assets;
      }
    }
    if (at.parent.path == at.path) return null;
  }
}

Directory? _ofCache() {
  final env = Platform.environment;
  final cache = env['PUB_CACHE'] ?? (Platform.isWindows ? p.join(env['LOCALAPPDATA'] ?? '', 'Pub', 'Cache') : p.join(env['HOME'] ?? '', '.pub-cache'));
  final hosted = Directory(p.join(cache, 'hosted', 'pub.dev'));
  if (!hosted.existsSync()) return null;
  int order(Directory d) => _version.firstMatch(p.basename(d.path))!.groups([1, 2, 3]).fold(0, (a, n) => a * 10000 + int.parse(n!));
  final found = hosted.listSync().whereType<Directory>().where((d) => _version.hasMatch(p.basename(d.path))).toList()..sort((a, b) => order(b).compareTo(order(a)));
  return found.isEmpty ? null : Directory(p.join(found.first.path, 'assets'));
}

/// The drawings in a file, each with its own lines and the number of lines
/// before it. What stands before the first one has no name.
List<({String name, String text, int before})> split(String source) {
  final out = <({String name, String text, int before})>[], lines = source.split('\n');
  var from = 0, name = '';
  void close(int to) {
    final text = lines.sublist(from, to).join('\n');
    if (name.isNotEmpty || text.trim().isNotEmpty) out.add((name: name, text: text, before: from));
  }

  for (final (i, raw) in lines.indexed) {
    final line = raw.trim();
    if (!line.startsWith('@')) continue;
    close(i);
    from = i;
    name = line.substring(1).split(RegExp(r'\s+')).first;
  }
  close(lines.length);
  return [
    for (final d in out)
      if (d.name.isNotEmpty || d.text.split('\n').any((l) => l.trim().isNotEmpty && !l.trim().startsWith('#'))) d,
  ];
}
