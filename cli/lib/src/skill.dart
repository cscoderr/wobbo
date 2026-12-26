import 'package:wobbo_core/wobbo_core.dart';

/// What `wobbo init` writes, for Claude Code, Codex, Cursor and others.
final skillFiles = {'SKILL.md': _skill, 'format.md': _format};

const skillPointer = '''
## Stickers

To draw, change or animate a sticker or mascot with Wobbo, read `.agents/skills/wobbo/SKILL.md` first.
''';

/// The same words the Studio's AI reads, from the format to the examples.
final _format = '# The sticker format\n\n${drawingGuide.substring(drawingGuide.indexOf('A drawing starts with @name'), drawingGuide.indexOf('# Your answer')).trim()}\n';

const _skill = '''
---
name: wobbo
description: Draw and animate stickers, mascots and characters for a Flutter app with Wobbo. Use when someone wants a mascot, an animated character, a sticker, or an illustration for an empty, success or error page, and when a .sticker file has to change.
---

# Stickers with Wobbo

A sticker is a few lines of text in a `.sticker` file. The Flutter package `wobbo` draws it: it blinks, looks at the finger, answers taps and changes state. Do not draw it as SVG, a CustomPainter or a Lottie file.

## The loop

The command is `wobbo`. When it is missing: `dart pub global activate wobbo_cli`.

1. `wobbo list [word]`: is there a ready-made one? `Sticker('panda')` needs no file. `wobbo copy panda pip` copies one to change.
2. `wobbo new pip` starts a small creature, and lists it in pubspec.yaml. `wobbo new pip --from drawing.svg` starts from a drawing.
3. Read `format.md`, next to this file, and change the text.
4. `wobbo check assets/pip.sticker` names every mistake by its line. Fix the warnings too.
5. `wobbo sheet assets/pip.sticker`, then **look at the PNG**: every mood, its moves, each number and each outfit. Fix what looks wrong, and look again. Two or three rounds are usual.

## Make it theirs

- One thing that says who it is does more than "cute": a potted seedling, a chef's hat.
- Turn the moments of the app into states: happy when a task is done, sad when one is late.
- Use the app's colours, and name them with `color`, so that they can change.
- Give a head `follow head 7 5`, and hang earrings, ears and tails with `swing`. It is two lines, and it makes a flat drawing look alive.

## In the app

```dart
await Stickers.load(['assets/pip.sticker']);   // in main, after WidgetsFlutterBinding.ensureInitialized()

final pip = StickerController();
LookAtPointer(
  child: Sticker('pip', size: 120, mood: done ? Mood.happy : Mood.calm, controller: pip, colors: {'fur': brand}, choices: {'hat': 'none'}, inputs: {'charge': 40}),
);
pip.show('dance');
```

To change it later, edit the lines that matter. Do not draw it again.
''';
