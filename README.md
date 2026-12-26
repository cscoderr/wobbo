# Wobbo

Animated vector stickers and spring-based UI components for Flutter. Stickers blink, follow the pointer, change mood and respond to taps. They are defined in plain text files and painted on the canvas, with no image, Lottie or Rive assets.

![Wobbo demo](https://raw.githubusercontent.com/cscoderr/wobbo/main/docs/images/demo.gif)

Draw your own stickers in the browser with [Wobbo Studio](https://wobbostudio.serverpod.space).

## Features

- 239 built-in stickers: people, animals, food, objects, status, crypto, games, learning and Christmas
- Moods, custom states and triggers, controlled from code or from the sticker file
- Heads that turn to look, and ears and tails that swing after them
- Outfits, colours of your own, and little shows with hearts, notes and confetti
- Stickers that follow your app's numbers, such as a charge or a rating
- Ready-made components: tours, dialogs, recaps, banners, sheets, a password field, animated amounts
- 3D buttons with a sticker on them, to tap, hold, slide or toss
- Custom stickers in a small [text format](FORMAT.md)
- An interruptible spring engine for your own animations
- Support for Reduce Motion, screen readers and localized labels

## Installation

```sh
flutter pub add wobbo
```

Requires Flutter 3.32 and Dart 3.9 or later.

## Quick start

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

`Stickers.load()` makes the built-in stickers available on the first frame. Without it, they load when the first sticker is shown.

## Stickers

See [STICKERS.md](STICKERS.md) for all names.

![Built-in stickers](https://raw.githubusercontent.com/cscoderr/wobbo/main/docs/stickers/moments.png)

```dart
Sticker('padlock', size: 120, mood: Mood.asleep, onTap: unlock)
```

| Property | Description | Default |
|---|---|---|
| `size` | Width. The height follows the drawing | `96` |
| `mood` | State to show | Set by the drawing |
| `inputs` | Numbers for the drawing to follow, such as `{'charge': 40}` | |
| `colors` | Your own values for the drawing's named colours, such as `{'fur': Colors.pink}` | |
| `choices` | What it wears, such as `{'hat': 'beret'}` | |
| `controller` | A `StickerController` | |
| `onTap` | Called on tap, after a hop | |
| `onState` | Called when the sticker changes state by itself, on a tap or through its controller | |
| `lookAt` | A `ValueListenable` with the global position to look at. Use `AlwaysStoppedAnimation(Offset(x, y))` for a fixed point | |
| `blinks`, `moves` | Turn blinking and looping movement on or off | `true` |
| `border`, `borderColor`, `edge` | Die-cut border and its outline | Scales with `size` |
| `tint` | Recolors the dark shapes | |
| `semanticLabel` | Screen reader label | |

### Moods and control

Every character with eyes supports `calm`, `happy`, `sad`, `angry`, `surprised`, `sleepy`, `asleep`, `wink` and `laugh`.

```dart
final cat = StickerController();

Sticker('cat', controller: cat);

cat.go(Mood.surprised);   // change state
cat.play(Act.spin);       // hop, spin, flip, shake, grow or squash
cat.fire('dinner');       // trigger a custom event defined in the sticker file
```

### Follow a number

```dart
Sticker('battery', inputs: {'charge': charge})   // fills up, and is sad below 20

controller.set('charge', 40);                    // the same, from a controller
```

It moves to each new value on a spring. Your own stickers can do this too, with three lines of text: see [Numbers from your app](FORMAT.md#numbers-from-your-app).

### Outfits, colours and shows

```dart
Sticker('fox', colors: {'fur': Colors.pink}, choices: {'hat': 'beret', 'glasses': 'round'})

fox.choose('hat', 'party');   // the same, from a controller
dj.show('drop');              // builds, waits, drops: several states in a row
```

`fox` has hats, glasses and fur to change, `penguin` a coat and a scarf, and `dj` a show. The names are in the sticker's file, so yours can have any: see [FORMAT.md](FORMAT.md).

### Follow the pointer

```dart
MaterialApp(
  builder: (_, child) => LookAtPointer(child: child!),
)
```

## Components

| API | Description |
|---|---|
| `showTour` | Guided tour that highlights widgets by `GlobalKey` |
| `showStickerDialog` | Dialog with a sticker and typed choices |
| `showRecap`, `Recap` | Full-screen story pages with numbers, bars and stickers |
| `YearGraph` | A year of days in twelve months, which uncover a sticker |
| `DayGraph` | Activity graph with a tile for each day |
| `showLiquidBanner` | In-app notification that expands from the Dynamic Island, or from the top edge |
| `showBouncySheet` | Draggable bottom sheet |
| `StickerButton` | 3D button with a sticker that stands on it, holds an edge or crosses it |
| `ReachButton`, `HoldButton`, `SlideButton` | 3D buttons to hold or slide, for things that should not happen by accident |
| `WorkButton` | 3D button that shows progress, success and failure |
| `StickerSwitch`, `StickerCoin` | Switch and two-sided coin with a sticker |
| `StickerEmpty` | Empty state with a title, text and an action |
| `PeekingPassword` | Password field with an animated padlock, built on `TextField` |
| `RollingMoney` | Amount with rolling digits |
| `CoinJar` | Savings progress as a jar of coins |
| `FlipCard` | Two-sided card that flips on tap or drag |
| `Letters`, `Letters.words`, `TypingDots` | Text that appears letter by letter or word by word, and a typing indicator |
| `Enter` | Entrance and exit animation for any widget |
| `Reveal` | Circular reveal of any widget, from any point |
| `Bouncy` | Press animation for any widget |

### Tour

```dart
final add = GlobalKey();

IconButton(key: add, icon: const Icon(Icons.add), onPressed: addTask);

final finished = await showTour(
  context,
  guide: 'mei',
  steps: [
    const TourStep('Welcome', body: 'A quick look around.'),
    TourStep('Add a task', body: 'Tap here to start.', target: add),
  ],
);
```

Returns `true` when completed and `false` when skipped. Targets must be built: use a `SingleChildScrollView` rather than a `ListView` for targets that are off screen.

### 3D buttons

![3D buttons](https://raw.githubusercontent.com/cscoderr/wobbo/main/docs/images/buttons.png)

```dart
StickerButton('Get started', sticker: 'whale', onTap: start)
StickerButton('Hang on', sticker: 'panda', perch: Perch.bottom, onTap: wait)       // or top, left, right
StickerButton('Send it', sticker: 'rocket', crossing: Crossing.shoot, onTap: send) // or hop

ReachButton('Hold to pay', sticker: 'ape', onDone: pay)
HoldButton('Tip', note: 'Hold', sticker: 'bear', onRelease: (charge) => tip(charge)) // 0 to 1
SlideButton('Slide to send', sticker: 'shiba', onDone: send)
WorkButton('Confirm', done: 'Done', failed: 'Try again', sticker: 'robot', onTap: confirm) // returns whether it worked
```

Set `color` to repaint the whole slab. Stickers may stick out above or below a button, so leave some room. One such button on a screen is usually enough.

Try them all, with your own sticker, in the Showcase of [Wobbo Studio](https://wobbostudio.serverpod.space).

### Dialog

```dart
final save = await showStickerDialog<bool>(
  context,
  sticker: 'mei',
  title: 'Save before you go?',
  body: 'You have unsaved changes.',
  choices: const [
    StickerChoice('Not now', false),
    StickerChoice('Save', true, main: true),
  ],
);
```

Returns the value of the choice, or `null` when dismissed.

### Recap

```dart
showRecap(context, pages: const [
  RecapPage(Color(0xFFFF7A3D), title: 'You walked', number: 1284, suffix: ' km', sticker: 'finn'),
  RecapPage(Color(0xFF7A4BEB), title: 'Top friends', bars: [
    RecapBar('Mei', 980, sticker: 'mei'),
    RecapBar('Diego', 412, sticker: 'diego'),
  ]),
]);
```

The recap expands from the widget that owns `context`. Use `RecapPage(color, child: ...)` for custom content.

Backdrops and layouts take turns, so that no two pages look alike. Choose your own with `back` (`rays`, `waves`, `rings`, `confetti`, `tiles`, `glow`), `layout` (`center`, `poster`, `side`) and `second`, the color the background drifts into.

### Graphs

```dart
SizedBox(height: 600, child: YearGraph(values: days, sticker: 'fox'))  // one value per day, the last is today
DayGraph(values: days, color: Colors.green, onDay: (day, value) => show(day))
```

### Banner

```dart
showLiquidBanner(
  context,
  const LiquidBanner(title: 'Payment received', body: r'Mei sent you $150', sticker: 'mei', time: 'Now'),
);
```

### Amounts

```dart
RollingMoney(1999, symbol: '€', decimals: 2)   // €19.99, value in the smallest unit
CoinJar(coins: (saved / goal * CoinJar.capacity).floor(), icon: 'plane')
```

### Entrances

```dart
Column(children: Enter.all([Header(), Chart(), Button()]))   // staggered
Enter(show: open, from: From.right, child: Panel())           // in and out
Letters.words('Your year', show: open)                        // word by word
Reveal(show: open, from: Alignment.bottomRight, child: Page())
```

## Custom stickers

[![Wobbo Studio](https://raw.githubusercontent.com/cscoderr/wobbo/main/docs/images/studio.png)](https://wobbostudio.serverpod.space)

Draw a sticker in [Wobbo Studio](https://wobbostudio.serverpod.space) and export it, or write a `.sticker` file by hand as described in [FORMAT.md](FORMAT.md). Add it to your app's assets, then load it:

```dart
await Stickers.load(['assets/my_goat.sticker']);

const Sticker('my_goat', size: 120)
```

An unknown sticker name throws in debug mode. In release mode the space stays empty and the error is reported to `FlutterError.onError`. Set `Stickers.strict` to override this.

### From the terminal

The [wobbo_cli](https://pub.dev/packages/wobbo_cli) package starts a sticker for you, shows it moving while you edit, and finds mistakes:

```sh
dart pub global activate wobbo_cli
wobbo new my_goat                    # or --from drawing.svg
wobbo preview assets/my_goat.sticker
wobbo check
```

### With an AI agent

The [wobbo-stickers](https://github.com/cscoderr/skills#wobbo-stickers) skill teaches a coding agent to draw a sticker, look at it, fix it and put it in your app. In Claude Code:

```
/plugin marketplace add cscoderr/skills
/plugin install wobbo-stickers@cscoderr
```

For any other agent, `wobbo init` writes a short guide into your project.

Then ask: *"Make a cactus sticker that droops as its water runs out."*

## Custom animation

`Spring` and `ClockMixin` are the engine behind every component. Springs can be retargeted at any time without a jump.

```dart
class _CardState extends State<MyCard> with SingleTickerProviderStateMixin, ClockMixin {
  late final lift = Spring(clock, 0);

  void open() => lift.to(1, response: .4, damping: .7);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: clock,
    builder: (_, child) => Transform.translate(offset: Offset(0, -40 * lift.x), child: child),
    child: widget.child,
  );
}
```

## Performance

- No frames are scheduled while nothing moves.
- Stickers pause when they are off screen, in a hidden tab or under another route.
- Each sticker repaints in its own layer.
- For long lists, set `moves: false` and `blinks: false`, and `border: 0` where the border is not needed.

## Testing

Load the stickers before the tests:

```dart
setUpAll(() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await Stickers.load();
});
```

Use `tester.pump(duration)` instead of `pumpAndSettle`, which times out on stickers that move continuously.

## Example

The [example](example/) app shows every component.

## License

[MIT](LICENSE), including all stickers.
