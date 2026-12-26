# Performance

What a sticker costs while it moves, measured with `example/lib/bench.dart` in profile mode on a Mac with a 120 Hz screen. It has not been measured on a phone.

| On screen | Dart work per frame | GPU work per frame |
|---|---|---|
| Nothing moving | no frames at all | no frames at all |
| 1 that moves | 0.2 ms | 0.6 ms |
| 10 that move | 0.5 ms | 2 ms |
| 30 that move | 0.9 ms | 3.3 ms |
| 100 that move | 2.3 ms | 9 ms |

A frame lasts 8.3 ms at 120 Hz and 16.7 ms at 60 Hz.

- `Stickers.load()` takes about 3 ms. Each drawing is parsed when it is first shown: under 1 ms for most, up to 5 ms for the largest.
- 43 of the 239 drawings move all the time. The others blink, and rest in between.
- `border: 0` with 30 moving stickers takes the GPU from 3.3 to 2 ms.

Measure again, from `example/`:

```sh
flutter run --profile -d macos -t lib/bench.dart
```

## Every part

Milliseconds per frame while it moves, from `example/lib/speed.dart` on the same Mac. "Usual" is the middle one of all frames.

| Moving | Dart, usual | Dart, 1 in 20 | Drawing, usual | Drawing, 1 in 20 |
|---|---|---|---|---|
| 30 stickers | 0.4 | 0.5 | 2.8 | 3.1 |
| 30 foxes that look round, each in a colour of its own | 1.0 | 1.2 | 2.9 | 3.1 |
| 12 with confetti | 0.3 | 0.7 | 0.4 | 1.0 |
| YearGraph, another month | 0.4 | 1.1 | 0.8 | 2.2 |
| YearGraph, other days | 0.4 | 1.4 | 0.8 | 2.1 |
| DayGraph | 0.4 | 0.6 | 0.5 | 0.8 |
| StickerButton | 0.2 | 1.1 | 0.6 | 2.2 |
| ReachButton | 0.2 | 1.2 | 0.6 | 2.5 |
| HoldButton | 0.3 | 1.5 | 0.8 | 2.6 |
| SlideButton | 0.3 | 1.2 | 0.8 | 2.8 |
| Letters | 0.2 | 1.0 | 0.6 | 2.7 |
| Letters.words | 0.2 | 1.0 | 0.8 | 3.3 |
| RollingMoney | 0.2 | 1.5 | 0.7 | 1.7 |
| CoinJar | 0.2 | 1.8 | 0.5 | 2.2 |
| FlipCard | 0.2 | 0.8 | 0.6 | 1.7 |
| Reveal | 0.2 | 0.7 | 0.6 | 1.9 |
| Enter | 0.3 | 1.6 | 0.6 | 2.1 |
| Dialog | 0.3 | 1.2 | 1.0 | 2.7 |
| Banner | 0.2 | 0.8 | 0.5 | 1.7 |
| Sheet | 0.5 | 1.4 | 1.2 | 2.3 |
| Recap, rays | 0.5 | 1.5 | 1.5 | 2.9 |
| Recap, waves | 0.3 | 1.4 | 0.5 | 2.4 |
| Recap, rings | 0.4 | 1.5 | 0.8 | 2.6 |
| Recap, confetti | 0.5 | 1.7 | 0.9 | 2.9 |
| Recap, tiles | 0.5 | 1.7 | 0.8 | 2.8 |
| Recap, glow | 0.5 | 1.5 | 1.0 | 3.0 |

A part gets at most 1 ms of Dart and 2 ms of drawing here, as a phone is several times slower. `test/performance_test.dart` keeps a wide watch on the Dart part.

```sh
flutter run --profile -d macos -t lib/speed.dart
ONLY=year,recap build/macos/Build/Products/Profile/wobbo_example.app/Contents/MacOS/wobbo_example   # some of them
```

What made parts slow, and what to do instead:

- **Working out the same thing for every item in every frame.** The first `YearGraph` made three dates for each of its 365 days per frame: 11 ms. Kept in a list it is 0.4 ms.
- **Drawing a sticker many times.** Draw it once into an image with `toImageSync`, then use `drawImageRect` with a source rectangle. An `ImageShader` looked the same and took four times as long.
- **Asking for the same outfit in every frame.** Finding a dressed drawing by its colours took a fifth of the time of 30 foxes. `StickerLife` keeps it until something changes.
- **Large gradients in every frame.** Draw one small image once, and stretch and colour it.
