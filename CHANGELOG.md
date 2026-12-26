## 0.4.0

- Heads that turn: `follow` lets a part lean towards what the eyes look at, so that a flat drawing gets depth.
- `swing`: ears, tails and earrings hang loose, and trail behind.
- Parts can sit on other parts: `part hand 250,130 on arm`.
- `colors`: put a sticker in your own colours, `Sticker('fox', colors: {'fur': Colors.teal})`. Shades go along.
- `choices`: outfits that go with every mood, `Sticker('fox', choices: {'hat': 'beret', 'glasses': 'round'})`.
- `controller.show('drop')`: a play of a few seconds, with a beginning, a middle and an end. The `dj` has one.
- `bits`: zzz, hearts, tears, confetti, stars, notes and sparkles that fly off a sticker.
- `fox` and `penguin` turn their heads, and `dj` too.
- See FORMAT.md for the new lines. Files that use them need this version.

## 0.3.0

- 3D buttons with a sticker on them:
  - `StickerButton`: a slab that sinks and tips where it is pressed. Its sticker stands on it, or holds one of its edges with `perch`, and with `crossing` it hops or shoots to the other end at every tap.
  - `ReachButton`: hold it, and the sticker's arm stretches to the other end.
  - `HoldButton`: presses the sticker flat while held, and says how long that was.
  - `SlideButton`: take the sticker across to confirm.
  - `WorkButton`: shows that it is busy, and then how it went.
  - `StickerSwitch` and `StickerCoin`: a switch and a coin to toss.
- `YearGraph`: twelve small months and a large one. Tap a month and its days fly up, and with a `sticker` the days that were kept uncover it.
- `DayGraph`: every day as a tile, a week to a column.
- Recaps no longer look the same on every page: six backdrops and three layouts take turns, and the background drifts between two colours. Choose with `back`, `layout` and `second` on `RecapPage`. For the look from before, set `back: RecapBack.rays, layout: RecapLayout.center`.
- `valuesByDay({date: value})`: the list the graphs want, from the dates an app has.
- `onTapDay` on both graphs, to open the day that was tapped.
- `Bouncy` takes `semanticLabel` and `selected`, for screen readers.
- `inkOn(color)`: a colour for words that can be read on any other.
- `Drawing.feet`: how far down its box a sticker stands, to put it on something.
- The `glow` backdrop and the graphs are cheap to draw, and a test keeps every part that way.
- New stickers: `rocket`, and for Christmas `santa`, `reindeer`, `snowman`, `christmas_tree`, `gift` (tap it), `gingerbread` and `bauble`.

## 0.2.0

- Stickers can follow a number from your app: `Sticker('battery', inputs: {'charge': 40})`, or `controller.set('charge', 40)`. In a sticker file, `input` names the number, `tie` moves a part with it and `when` picks a state. See FORMAT.md.
- New sticker: `battery`.
- Moves can stretch a part one way only, with `wide` and `tall`.
- `Letters.words`: a headline that comes into focus word by word.
- `Letters` takes `show`, to send the text away again.
- `Reveal`: uncovers any widget through a circle that grows from any point.

## 0.1.1

- Rewrote the README and the package description. No code changes.

## 0.1.0

- First version: characters, moments and things, states and moves, recaps, ready-made parts and the spring engine.
- `showTour`: a sticker that walks people through your app.
- `showStickerDialog`: a springy card with a sticker holding its edge.
- `Letters`: text that arrives letter by letter, now in the tour, the dialog and the recap. `TypingDots` to go before it.
- `StickerEmpty`: a sticker, a title, a line and a button for an empty page.
- A sticker that does not exist no longer breaks a released app, and wrong names and states get a suggestion. See `Stickers.strict`.
- Labels for screen readers can be translated.
- `showRecap` and `showBouncySheet` take `useRootNavigator`, and `showLiquidBanner` takes `rootOverlay`, to stay inside part of a page.
- Stickers that nobody can see rest: scrolled away or in a hidden tab. A page full of them blinks less.
- `Stickers.load` is several times quicker, because each drawing is read when it is first shown.
- `moves` and `blinks` can be switched while a sticker is on screen: moves ease out and in, and it stays in the state it was in.
- Stickers for what apps have to say: done, failed, empty, offline (`status`), and sets for crypto, games and learning apps. They play once, rest, and play again on a tap.
- Faces: ten in the manner of anime, ten crypto characters and thirteen fruits.
