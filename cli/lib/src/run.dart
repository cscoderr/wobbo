import 'dart:async';
import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:path/path.dart' as p;
import 'package:wobbo_core/wobbo_core.dart';
import 'package:yaml/yaml.dart';
import 'package:yaml_edit/yaml_edit.dart';

import 'check.dart';
import 'picture.dart';
import 'pose.dart';
import 'preview.dart';
import 'sheet.dart';
import 'skill.dart';
import 'starter.dart';
import 'stock.dart';

const version = '0.2.0';

/// Runs one command in [folder] and returns the exit code: 0 when all is well,
/// 1 when something is wrong, 64 when the command itself is.
Future<int> runWobbo(List<String> args, {String? folder, StringSink? out, StringSink? err}) async {
  out ??= stdout;
  err ??= stderr;
  final desk = _Desk(folder ?? Directory.current.path, out);
  final runner = _Runner('wobbo', 'Start, check, preview and export animated stickers for Flutter.', out)
    ..argParser.addFlag('version', negatable: false, help: 'Print the version.')
    ..addCommand(_List(desk))
    ..addCommand(_New(desk))
    ..addCommand(_Copy(desk))
    ..addCommand(_Check(desk))
    ..addCommand(_Preview(desk))
    ..addCommand(_Export(desk))
    ..addCommand(_Sheet(desk))
    ..addCommand(_Init(desk));
  try {
    final asked = runner.parse(args);
    if (asked.flag('version')) {
      out.writeln('wobbo $version');
      return 0;
    }
    return await runner.runCommand(asked) ?? 0;
  } on UsageException catch (e) {
    err.writeln('${e.message}\n\n${e.usage}');
    return 64;
  } on Trouble catch (e) {
    err.writeln(e.message);
    return 1;
  } on FileSystemException catch (e) {
    err.writeln('${e.message}: ${e.path}${e.osError == null ? '' : ' (${e.osError!.message})'}');
    return 1;
  }
}

class _Runner extends CommandRunner<int> {
  _Runner(super.name, super.description, this.out);
  final StringSink out;
  @override
  void printUsage() => out.writeln(usage);
}

class _Desk {
  _Desk(this.folder, this.out);
  final String folder;
  final StringSink out;
  void say(Object line) => out.writeln(line);
  String at(String path) => p.normalize(p.join(folder, path));
  String near(String path) => p.isWithin(folder, path) ? p.relative(path, from: folder) : path;
}

abstract class _Command extends Command<int> {
  _Command(this.desk);
  final _Desk desk;
  @override
  void printUsage() => desk.say(usage);
  List<String> get rest => argResults!.rest;

  /// The only sticker asked for: `pip.sticker`, or the name of a ready-made one.
  /// [name] picks one from a file that holds several.
  Art one(String what, String? name) {
    final file = File(desk.at(what));
    if (!what.endsWith('.sticker')) {
      final text = _readyMade(what).text;
      return Art.parse(text).single;
    }
    final arts = read(file);
    if (name == null && arts.length > 1) usageException('$what holds ${arts.length} stickers. Pick one with --name: ${arts.map((a) => a.name).join(', ')}');
    return arts.where((a) => name == null || a.name == name).lastOrNull ?? (throw Trouble('$what has no sticker called "$name".'));
  }

  List<Art> read(File file) {
    if (!file.existsSync()) throw Trouble('There is no file ${desk.near(file.path)}');
    final (:arts, :remarks) = check(file.readAsStringSync());
    final wrong = remarks.where((r) => r.wrong);
    if (wrong.isNotEmpty) throw Trouble(wrong.map((r) => _line(desk.near(file.path), r)).join('\n'));
    if (arts.isEmpty) throw Trouble('${desk.near(file.path)} has no stickers in it.');
    return arts;
  }

  ({String file, String text}) _readyMade(String name) {
    final all = stock(desk.folder);
    return all[name] ?? (throw Trouble('Wobbo has no sticker called "$name".${_like(name, all.keys)}'));
  }

  static String _like(String name, Iterable<String> all) {
    final near = all.where((n) => n.contains(name) || name.contains(n)).take(6);
    return near.isEmpty ? ' See them all with: wobbo list' : ' Did you mean ${near.join(', ')}?';
  }
}

