# Wobbo

Illustrated characters that blink, wave, doze off and wake when you tap them, plus springy ready-made parts for Flutter apps. Everything is drawn from small text files: no image files, no Lottie, no Rive.

![Wobbo stickers and parts at work: moods, moving scenes, a dialog, a banner, a coin jar and a recap](https://raw.githubusercontent.com/cscoderr/wobbo/main/docs/images/demo.gif)

Draw your own by hand in a [small text format](FORMAT.md), or in **Wobbo Studio**, our editor, which is not public yet.

## Start

Add it to your `pubspec.yaml`:

```yaml
dependencies:
  wobbo: ^0.1.0
```

```dart
import 'package:flutter/material.dart';
import 'package:wobbo/wobbo.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Stickers.load();
  runApp(const MaterialApp(
    home: Scaffold(body: Center(child: Sticker('salon', size: 200))),
  ));
}
```

## The stickers

![Some of the stickers](https://raw.githubusercontent.com/cscoderr/wobbo/main/docs/stickers/moments.png)

[STICKERS.md](STICKERS.md) shows all of them with their names.

## The parts

| Part | What it does |
|---|---|
| `Sticker('barista')` | A character that blinks, moves and answers taps. 230 of them, with coins, drums and food from around the world, come with the package |
| `StickerController` | `go('asleep')`, `fire('goal')`, `cheer()`, `jump()`, `shake()`, `blink()` |
| `showRecap` | A year, a month or a match told in a few loud pages |
| `showTour` | A guided tour: someone peeks round the edge of a card, looks at each part and says what it is for |
| `showStickerDialog` | A question or a warning on a springy card, with someone pulling themselves up behind it |
| `StickerEmpty` | Someone to keep an empty page company, with a title, a line and a button |
| `Letters` | Text that arrives letter by letter, as if someone is saying it |
| `TypingDots` | Three dots that hop while someone writes |
| `Enter` | Springs any widget into place |
| `LookAtPointer` | Put it round your app and every sticker watches the finger |
| `PeekingPassword` | A password field whose padlock covers its eyes, then peeks. It is a real `TextField`, so paste and password managers work |
| `RollingMoney(284500, symbol: '€')` | Digits that roll to the new amount. Can hide itself |
| `FlipCard` | A card you flick or tap to turn over |
| `CoinJar(coins: 18)` | A jar that fills with coins and is pleased about it |
| `showLiquidBanner` | A notification that pours out of the Dynamic Island |
| `showBouncySheet` | A bottom sheet you can throw away |
| `Bouncy` | Makes any button springy |
| `Clock`, `ClockMixin`, `Spring` | The spring engine, for your own movement |

[example/](example/) shows all of them, and rebuilds the home screen of the Owo demo in [one short file](example/lib/owo_home.dart).

## States

```dart
Sticker('padlock', mood: Mood.asleep)
```

`calm`, `happy`, `sad`, `angry`, `surprised`, `sleepy`, `asleep`, `wink` and `laugh` work on every character with eyes. A drawing can have states of its own, start in any of them, and go from one to another on a tap, after a while, or when your app says so:

```dart
final cat = StickerController();
Sticker('cat', controller: cat, onState: (state) => print(state));

cat.go(Mood.surprised);
cat.fire('dinner');       // whatever the drawing does "on dinner"
cat.play(Act.spin);       // or hop, flip, shake, grow, squash
```

All of that is written in the sticker file, with no code: see [FORMAT.md](FORMAT.md).

## Your own animation

**A recap.** Give the pages; the package does the opening circle, the colour washes, the rolling numbers, the falling stickers, the swipes and the haptics.

```dart
showRecap(context, pages: const [
  RecapPage(Color(0xFFFF7A3D), title: 'You walked', number: 1284, suffix: ' km', sticker: 'finn', rain: 'sun', caption: 'London to Rome, nearly'),
  RecapPage(Color(0xFF7A4BEB), title: 'Your people', bars: [RecapBar('Mei', 980, sticker: 'mei'), RecapBar('Diego', 412, sticker: 'diego')]),
  RecapPage(Color(0xFF12A366), title: 'And you saved', number: 2450, prefix: r'$', sticker: 'penguin'),
]);
```

Pass the button's own `context` and it opens out of the button. For a page of your own design, use `RecapPage(color, child: ...)`.

**A walkthrough.** Give the parts of your page a `GlobalKey`. The guide scrolls to each one, lights it up and peeks round the card beside it, hands wrapped round the edge:

```dart
final add = GlobalKey();
IconButton(key: add, icon: const Icon(Icons.add), onPressed: addTask);

final finished = await showTour(context, guide: 'mei', steps: [
  const TourStep('Hello!', body: 'Let me show you round.'),
  TourStep('Start here', body: 'This adds your first task.', target: add),
]);
```

Any sticker can be the guide, and its hands match its face. A whole body like the panda's looks better with `pose: TourPose.stand`. It answers to the arrow keys and Esc too. A `ListView` builds only what is near the screen, so for parts further down use a `SingleChildScrollView`. To show it only once, remember that in your app.

**Something important.** A card springs up, two hands take hold of it, and someone looks over the top:

```dart
final save = await showStickerDialog<bool>(
  context,
  sticker: 'mei',
  title: 'Save before you go?',
  body: 'You changed three things.',
  choices: const [StickerChoice('Not now', false), StickerChoice('Save', true, main: true)],
);
```

It gives back the value of the choice, or null when it was closed with Esc or a tap beside it.

**An empty page.** For no messages yet, nothing found or no connection:

```dart
StickerEmpty(
  sticker: 'nap',
  title: 'Nothing to do',
  body: 'New tasks turn up here.',
  action: FilledButton(onPressed: addTask, child: const Text('Add one')),
)
```

**Words.** `Letters` is a `Text` that is said and not just shown. The tour, the dialog and the recap use it too. In a chat, let `TypingDots` go first:

```dart
writing ? const TypingDots(semanticLabel: 'Mei is writing') : Letters(message)
```

Use it for one line at a time: a page where everything arrives like this is tiring to read.

**Anything else.** `Enter` brings a widget in, and `Enter.all` brings a list in one after another:

```dart
Column(children: Enter.all([Header(), Chart(), Button()]))
Enter(from: From.small, child: Sticker('taco'))
Enter(show: open, child: Panel())        // and out again
```

For more than that there are `ClockMixin` and `Spring`.

## Your own art

1. Write it by hand ([FORMAT.md](FORMAT.md)), or draw it in the Studio once it is public.
2. Put the `.sticker` file into your app's assets.
3. Load it and use its name:

```dart
await Stickers.load(['assets/my_goat.sticker']);

const Sticker('my_goat', size: 120)
```

![Wobbo Studio, the editor](https://raw.githubusercontent.com/cscoderr/wobbo/main/docs/images/studio.png)

## When a name is wrong

While debugging, a sticker nobody knows stops with an error that suggests the nearest name. In a released app its space stays empty, and `FlutterError.onError` hears of it once, so it reaches your crash reports. Set `Stickers.strict` to choose for yourself. A state with a typing mistake is mentioned in the console.

## Testing

Load the stickers once, before the tests:

```dart
setUpAll(() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await Stickers.load();
});
```

Some stickers never stop moving, so `pumpAndSettle` would wait for ever. Use `pump(const Duration(seconds: 1))`, or keep them still with `moves: false` or `MediaQueryData(disableAnimations: true)`.

## Other languages

Every word on screen is yours to give. Words only screen readers hear can be given too: `semanticLabel` on stickers and cards, `frontLabel` and `backLabel` on `FlipCard`, `showLabel` and `hideLabel` on `PeekingPassword`, `hiddenLabel` on `RollingMoney`. Close buttons follow your app's language.

## Speed

A sticker costs your app something only while it moves on screen. Measured in a profile build on a Mac with a 120 Hz screen, **not on a phone**, which is slower:

| On screen | Dart work per frame | GPU work per frame |
|---|---|---|
| Nothing moving | no frames at all | no frames at all |
| 1 that moves | 0.2 ms | 0.6 ms |
| 10 that move | 0.5 ms | 2 ms |
| 30 that move | 0.9 ms | 3.3 ms |
| 100 that move | 2.3 ms | 9 ms |

A frame lasts 8.3 ms at 120 Hz and 16.7 ms at 60 Hz. `Stickers.load()` takes about 3 ms, and each drawing is read when it is first shown, which takes under 1 ms for most and up to 5 ms for the largest.

Without any help from you:

- Out of sight means at rest: scrolled away, in a hidden tab, or under another page.
- Only 37 of the 232 drawings move all the time. The others blink, and rest in between.
- Each sticker paints itself alone, so one that moves does not redraw its neighbours.
- People who ask their phone for less motion get less of it.

When a screen is heavy:

- Use `moves: false` for small or many stickers, such as rows in a list. Add `blinks: false` and they are still pictures.
- Use `border: 0` where the white edge does not matter. With 30 moving, the GPU's work fell from 3.3 to 2 ms.
- Build long lists with `ListView.builder`, as for any widget.
- Try it on your slowest phone, in profile mode. To compare with one big canvas, run this from `example/`:

```
flutter run --profile -d macos -t lib/bench.dart
```

## What is in this folder

| | |
|---|---|
| `lib/` | The Flutter package |
| `core/` | The drawing format in plain Dart, used by the package |
| `example/` | The gallery |
| `docs/` | How each part works, for people who change the package |

## Licence

`wobbo` and `wobbo_core`, with all the stickers in them, are under the [MIT License](LICENSE). Use them in any app, free or paid.
