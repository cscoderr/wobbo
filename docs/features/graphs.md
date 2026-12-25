# Graphs

What was done every day, for habits, training and work.

## Use

```dart
YearGraph(values: days, sticker: 'fox')
DayGraph(values: valuesByDay({for (final r in runs) r.date: r.km}), color: Colors.green)
```

Both take one value for each day, the oldest first. The last one is `until`, which is today unless you say otherwise.

| | |
|---|---|
| `YearGraph` | The last twelve months small, and one of them large. Tap a month, and its days fly up. With a `sticker`, days with a value uncover their part of it |
| `DayGraph` | A week to a column. As many weeks as fit, or `weeks` |

## Rules

- `most` is the value of a full day. By default it is the highest there is. Lesser days are paler.
- `valuesByDay` turns dates into that list: any order, with gaps, with times.
- `YearGraph` fills the space it is given, and picks its own height in a list. The small months keep their size, and the large one gets the rest.
- `colors` has a colour for each month, January first. Fewer go round. By default they are `YearGraph.seasons`.
- `DayGraph` can be coloured by a rule: `colorOf: (day, value) => ...`.
- Other days or colours turn the tiles over in place. Another month flies.
- `onDay` tells which day is under the finger, and null when it leaves. Days to come are never told.
- `onTapDay` is told the day that was tapped and where its tile is on the screen, so that its details can grow out of the tile. Dragging along the days does not call it.
- The sticker of a `YearGraph` is drawn once, into an image. Every tile shows its part of that. Never draw it per tile.
- Under Reduce Motion nothing flies or turns.
- `months` can be translated. Each small month is a button for screen readers.
- `DayGraph` says nothing to screen readers without a `semanticLabel`.

## Code and tests

`lib/src/year_graph.dart` and `lib/src/day_graph.dart`. Tests: `test/graph_test.dart`.
