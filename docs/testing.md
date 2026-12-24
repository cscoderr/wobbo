# Testing

```sh
flutter test                              # the package
(cd core && dart test)                    # the format
(cd cli && dart test)                     # the command
(cd example && flutter test)              # the gallery
```

| File | Checks |
|---|---|
| `core/test/core_test.dart` | Reading, writing, reshaping, SVG, scripts, the AI guide |
| `cli/test/cli_test.dart` | Every command, the PNG painter, the preview server |
| `test/drawing_test.dart` | Every drawing in `assets/` can be read, and no name is used twice |
| `test/widgets_test.dart` | Stickers and most parts |
| `test/inputs_test.dart` | Numbers from the app: parts that follow, states they call for |
| `test/speed_test.dart` | Stickers rest when nobody can see them, and come back |
| `test/friendly_test.dart` | Wrong names, empty pages, translated labels, and that `STICKERS.md` is complete |
| `test/letters_test.dart`, `test/sticker_dialog_test.dart`, `test/tour_test.dart` | Those features |

## A new part is tested for

- working, and calling back once;
- being interrupted halfway;
- a small phone with large letters;
- Reduce Motion;
- screen readers;
- going quiet: no more frames once nothing moves.

## Movement

- Stickers never stop blinking, so `pumpAndSettle` waits for ever. Use `pump(const Duration(seconds: 1))`.
- `test/flutter_test_config.dart` loads the stickers before all tests.

## Pictures

The scripts are in `tool/`, which is kept out of git, so only the maintainer has them.

| Picture | Made by |
|---|---|
| `docs/stickers/*.png`, `STICKERS.md` | `flutter test tool/catalogue.dart` |
| The launch film | `tool/film/make.sh`: draws `film.dart` with `sound.py`. Needs ffmpeg and Python with numpy |
| `docs/images/demo.gif` | `tool/demo.dart`: the two commands are at its top. Needs ffmpeg |

`tool/demo.dart` draws the real widgets frame by frame, so it is also a quick way to look at a movement without a phone.

Speed is measured by hand, in profile mode: `flutter run --profile -d macos -t lib/bench.dart` in `example/`.