String _line(String file, Remark r) => '$file:${r.line}: ${r.wrong ? 'error' : 'warning'}: ${r.problem}\n    ${r.text}';

class _List extends _Command {
  _List(super.desk);
  @override
  String get name => 'list';
  @override
  String get description => 'List the ready-made stickers, or those with a word in their name.';
  @override
  String get invocation => 'wobbo list [word]';
  @override
  int run() {
    if (rest.length > 1) usageException('Give one word, or none.');
    final word = rest.firstOrNull?.toLowerCase() ?? '', shelves = <String, List<String>>{};
    stock(desk.folder).forEach((name, s) {
      if (name.contains(word) || s.file == word) (shelves[s.file] ??= []).add(name);
    });
    if (shelves.isEmpty) throw Trouble('No ready-made sticker has "$word" in its name.');
    shelves.forEach((file, names) => desk.say('$file: ${names.join(', ')}'));
    return 0;
  }
}

abstract class _Making extends _Command {
  _Making(super.desk) {
    argParser
      ..addOption('out', abbr: 'o', valueHelp: 'file', help: 'Where to write it.', defaultsTo: 'assets/<name>.sticker')
      ..addFlag('force', abbr: 'f', negatable: false, help: 'Replace a file that is there.');
  }

  int make(String name, String text) {
    if (!RegExp(r'^[a-z][a-z0-9_]*$').hasMatch(name)) usageException('"$name" cannot be a name. Use small letters, digits and _, like red_panda.');
    final path = argResults!.option('out')!.replaceAll('<name>', name);
    if (!path.endsWith('.sticker')) usageException('The file should end in .sticker');
    final file = File(desk.at(path));
    if (file.existsSync() && !argResults!.flag('force')) throw Trouble('${desk.near(file.path)} is there already. Choose another name, or use --force to replace it.');
    file
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(text);
    desk.say('Wrote ${desk.near(file.path)}');
    final listed = _list(file);
    if (listed != null) {
      desk
        ..say(listed.added ? 'Added it to the assets in pubspec.yaml' : 'pubspec.yaml lists it already')
        ..say('')
        ..say('In main, before runApp:')
        ..say("  WidgetsFlutterBinding.ensureInitialized();")
        ..say("  await Stickers.load(['${listed.asset}']);")
        ..say('Then anywhere:')
        ..say("  Sticker('$name', size: 120)");
    }
    desk
      ..say('')
      ..say('See it move while you edit: wobbo preview ${desk.near(file.path)}');
    return 0;
  }

  /// Lists [file] in the app's pubspec, or does nothing outside a Flutter app.
  ({String asset, bool added})? _list(File file) {
    final spec = File(desk.at('pubspec.yaml'));
    if (!spec.existsSync() || !p.isWithin(desk.folder, file.path)) return null;
    final text = spec.readAsStringSync(), asset = p.split(p.relative(file.path, from: desk.folder)).join('/');
    final Object? yaml;
    try {
      yaml = loadYaml(text);
    } on YamlException {
      return null;
    }
    if (yaml is! Map || (yaml['dependencies'] is! Map) || !(yaml['dependencies'] as Map).containsKey('flutter')) return null;
    final flutter = yaml['flutter'], assets = flutter is Map ? flutter['assets'] : null;
    if (assets is List) {
      final paths = [for (final a in assets) '${a is Map ? a['path'] : a}'];
      if (paths.contains(asset) || paths.contains('${p.posix.dirname(asset)}/')) return (asset: asset, added: false);
    }
    final edit = YamlEditor(text);
    if (assets is List) {
      edit.appendToList(['flutter', 'assets'], asset);
    } else if (flutter is Map) {
      edit.update(['flutter', 'assets'], [asset]);
    } else {
      edit.update(
        ['flutter'],
        {
          'assets': [asset],
        },
      );
    }
    spec.writeAsStringSync('$edit');
    return (asset: asset, added: true);
  }
}

