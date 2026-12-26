# Release

A published version can be retracted, but never deleted or changed. Rehearse first.

1. Raise `version` in `pubspec.yaml`, and in `core/pubspec.yaml` if `core/` changed. Before 1.0, a breaking change raises the middle number.
2. If `wobbo` needs the new core, raise `wobbo_core` in the root `pubspec.yaml` too.
3. Write what changed in `CHANGELOG.md`, and in `core/CHANGELOG.md` for core.
4. Run everything in [testing.md](testing.md).
5. Rehearse: `dart pub publish --dry-run` in `core/`, then `flutter pub publish --dry-run` in the root.
6. Commit and push, so that the README's pictures are there.
7. Publish `core/` first with `dart pub publish`, and wait until it shows on pub.dev.
8. Publish the root with `flutter pub publish`.
9. Tag it: `git tag v0.1.0 && git push --tags`.

`wobbo_cli` has its own version and can go out alone, after the core it needs: `dart pub publish` in `cli/`.

## Good to know

- The hint about `pubspec_overrides.yaml` is expected, in the root and in `cli/`. Those files point at the local `core/`, and are not published.
- `.pubignore` keeps `docs/`, `tool/` and `CLAUDE.md` out of the package. Do not add `/core/` to it: inside a git repository that empties `wobbo_core` as well.
- pub.dev shows the README's pictures from GitHub, so the repository has to be public and the branch has to be `main`.
