# Wobbo docs

For people who work on the package. To use it in an app, start with the [README](../README.md).

| File | Covers |
|---|---|
| [architecture.md](architecture.md) | The two packages, the folders, and how a sticker gets on screen |
| [performance.md](performance.md) | What a sticker costs, and how to measure it |
| [testing.md](testing.md) | What is tested, how to test movement, and how the pictures are made |
| [release.md](release.md) | Versions, and publishing in the right order |

## Features

Each file says what the feature is for, how to use it, the rules it follows, and where its code and tests are.

| File | Covers |
|---|---|
| [stickers.md](features/stickers.md) | `Sticker`, moods, taps, `StickerController`, `LookAtPointer`, loading, speed |
| [sticker-format.md](features/sticker-format.md) | The text format, adding art to the package, and `wobbo_core` |
| [motion.md](features/motion.md) | `Clock`, `ClockMixin` and `Spring`, which move everything |
| [tour.md](features/tour.md) | `showTour`: a sticker that walks people through an app |
| [dialog-and-empty.md](features/dialog-and-empty.md) | `showStickerDialog` and `StickerEmpty` |
| [buttons.md](features/buttons.md) | 3D buttons with a sticker on them: to tap, hold, slide, switch or toss |
| [recap.md](features/recap.md) | `showRecap`: a year, a month or a match in a few loud pages |
| [text-and-entrances.md](features/text-and-entrances.md) | `Letters`, `TypingDots`, `Enter`, `Reveal` and `Bouncy` |
| [graphs.md](features/graphs.md) | `YearGraph` and `DayGraph`: what was done every day |
| [money.md](features/money.md) | `RollingMoney` and `CoinJar` |
| [password.md](features/password.md) | `PeekingPassword` |
| [banner-sheet-card.md](features/banner-sheet-card.md) | `showLiquidBanner`, `showBouncySheet` and `FlipCard` |

For a new feature, copy the shape of one of these files, then add it here and to the map in [CLAUDE.md](../CLAUDE.md).
