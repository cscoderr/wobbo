# The `wobbo` command

`cli/`, on pub.dev as `wobbo_cli`. Plain Dart on top of `wobbo_core`: it must run without Flutter.

| File | What it does |
|---|---|
| `lib/src/run.dart` | The commands and their options. Exit codes: 0 fine, 1 something is wrong, 64 wrong use |
| `lib/src/stock.dart` | Finds the ready-made stickers: those of the app's own wobbo, or of the newest in pub's cache |
| `lib/src/check.dart` | Mistakes from `Art.parse`, one for each drawing, and warnings of its own |
| `lib/src/pose.dart` | Moves the parts of a drawing to where inputs, time and the eyes put them. Loose parts hang still |
| `lib/src/skill.dart` | What `wobbo init` writes for coding agents. Its `format.md` is cut from `drawingGuide`, so there is one text for both |
| `lib/src/picture.dart` | Paints the SVG of `toSvg` as a PNG. It reads only what `toSvg` writes: a new kind of tag there needs adding here |
| `lib/src/preview.dart` | The local server behind `wobbo preview` |
| `web/` | The preview page. `life.dart` repeats the motion of `StickerLife`, so keep its numbers the same |

After changing `web/`, or raising `wobbo_core`, run `dart run web/build.dart` in `cli/`: it compiles the page into `lib/src/preview_page.g.dart`, which is what gets published. A test fails when `web/` is ahead of it.

`cli/pubspec_overrides.yaml` points at the local `core/`, and is not published.

The version is written twice: in `pubspec.yaml` and in `run.dart`. A test compares them.
