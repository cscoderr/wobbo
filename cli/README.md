# wobbo_cli

The `wobbo` command: start, check, preview and export the animated stickers of the Flutter package [wobbo](https://pub.dev/packages/wobbo).

```sh
dart pub global activate wobbo_cli
```

Then, in your Flutter app:

```sh
wobbo new pip                         # a small creature that waves, in assets/pip.sticker
wobbo preview assets/pip.sticker      # see it move, and change each time you save
wobbo check                           # find mistakes in every .sticker file
```

## Commands

| Command | What it does |
|---|---|
| `wobbo list [word]` | Lists the ready-made stickers |
| `wobbo new <name>` | Starts a sticker of your own, and adds it to the assets in `pubspec.yaml` |
| `wobbo copy <sticker> [name]` | Copies a ready-made sticker into your app, to change it |
| `wobbo preview <sticker>` | Shows it in the browser, with its moods, events and numbers to try |
| `wobbo check [files]` | Names each mistake by file and line |
| `wobbo export <sticker>` | Saves a PNG or SVG |
| `wobbo sheet <sticker>` | Draws one PNG of it at several sizes, in every mood, moving, and at several values of each number |

A sticker is a `.sticker` file, or the name of a ready-made one, such as `panda`. `wobbo help <command>` lists the options.

```sh
wobbo export panda --mood happy --size 1024
wobbo export battery --set charge=40 --background 1b1b20 -o charge.png
```

## In CI

`wobbo check` ends with exit code 1 when a file cannot be read, and with 0 when there are only warnings:

```yaml
- run: dart pub global activate wobbo_cli
- run: dart pub global run wobbo_cli:wobbo check
```

## With a coding agent

`wobbo check` and `wobbo sheet` need neither Flutter nor a browser, so an agent can draw a sticker, find its mistakes and look at the result. The format is described in [FORMAT.md](https://github.com/cscoderr/wobbo/blob/main/FORMAT.md).
