# Banner, sheet and card

Three springy surfaces.

## `showLiquidBanner`

```dart
showLiquidBanner(context, const LiquidBanner(title: r'Mei sent you $150', body: 'Spend it well', sticker: 'mei', time: 'Now'));
```

- Pours out of the Dynamic Island and back in. On anything without an island it falls from the top edge.
- A new banner replaces the one showing.
- `stay` is how long it is there. It also goes away after a tap, which calls `onTap`.
- `leading` takes any widget in place of the sticker.
- `rootOverlay: false` keeps it inside the nearest `Overlay`.

## `showBouncySheet`

```dart
final picked = await showBouncySheet<String>(context, builder: (_) => const Picker());
```

- Springs up from below, follows the finger, and can be thrown away.
- Gives back whatever was passed to `Navigator.pop`.
- `useRootNavigator: false` keeps it inside the nearest `Navigator`.

## `FlipCard`

```dart
FlipCard(front: const CardFront(), back: const CardBack(), onFlip: print)
```

- Tap it, or turn it with a finger and let go. `flipOnTap: false` leaves the tap to you.
- `FlipCardController` turns it from code.
- `semanticLabel`, `frontLabel` and `backLabel` say what it is and which side is up.

## Code and tests

`lib/src/liquid_banner.dart`, `lib/src/bouncy_sheet.dart`, `lib/src/flip_card.dart`. Tests: `test/widgets_test.dart`.