class _New extends _Making {
  _New(super.desk) {
    argParser.addOption('from', valueHelp: 'drawing.svg', help: 'Begin with an SVG, as Figma or Illustrator save it. Its named groups become parts.');
  }
  @override
  String get name => 'new';
  @override
  String get description => 'Start a sticker of your own, from a small creature that waves.';
  @override
  String get invocation => 'wobbo new <name>';
  @override
  int run() {
    if (rest.length != 1) usageException('Give the sticker a name.');
    final from = argResults!.option('from'), name = rest.single;
    if (from == null) return make(name, starter(name));
    final file = File(desk.at(from));
    if (!file.existsSync()) throw Trouble('There is no file ${desk.near(file.path)}');
    final ({Art art, List<String> notes}) got;
    try {
      got = artFromSvg(file.readAsStringSync(), name: name);
    } on FormatException catch (e) {
      throw Trouble('$from: ${e.message}');
    }
    final done = make(name, got.art.write()), parts = got.art.script.parts;
    desk.say(
      '${got.art.shapes.length} shapes${parts.isEmpty ? '. Name a group in your drawing app and it becomes a part that can move' : ', and these parts: ${parts.map((p) => p.name).join(', ')}'}',
    );
    for (final n in got.notes) {
      desk.say('Note: $n');
    }
    return done;
  }
}

class _Copy extends _Making {
  _Copy(super.desk);
  @override
  String get name => 'copy';
  @override
  String get description => 'Copy a ready-made sticker into your app, to change it.';
  @override
  String get invocation => 'wobbo copy <sticker> [new name]';
  @override
  int run() {
    if (rest.isEmpty || rest.length > 2) usageException('Say which sticker, and what to call yours.');
    final from = rest.first, to = rest.elementAtOrNull(1) ?? 'my_$from', text = _readyMade(from).text.trimRight();
    return make(to, '${text.replaceFirst('@$from', '@$to')}\n');
  }
}

class _Check extends _Command {
  _Check(super.desk);
  @override
  String get name => 'check';
  @override
  String get description => 'Find mistakes in .sticker files. Without names, checks every one under this folder.';
  @override
  String get invocation => 'wobbo check [files]';
  @override
  int run() {
    final files = rest.isEmpty ? _all(Directory(desk.folder)).toList() : [for (final f in rest) File(desk.at(f))];
    files.sort((a, b) => a.path.compareTo(b.path));
    if (files.isEmpty) throw Trouble('There are no .sticker files here.');
    var stickers = 0, wrong = 0, odd = 0;
    for (final f in files) {
      final path = desk.near(f.path);
      if (!f.existsSync()) throw Trouble('There is no file $path');
      final (:arts, :remarks) = check(f.readAsStringSync());
      stickers += arts.length;
      for (final r in remarks) {
        r.wrong ? wrong++ : odd++;
        desk.say(_line(path, r));
      }
    }
    String many(int n, String what) => '$n $what${n == 1 ? '' : 's'}';
    desk.say('${many(stickers, 'sticker')} in ${many(files.length, 'file')}: ${wrong + odd == 0 ? 'all good' : '${many(wrong, 'error')}, ${many(odd, 'warning')}'}');
    return wrong > 0 ? 1 : 0;
  }

  static Iterable<File> _all(Directory folder) sync* {
    for (final e in folder.listSync(followLinks: false)) {
      final name = p.basename(e.path);
      if (e is File && name.endsWith('.sticker')) yield e;
      if (e is Directory && !name.startsWith('.') && name != 'build' && name != 'node_modules') yield* _all(e);
    }
  }
}

class _Preview extends _Command {
  _Preview(super.desk) {
    argParser
      ..addOption('port', abbr: 'p', defaultsTo: '4040', help: 'The port to use; another free one when it is taken.')
      ..addFlag('open', defaultsTo: true, help: 'Open the browser.');
  }
  @override
  String get name => 'preview';
  @override
  String get description => 'Show a sticker moving in the browser, and again each time you save it.';
  @override
  String get invocation => 'wobbo preview <file, or the name of a ready-made sticker>';
  @override
  Future<int> run() async {
    if (rest.length != 1) usageException('Say what to show: a .sticker file, or the name of a ready-made sticker.');
    final port = int.tryParse(argResults!.option('port')!);
    if (port == null || port < 0 || port > 65535) usageException('A port is a number up to 65535.');
    final what = rest.single, file = File(desk.at(what)), own = what.endsWith('.sticker');
    if (own && !file.existsSync()) throw Trouble('There is no file ${desk.near(file.path)}');
    final text = own ? '' : _readyMade(what).text;
    final page = await Preview.start(title: own ? desk.near(file.path) : what, read: own ? file.readAsStringSync : () => text, port: port);
    desk.say('${page.address}  (Ctrl+C to stop)');
    if (argResults!.flag('open')) unawaited(_open(page.address));
    await ProcessSignal.sigint.watch().first;
    await page.stop();
    return 0;
  }

