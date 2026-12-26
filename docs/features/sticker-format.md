# The sticker format

Every drawing is a few lines of text. [FORMAT.md](../../FORMAT.md) is the full reference; this page is about working on it.

## Add a sticker to the package

1. Put it in the fitting file in `assets/`, starting with `@name`. Names are unique across all files.
2. Draw back to front. Give a character `?calm`, `?happy` and `?sad` mouths. The other states come from its eyes.
3. Run `flutter test`: it reads every drawing and finds broken or doubled ones.
4. Run `flutter test tool/catalogue.dart`, which redraws `docs/stickers/` and `STICKERS.md`.
5. Look at it small and large, in several states, on a dark and a light background.

A new file also needs a line in `pubspec.yaml`, in `Stickers.files` and in the titles in `tool/catalogue.dart`.

## `wobbo_core`

```dart
final art = Art.parse(text).first;
print(art.write());
print(art.toSvg(mood: 'happy'));
```

| | |
|---|---|
| `Art`, `Shape`, `Outline`, `Knot` | A drawing as data you can change |
| `Script`, `Part`, `Track`, `StateRule`, `Trigger` | States, moves, and what leads where |
| `Input`, `Tie`, `When` | Numbers from the app, the parts that follow them, and the states they call for |
| `Follow`, `Swing`, `Dye`, `Choice`, `Show`, `Bits` | Depth, loose parts, named colours, outfits, little plays, and what flies off |
| `Art.dressed` | One look of it: only the shapes that are worn, and every colour as a number. Everything that paints begins with this |
| `bitsAt` | Where the hearts and tears are at one moment. Always the same for the same time |
| `ReadyMove` | Twelve moves to put on a part: wave, giggle, sneeze, melt and so on |
| `adviceFor` | What would make its movement better. `wobbo check` and the Studio show it |
| `artFromSvg` | Turns an SVG into a drawing, with its named groups as parts |
| `Shape.transform` | Sizes, mirrors, turns and moves a shape |
| `toSvg` | One state, standing still |
| `drawingGuide`, `drawingRequest` | What to tell an AI so that it can draw in this format |
| `drawingIn`, `drawingSoFar` | Finds the drawing in its answer, whole or half-written |

## Rules

- Reading and writing again changes nothing. A new kind of line needs both, a test, and a row in `FORMAT.md`.
- `Shape.color` may be a name. Ask `Script.hex`, or use `Art.dressed`.
- `artFromSvg` leaves out words, pictures, masks and holes, turns a gradient into one colour, and says so.
- `adviceFor` has to stay quiet about good drawings: run `wobbo check` on `assets/` after a change.
- A mistake throws `StickerFormatException` with the line number and what is wrong.
- `guide_examples.dart` holds copies of real drawings. A test keeps them the same as the assets, so change both.
- No clips inside clips, and no eyes inside a clip.
- The white border follows the shapes by itself. Never draw it.

## Code and tests

`core/lib/src/`. Tests: `core/test/core_test.dart`, `core/test/alive_test.dart`, `test/drawing_test.dart`.
