# Recap

Someone's year, month or match, told in a few loud pages.

## Use

```dart
showRecap(context, pages: const [
  RecapPage(Color(0xFFFF7A3D), title: 'You walked', number: 1284, suffix: ' km', sticker: 'finn', rain: 'sun', caption: 'London to Rome, nearly'),
  RecapPage(Color(0xFF7A4BEB), title: 'Your people', bars: [RecapBar('Mei', 980, sticker: 'mei'), RecapBar('Diego', 412, sticker: 'diego')]),
]);
```

`Recap` is the same thing as a widget, inside a page of your own.

## A page

Fill in what you have. The rest stays away.

| | |
|---|---|
| `color` | Fills the screen. The writing turns dark on a light one |
| `title`, `caption` | Above and below |
| `number`, `prefix`, `suffix` | Rolls up from nothing |
| `sticker`, `state` | Who stands in the middle, and in which state |
| `rain` | A sticker that falls behind everything |
| `bars` | A race. Each `RecapBar` is as tall as its value; `label` is written in place of the value |
| `second` | What `color` drifts into. By default its neighbour on the colour wheel |
| `back` | What moves behind: `rays`, `waves`, `rings`, `confetti`, `tiles` or `glow` |
| `layout` | `center`, `poster` (a number as wide as the page, the sticker in a corner) or `side` (the sticker above, words at the lower left, bars lying down) |
| `child` | Anything of your own, in place of the sticker or the bars. Wrap its parts in `Enter` |

## Rules

- `back` and `layout` take turns by themselves, so that no two pages in a row look alike. Pages with bars take turns of their own, and a `child` is always in the centre unless told otherwise.
- The second colour never quite takes over, so that the words stay readable on it.
- It opens as a circle out of whatever `context` belongs to, so pass the button's own context.
- Tap to go on, tap the left edge to go back, pull down to leave. The right arrow, space, left arrow and Esc do the same.
- A tap turns the page even on a sticker that listens for taps.
- `onPage` tells of every new page, to play a sound of your own.
- `done` is the button on the last page.

## Code and tests

`lib/src/recap.dart`. Tests: the recap group in `test/widgets_test.dart`, and every backdrop and layout in `test/graph_test.dart`.
