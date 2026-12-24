# Architecture

## Two packages

| Package | Where | Is |
|---|---|---|
| `wobbo_core` | `core/` | The format in plain Dart: read, write, reshape, save as SVG, and the instructions an AI needs to draw. No Flutter |
| `wobbo` | the root | Widgets: painting, movement, and the ready-made parts. Needs `wobbo_core` |

They are apart so that servers and tools can use the format without Flutter. `pubspec_overrides.yaml` points `wobbo` at `core/` while you work here; it is not published.

## Folders

| | |
|---|---|
| `lib/wobbo.dart` | The public API: only what it exports |
| `lib/src/` | One file for each part |
| `assets/*.sticker` | The stickers, by theme |
| `core/lib/src/` | `art.dart` shapes and parsing, `script.dart` states and moves, `geometry.dart` paths and reshaping, `svg.dart`, `guide.dart` for AI |
| `example/` | A gallery of every part, the Owo home screen, and `lib/bench.dart` for measuring speed |
| `tool/` | Scripts that draw the pictures in `docs/`. Not in git: only on the maintainer's computer |

## From text to screen

1. `Stickers.load()` reads the asset files and keeps each drawing as text, by name.
2. The first `Sticker('mei')` turns that text into an `Art` (core) and then a `Drawing` (`drawing.dart`), which is ready to paint.
3. `StickerLife` (`sticker.dart`) decides how it looks now: state, blink, gaze, hop, and the moves of its parts.
4. `Drawing.paint` paints it. The shapes between two eyes or two parts are recorded once for each look, so a blink replays pictures instead of walking every shape.
5. Each `Sticker` has its own layer, so a blink repaints that sticker and nothing beside it.

`Clock` and `Spring` (`motion.dart`) drive all of it. See [motion.md](features/motion.md).

## Decisions

| Decision | Why |
|---|---|
| Text files, not images, Lottie or Rive | Small, sharp at any size, readable by people and AI, and states can change in code |
| An own spring engine | It can be interrupted without a jump, sleeps when idle, and gives the same frames every time in tests |
| Drawings are parsed on first use | An app shows ten of them, not all |
| A wrong name throws in debug, and is reported once in release | Mistakes show early, and a released app never breaks over a picture |
