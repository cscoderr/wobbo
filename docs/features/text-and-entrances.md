# Text and entrances

Small pieces that bring words and widgets in, and make buttons springy.

## `Letters` and `TypingDots`

```dart
writing ? const TypingDots(semanticLabel: 'Mei is writing') : Letters(message)
```

- Letters arrive one after another, as if someone is saying them. The tour, the dialog and the recap use this too.
- `Letters.words` brings in whole words that come into focus. It is for headlines; the blur costs too much for long text.
- `show: false` sends the text away again. It keeps its room, and screen readers skip it.
- The text takes up its full room from the start, so nothing around it moves.
- Joined letters, as in Arabic, stay joined, and screen readers hear the whole text at once.
- `pace` is the time between letters. A long text goes faster, to be there within a second.
- Under Reduce Motion the text is simply there, and the dots rest.
- Use it for one line at a time. A whole page like this is tiring to read.

## `Enter`

```dart
Column(children: Enter.all([Header(), Chart(), Button()]))
Enter(from: From.small, child: Sticker('taco'))
Enter(show: open, child: Panel())
```

- Springs a widget in when it first appears. `Enter.all` brings a list in one after another.
- `from` is below, above, left, right, small or nothing, which only fades.
- `show: false` sends it out again. It keeps its space, and cannot be tapped while it is out.
- `bounce` 0 glides and 1 bounces. Under Reduce Motion it only fades.

## `Reveal`

```dart
Stack(children: [Page(), Reveal(show: open, from: Alignment.bottomRight, child: Next())])
```

- Uncovers a widget through a circle that grows from `from`, usually what was tapped. `show: false` closes it.
- Only what is inside the circle can be touched, and nothing while it is closed.
- It can turn round halfway. Under Reduce Motion it fades.

## `Bouncy`

```dart
Bouncy(onTap: save, child: MyButton())
```

- Gives way under the finger and springs back. `depth` is how much.
- `onTap` is optional, so it can go round a button that handles its own taps.
- `semanticLabel` is what screen readers say instead of what is inside, and `selected` whether it is the chosen one. With a label and no `onTap` it is a button that is switched off.

## `inkOn`

`inkOn(color)` gives white or a very dark shade, whichever can be read on that colour.

## Code and tests

`lib/src/letters.dart`, `lib/src/enter.dart`, `lib/src/reveal.dart`, `lib/src/bouncy.dart`. Tests: `test/letters_test.dart`, `test/widgets_test.dart`.
