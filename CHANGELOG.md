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
