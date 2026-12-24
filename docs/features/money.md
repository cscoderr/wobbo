# Money

Two parts for apps with money in them.

## `RollingMoney`

```dart
RollingMoney(284500)                            // $284,500
RollingMoney(1999, symbol: '€', decimals: 2)    // €19.99
RollingMoney(balance, hidden: true)
```

- The value is a whole number in the smallest unit, so no cents are lost to rounding. `decimals` places the point, from 0 to 4.
- Every digit rolls on its own spring.
- `separator` and `point` follow the country's way of writing.
- `hidden` shows dots, and screen readers hear `hiddenLabel`. Otherwise they hear the amount as plain text.

## `CoinJar`

```dart
CoinJar(coins: (saved / goal * CoinJar.capacity).floor(), icon: 'plane')
```

- Raise `coins` and they fall in one by one. The jar has a face, and is pleased about it.
- It holds `CoinJar.capacity` coins, which is 40. More than that shows as full.
- `icon` is a sticker on the glass that shows what the money is for.
- `onCoinLanded` comes once for each coin, a good moment for haptics. `onFull` comes when it is full.
- Under Reduce Motion it fills at once.

## Code and tests

`lib/src/rolling_money.dart`, `lib/src/coin_jar.dart`. Tests: `test/widgets_test.dart`.