  static Future<void> _open(String address) async {
    final (command, args) = switch (Platform.operatingSystem) {
      'macos' => ('open', [address]),
      'windows' => ('cmd', ['/c', 'start', '', address]),
      _ => ('xdg-open', [address]),
    };
    try {
      await Process.run(command, args);
    } on ProcessException {
      // The address is on screen.
    }
  }
}

class _Export extends _Command {
  _Export(super.desk) {
    argParser
      ..addOption('out', abbr: 'o', valueHelp: 'file', help: 'A .png or .svg file.', defaultsTo: '<name>.png')
      ..addOption('name', abbr: 'n', help: 'Which sticker, in a file with several.')
      ..addOption('mood', abbr: 'm', help: 'Such as happy, or a state of its own.')
      ..addMultiOption('wear', valueHelp: 'choice=look', help: 'Pick a look for one of its choices, such as hat=beret.')
      ..addMultiOption('set', valueHelp: 'input=number', help: 'Set a number it follows, such as charge=40.')
      ..addOption('at', defaultsTo: '0', valueHelp: 'seconds', help: 'How far into its moves.')
      ..addOption('size', abbr: 's', defaultsTo: '512', help: 'Width of the PNG in pixels.')
      ..addOption('border', defaultsTo: '9', help: 'Width of the white border; 0 for none.')
      ..addOption('background', valueHelp: 'RRGGBB', help: 'A colour behind the PNG. Without it, see-through.');
  }
  @override
  String get name => 'export';
  @override
  String get description => 'Save a sticker as a PNG or SVG picture.';
  @override
  String get invocation => 'wobbo export <file, or the name of a ready-made sticker>';

  double number(String option, double low, double high) {
    final v = double.tryParse(argResults!.option(option)!);
    return v != null && v >= low && v <= high ? v : usageException('--$option is a number from ${low.round()} to ${high.round()}.');
  }

  @override
  int run() {
    if (rest.length != 1) usageException('Say what to export: a .sticker file, or the name of a ready-made sticker.');
    final size = number('size', 8, 4096).round(), border = number('border', 0, 60), at = number('at', 0, 3600), mood = argResults!.option('mood');
    final art = one(rest.single, argResults!.option('name')), path = argResults!.option('out')!.replaceAll('<name>', art.name), inputs = <String, double>{};
    for (final s in argResults!.multiOption('set')) {
      final [name, ...value] = s.split('=');
      final v = double.tryParse(value.join('='));
      if (v == null || !v.isFinite) usageException('Write --set as input=number.');
      if (art.script.input(name) == null) {
        throw Trouble('"${art.name}" has no input called "$name".${art.script.inputs.isEmpty ? '' : ' It has ${art.script.inputs.map((i) => i.name).join(', ')}.'}');
      }
      inputs[name] = v;
    }
    final choices = <String, String>{};
    for (final s in argResults!.multiOption('wear')) {
      final [name, ...look] = s.split('=');
      final choice = art.script.choice(name);
      if (choice == null || !choice.options.contains(look.join('='))) {
        throw Trouble(
          '"${art.name}" cannot wear "$s".${art.script.choices.isEmpty ? ' It has no choices.' : ' It has ${art.script.choices.map((c) => '${c.name}=${c.options.join('|')}').join(', ')}.'}',
        );
      }
      choices[name] = look.join('=');
    }
    if (mood != null && mood != 'calm' && !art.states.contains(mood)) throw Trouble('"${art.name}" has no state called "$mood". It has ${{'calm', ...art.states}.join(', ')}.');
    final back = argResults!.option('background'), ground = back == null ? null : int.tryParse(back.replaceFirst('#', ''), radix: 16);
    if (back != null && (ground == null || back.replaceFirst('#', '').length != 6)) usageException('Write --background as RRGGBB, like 1b1b20.');
    final posed = pose(art, mood: mood, inputs: inputs, choices: choices, at: at), svg = posed.art.toSvg(mood: posed.mood, border: border), file = File(desk.at(path));
    switch (p.extension(path)) {
      case '.svg':
        file
          ..parent.createSync(recursive: true)
          ..writeAsStringSync(svg);
      case '.png':
        final box = frameOf(posed.art, posed.mood, border), tall = (size * box.h / box.w).round();
        final picture = Picture(size, tall, ground)..draw(svg, 0, 0, size.toDouble(), tall.toDouble());
        file
          ..parent.createSync(recursive: true)
          ..writeAsBytesSync(picture.png());
      default:
        usageException('The file should end in .png or .svg');
    }
    desk.say('Wrote ${desk.near(file.path)}');
    return 0;
  }
}

