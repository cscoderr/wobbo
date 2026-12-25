# 3D buttons

Buttons made of a thick slab, with a sticker on them. The slab sinks and tips where it is pressed, and the sticker takes part.

## Use

```dart
StickerButton('Get started', sticker: 'whale', onTap: start)
StickerButton('Hang on', sticker: 'panda', perch: Perch.bottom, onTap: wait)
StickerButton('Send it', sticker: 'rocket', crossing: Crossing.shoot, onTap: send)
ReachButton('Hold to pay', sticker: 'ape', onDone: pay)
HoldButton('Tip', note: 'Hold', sticker: 'bear', onRelease: (charge) => tip(charge))
SlideButton('Slide to send', sticker: 'shiba', onDone: send)
WorkButton('Confirm', done: 'Done', failed: 'Try again', sticker: 'robot', onTap: confirm)
StickerSwitch(label: 'Alerts', sticker: 'bear', value: on, onChanged: (v) => setState(() => on = v))
StickerCoin(label: 'Toss', sticker: 'cat', back: const Text('1'))
```

| Button | For |
|---|---|
| `StickerButton` | Most things. `perch` is where the sticker holds on, `crossing` makes it change ends at every tap |
| `ReachButton` | Paying and deleting: letting go early calls it off |
| `HoldButton` | An amount: `onRelease` gets how far it was charged, from 0 to 1 |
| `SlideButton` | Confirming something that cannot be undone |
| `WorkButton` | Anything that takes a while. `onTap` returns whether it worked |

## Rules

- State changes at once; springs follow. A tap in the middle of a movement counts.
- `onDone` is called once for each hold or slide, also when the finger stays down.
- `WorkButton` takes no taps while it is busy, and may leave the screen before the work is done.
- The size of the button is the slab. The sticker is painted outside it, and does not take up room, so the page has to leave some.
- A sticker stands on the lowest point of its drawing, not on the edge of its canvas: `feetOf`.
- Words on the slab are dark or light by the colour under them, unless `textColor` is set.
- They work with a keyboard and with screen readers, where a hold and a slide are one plain action.
- Under Reduce Motion nothing tips, flies or stretches further than it needs to.

## Code and tests

`lib/src/sticker_button.dart`, and `lib/src/slab.dart` for the slab. Tests: `test/sticker_button_test.dart`.
