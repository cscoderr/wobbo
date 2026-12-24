# Tour

A sticker walks someone through your app. It goes from part to part, lights each one up, and says what it is for.

## Use

```dart
final add = GlobalKey();
IconButton(key: add, icon: const Icon(Icons.add), onPressed: addTask);

final finished = await showTour(context, guide: 'mei', steps: [
  const TourStep('Hello!', body: 'Let me show you round.'),
  TourStep('Start here', body: 'This adds your first task.', target: add),
]);
```

## Rules

- It gives back true at the end, and false when it was skipped. The app remembers whether it was shown.
- A step without a `target`, or whose target is not on screen, is said from the middle.
- It scrolls to a target first. A `ListView` builds only what is near the screen: use a `SingleChildScrollView`, or scroll there in `onShow`.
- `onShow` gets the page ready, for example by opening the right tab. The page is built again before the target is looked for.
- `TourPose.peek` leans out from behind the card, with its hands round the edge, on the side nearest the target. It suits a face. `TourPose.stand` suits a whole body, like the panda's.
- The hands take the colour of the guide's face, unless `hands` says otherwise.
- The arrow keys move, and Esc skips.
- The buttons are `next`, `back`, `skip` and `done`, for other languages.

## Code and tests

`lib/src/tour.dart`, and `lib/src/hand.dart` for the hands. Tests: `test/tour_test.dart`.