class _Sheet extends _Command {
  _Sheet(super.desk) {
    argParser
      ..addOption('out', abbr: 'o', valueHelp: 'file', help: 'A .png file.', defaultsTo: '<name>_sheet.png')
      ..addOption('name', abbr: 'n', help: 'Which sticker, in a file with several.');
  }
  @override
  String get name => 'sheet';
  @override
  String get description => 'Draw one picture of a sticker at several sizes, in every mood, moving, and at several values of each input.';
  @override
  String get invocation => 'wobbo sheet <file, or the name of a ready-made sticker>';
  @override
  int run() {
    if (rest.length != 1) usageException('Say what to draw: a .sticker file, or the name of a ready-made sticker.');
    final art = one(rest.single, argResults!.option('name')), path = argResults!.option('out')!.replaceAll('<name>', art.name);
    if (p.extension(path) != '.png') usageException('The file should end in .png');
    final (:picture, :rows) = sheet(art);
    final file = File(desk.at(path));
    file
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(picture.png());
    desk.say('Wrote ${desk.near(file.path)}. From the top:');
    for (final row in rows) {
      desk.say('  $row');
    }
    return 0;
  }
}

class _Init extends _Command {
  _Init(super.desk) {
    argParser.addFlag('force', abbr: 'f', negatable: false, help: 'Replace a guide that was changed.');
  }
  @override
  String get name => 'init';
  @override
  String get description => 'Teach the coding agents in this project to draw and animate stickers.';
  @override
  String get invocation => 'wobbo init';
  @override
  int run() {
    if (rest.isNotEmpty) usageException('It needs no names.');
    var kept = false;
    for (final home in const ['.claude', '.agents']) {
      for (final MapEntry(key: name, value: text) in skillFiles.entries) {
        final file = File(desk.at(p.join(home, 'skills', 'wobbo', name))), was = file.existsSync() ? file.readAsStringSync() : null;
        if (was != null && was != text && !argResults!.flag('force')) {
          kept = true;
          desk.say('Kept ${desk.near(file.path)}, which is different');
          continue;
        }
        file
          ..parent.createSync(recursive: true)
          ..writeAsStringSync(text);
        if (was != text) desk.say('Wrote ${desk.near(file.path)}');
      }
    }
    final agents = File(desk.at('AGENTS.md')), was = agents.existsSync() ? agents.readAsStringSync() : '';
    if (!was.contains('skills/wobbo')) {
      agents.writeAsStringSync('${was.isEmpty ? '' : '${was.trimRight()}\n\n'}$skillPointer');
      desk.say('${was.isEmpty ? 'Wrote' : 'Added a line to'} AGENTS.md');
    }
    if (kept) desk.say('To replace those: wobbo init --force');
    desk
      ..say('')
      ..say('Now ask your agent, for example:')
      ..say('  Make a sticker for our plant app: a small round dragon with a seedling. Happy when a')
      ..say('  task is done, asleep at night. Put it on the empty page.');
    return 0;
  }
}
