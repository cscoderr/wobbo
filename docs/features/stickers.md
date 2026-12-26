# Stickers

Characters and things, drawn from a name. They blink, look at the finger, answer taps, and change state.

## Use

```dart
await Stickers.load(['assets/my_goat.sticker']);   // before runApp; your own files are optional

final cat = StickerController();
LookAtPointer(
  child: Sticker('cat', size: 120, mood: Mood.happy, controller: cat, onTap: () {}, onState: print),
);
cat.go(Mood.surprised);
cat.fire('dinner');
cat.play(Act.spin);

Sticker('battery', inputs: {'charge': 40});   // or controller.set('charge', 40)
Sticker('fox', colors: {'fur': Colors.teal}, choices: {'hat': 'beret'});   // or controller.choose('hat', 'beret')
dj.show('drop');   // a play of a few seconds
```

## Pieces

| | |
|---|---|
| `Sticker(name)` | The widget. `size` is the width; the height follows the drawing |
| `Sticker.drawing(...)` | Shows a `Drawing` of your own, without registering a name |
| `Mood` | The states every character with eyes knows: calm, happy, sad, angry, surprised, sleepy, asleep, wink, laugh |
| `StickerController` | `go`, `fire`, `play`, `show`, `showing`, `set`, `value`, `choose`, `chosen`, `cheer`, `jump`, `shake`, `blink`, and the current `state` |
| `LookAtPointer` | Everything below it watches the finger or the mouse. A sticker's own `lookAt` wins |
| `Stickers` | `load`, `add`, `find`, `names`, `files`, `strict` |
| `StickerLife` | The same life, for a painter of your own |

## Rules

- Without a `mood`, a sticker begins where its drawing says, or calm. Setting `mood` later goes there.
- `onState` tells of changes the sticker makes by itself, by a tap or through its controller, not of a `mood` you set.
- A drawing that answers taps in its own way does not hop as well.
- `inputs` go to their new value on a spring (.5, .8), and stay inside their range. Tied parts keep following under Reduce Motion and with `moves: false`: they show something, they do not decorate.
- While a `when` line is true, its state is home: `then` and `on` lines that lead to the starting state lead there. A `mood` or `go` of your own wins until the next change.
- `follow` parts lean on a spring (.42, .72) and `swing` parts hang on one (.55, .22). The numbers are in `sticker.dart` and `Swing`, and again in `cli/web/life.dart` and the Studio's `landing/life.dart`. `drawing.dart` works out how far a loose part is pulled.
- `colors` and `choices` give a dressed copy of the drawing (`Drawing.dressed`), and each drawing keeps its last 24. So a colour that changes in every frame is slow: do not animate one.
- A show remembers the state it began in. A tap, a `go`, a `mood` or a `when` line that changes ends it.
- `bits` are drawn from one small image for each kind, in one call. Under Reduce Motion they hang still, and with `moves: false` they are gone.
- `moves: false` stops arms and other parts, and they ease back to rest. `blinks: false` is separate.
- Out of sight (scrolled away, in a hidden tab, under another page) it neither blinks nor moves.
- A sticker without `onTap` or `semanticLabel` is decoration, and screen readers skip it.
- An unknown name throws in debug and suggests the nearest one. In release its space stays empty and `FlutterError.onError` hears of it once. `Stickers.strict` decides.
- Hats and earrings may reach a little outside the size, and so may the border.

## Code and tests

`lib/src/sticker.dart`, `lib/src/drawing.dart`. Tests: `test/widgets_test.dart`, `test/inputs_test.dart`, `test/speed_test.dart`, `test/friendly_test.dart`, `test/drawing_test.dart`, `test/alive_test.dart`.
