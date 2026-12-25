# Wobbo: Claude notes

Flutter stickers drawn from small text files: characters that blink, look and react, plus springy ready-made parts. Three packages on pub.dev from this one repository: `wobbo` (the root, Flutter), `wobbo_core` (`core/`, plain Dart) and `wobbo_cli` (`cli/`, the `wobbo` command).

This file loads every session, so keep it short: rules that hold everywhere, and the map. What one feature does belongs in its file under `docs/features/`. Change the note in the same commit as the behaviour.

## Where the notes are

Read the matching file before you change a feature.

| Working on | Read |
|---|---|
| Folders, layers, how a sticker gets on screen | [docs/architecture.md](docs/architecture.md) |
| `Sticker`, moods, controllers, `LookAtPointer`, loading | [docs/features/stickers.md](docs/features/stickers.md) |
| `.sticker` files, adding art, `wobbo_core` | [docs/features/sticker-format.md](docs/features/sticker-format.md) |
| `Clock`, `ClockMixin`, `Spring` | [docs/features/motion.md](docs/features/motion.md) |
| `showTour` | [docs/features/tour.md](docs/features/tour.md) |
| 3D buttons: `StickerButton`, `ReachButton`, `HoldButton`, `SlideButton`, `WorkButton`, `StickerSwitch`, `StickerCoin` | [docs/features/buttons.md](docs/features/buttons.md) |
| `showStickerDialog`, `StickerEmpty` | [docs/features/dialog-and-empty.md](docs/features/dialog-and-empty.md) |
| `showRecap`, `Recap` | [docs/features/recap.md](docs/features/recap.md) |
| `Letters`, `TypingDots`, `Enter`, `Reveal`, `Bouncy` | [docs/features/text-and-entrances.md](docs/features/text-and-entrances.md) |
| `YearGraph`, `DayGraph` | [docs/features/graphs.md](docs/features/graphs.md) |
| `RollingMoney`, `CoinJar` | [docs/features/money.md](docs/features/money.md) |
| `PeekingPassword` | [docs/features/password.md](docs/features/password.md) |
| `showLiquidBanner`, `showBouncySheet`, `FlipCard` | [docs/features/banner-sheet-card.md](docs/features/banner-sheet-card.md) |
| The `wobbo` command | [docs/features/cli.md](docs/features/cli.md) |
| Speed | [docs/performance.md](docs/performance.md) |
| Tests, and drawing the README's pictures | [docs/testing.md](docs/testing.md) |
| Versions and publishing | [docs/release.md](docs/release.md) |

The format itself is in [FORMAT.md](FORMAT.md), and every sticker's name in [STICKERS.md](STICKERS.md).

## Commands

```sh
flutter analyze lib test tool
flutter test
(cd core && dart analyze && dart test)
(cd cli && dart analyze && dart test)
(cd example && flutter analyze && flutter test)
dart format --page-width 180 <changed files>

flutter test tool/catalogue.dart    # after adding or changing stickers
```

`tool/` is kept out of git, so it is only on the maintainer's computer.

## Rules

- **Performance first.** People put this in their own apps, so a part that makes them slow is useless. For every new part and every change to how one draws:
  1. A frame gets at most 1 ms of Dart and 2 ms of drawing in profile mode on the Mac. A phone is several times slower.
  2. In `paint` and in builders that follow the clock, only do what changes. Dates, text layout, paths, gradients and pictures are made once and kept.
  3. No `saveLayer`, blur or clip per item. Something drawn more than a few times a frame becomes an image first.
  4. Add it to `test/performance_test.dart` and `example/lib/speed.dart`, run both, and put the numbers in [docs/performance.md](docs/performance.md).
- **We do the hard part.** Somebody who has never seen a `CustomPainter` gets a good result from one line. So: only `required` what nobody can guess, take data the way apps have it (dates, not gap-free lists), load what is needed without being asked, work in a list, a column and a small box, and look finished with no other setting.
- **One reader.** `core/` is the only parser and writer of the format. Never write a second one.
- **`core/` and `cli/` stay plain Dart.** No Flutter import: servers and tools use them.
- **One clock.** Everything that moves uses `Clock` and `Spring`. No `AnimationController`, `Timer` or `Future.delayed` for movement: they cannot be stepped by tests.
- **Idle means no frames.** When nothing moves, the clock sleeps. Out of sight counts as idle.
- **Reduce Motion** is honoured by every part, through `clock.reduceMotion`.
- **Every string can be replaced.** Words on screen and words for screen readers are parameters.
- **Overlays can stay inside.** Anything that covers the app takes `useRootNavigator` (or `rootOverlay`).
- **Public API** is what `lib/wobbo.dart` exports. Adding a name there is a promise; removing or renaming one breaks people's apps.
- Comments only for what the code cannot say. Public classes get a short `///` with an example.
- Plain, short English in docs and messages.

## Working

- Look at `git status` first. Changes that are not yours stay as they are.
- A bug fix comes with a test that fails without it.
- Look at the result, not only the tests: run `example/`, or draw frames with `tool/demo.dart`.
- Say which checks ran and what was not checked, for example on a real phone.
- Commit, push and publish only when asked. No co-author lines.
- Commit messages follow [Conventional Commits](https://www.conventionalcommits.org): `type(scope): summary`, such as `feat(tour): add a skip label` or `fix(core): keep corners when mirroring`. Types: `feat`, `fix`, `docs`, `refactor`, `perf`, `test`, `build`, `ci`, `chore`. Mark a breaking change with `!`. A release is `chore(release): 0.1.2`.
