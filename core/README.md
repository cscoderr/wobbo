# wobbo_core

The sticker drawing format in plain Dart. The Flutter package [wobbo](https://pub.dev/packages/wobbo) reads its stickers with it.

```dart
final art = Art.parse('@egg\nf ffb020 E 150,160 100 120 0').first;
print(art.toSvg());
```

It reads and writes drawings (`Art`), moves and reshapes them (`Shape.transform`, `Outline`), saves SVG, and holds the instructions an AI needs to draw in the format (`drawingGuide`).

The format itself is described in [FORMAT.md](../FORMAT.md).
