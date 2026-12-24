# Dialog and empty page

Two ways for a sticker to say something: a question nobody should miss, and company for a page with nothing on it.

## Dialog

```dart
final save = await showStickerDialog<bool>(
  context,
  sticker: 'mei',
  title: 'Save before you go?',
  body: 'You changed three things.',
  choices: const [StickerChoice('Not now', false), StickerChoice('Save', true, main: true)],
);
```

A card springs up, two hands take hold of its top edge, and someone pulls themselves up behind it.

- It gives back the value of the choice, or null when closed with Esc or a tap beside it.
- `dismissible: false` insists on an answer.
- `main: true` makes one choice stand out.
- The hands match the sticker's face, unless `hands` says otherwise.
- It fits small screens and large letters.

## Empty page

```dart
StickerEmpty(
  sticker: 'nap',
  title: 'Nothing to do',
  body: 'New tasks turn up here.',
  action: FilledButton(onPressed: add, child: const Text('Add one')),
)
```

For no messages yet, nothing found, or no connection.

- It sits in the middle of the room it gets, and scrolls when that is too little.
- A `size` under 100 makes the words smaller too, for a panel or a list.

## Code and tests

`lib/src/sticker_dialog.dart`, `lib/src/hand.dart`, `lib/src/sticker_empty.dart`. Tests: `test/sticker_dialog_test.dart`, `test/friendly_test.dart`.
