# Motion

One small spring engine moves everything in the package, and is public so that apps can use it too.

## Use

```dart
class _MyState extends State<My> with SingleTickerProviderStateMixin, ClockMixin {
  late final lift = Spring(clock, 0);

  void open() => lift.to(1, response: .4, damping: .7);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: clock,
    builder: (_, child) => Transform.translate(offset: Offset(0, -40 * lift.x), child: child),
    child: const Card(),
  );
}
```

## Pieces

| | |
|---|---|
| `Clock` | Steps the springs and tells its listeners. Attached, it follows the display. Detached, call `step(dt)` yourself |
| `ClockMixin` | Gives a `State` its own `clock`, which ends with the widget and follows Reduce Motion |
| `Spring` | A number `x` that chases `target`. `response` is roughly the seconds it takes; `damping` 1 never overshoots |
| `spring.to` | Go there from wherever it is now, keeping its speed |
| `spring.snap` | Be there now: for following a finger |
| `spring.kick` | A nudge that settles back: a wobble or a shake |
| `clock.after(seconds, f)` | Do something later, in animation time |
| `clock.busy(who, yes)` | Keep frames coming for movement that is not a spring |
| `landing`, `rubber`, `lerp`, `unit`, `ramp`, `smooth` | Where a flick stops, a drag past its limit, and small sums |

## Rules

- Change plain state at once on a touch, and let springs chase it.
- Use `clock.after`, never `Timer` or `Future.delayed`, so tests see the same frames every time.
- Pair every `busy(this, true)` with a `busy(this, false)`, or the screen never rests.
- `remove` a spring that was made for one short-lived thing.
- Under Reduce Motion springs arrive quickly and never overshoot. Check `clock.reduceMotion` before a kick, a wobble or anything that loops.

## Code and tests

`lib/src/motion.dart`. Every widget test runs on it. "Goes quiet when nothing moves" in the test files checks that it sleeps.
