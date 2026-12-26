## 0.3.0

- New lines: `follow`, `swing`, `color`, `choice`, `show`, `bits`, and `part NAME x,y on PART`, with `Follow`, `Swing`, `Dye`, `Choice`, `Show` and `Bits`.
- `Art.dressed`: a drawing in other colours and another outfit.
- `artFromSvg`: begin with an SVG.
- `ReadyMove`: twelve moves to put on any part.
- `adviceFor`: what would make the movement of a drawing better.
- `toSvg` takes `look`.
- **Breaking:** `Shape.color` may be the name of a colour. Use `Art.dressed` or `Script.hex` to get RRGGBB. A drawing without `color` lines is as before.

## 0.2.0

- Numbers from an app: `Input`, `Tie` and `When`, written as `input`, `tie` and `when`.
- `Way.wide` and `Way.tall` stretch one way only. **Breaking:** a `switch` over `Way` has to handle them.

## 0.1.0

- First version: read, write, reshape and export drawings.
