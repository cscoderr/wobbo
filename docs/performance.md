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
- 37 of the 232 drawings move all the time. The others blink, and rest in between.
- `border: 0` with 30 moving stickers takes the GPU from 3.3 to 2 ms.

Measure again, from `example/`:

```sh
flutter run --profile -d macos -t lib/bench.dart
```
