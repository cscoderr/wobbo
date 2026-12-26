# The sticker format

A drawing is a few lines of plain text. The Flutter package, the editor and the AI all read and write the same thing. Files end in `.sticker` and can hold many drawings.

```
# A comment.
@egg
f ffb020 E 150,160 100 120 0
eye 116,150 22,28 4 17
eye 184,150 22,28 -4 17
?calm s 6b3a00 9 C 126,210 150,222 174,210
?happy f 6b3a00 S 110,200! 150,208 190,200! 178,234 150,246 122,234
```

`@name` starts a drawing on a 300 x 300 canvas. `@name 120 62` gives it another size. x goes right, y goes down.

Then one shape a line, **back to front**:

| Line | Draws |
|---|---|
| `f COLOUR path` | a filled shape |
| `s COLOUR width path` | a line with round ends |
| `d COLOUR width on off path` | a dashed line |
| `clip path` ... `endclip` | the shapes between show only inside the path. No clips inside clips |
| `eye x,y rx,ry tilt pupil` | an eye that blinks and looks around. Not inside a clip |

`COLOUR` is `RRGGBB`, or `RRGGBBAA` to see through it, or [a name](#colours-and-outfits).

Paths:

| Path | Shape |
|---|---|
| `S x,y x,y x,y ...` | smooth closed blob through the points |
| `C x,y x,y ...` | smooth open curve |
| `P x,y x,y x,y ...` | straight-sided closed shape |
| `L x,y x,y ...` | straight open line |
| `E x,y rx ry tilt` | ellipse; tilt in degrees |
| `R x,y width height radius` | rectangle with round corners, from its top left |
| `B x,y:bulge x,y:bulge ...` | closed run of round bumps, for hair, wool and clouds. Go clockwise; bulge is about 0.2 to 0.4 |

In `S` and `C`, `!` after a point makes it a corner: `112,196!`.

**States.** A line that starts with `?happy` shows only in that state; a line without one always shows. `?happy,wink` shows in both, and `?!asleep` in every state but that one. Any word works. The built-in characters are drawn `calm`, `happy` and `sad`.

With eyes, a drawing also knows these states without a line of its own: `asleep`, `sleepy`, `wink`, `laugh`, `surprised` and `angry`.

## Bringing it to life

All of this is optional.

```
@robot
start asleep
part arm 208,190
f 9aa7b8 R 90,90 120 140 24
~arm s 9aa7b8 20 L 208,190 250,130
eye 125,140 16,20 0 11
eye 175,140 16,20 0 11
move wave 2 arm turn -10 20 -10
state calm play wave then asleep 5
on tap asleep calm
```

This robot starts asleep. A tap wakes it, it waves, and it dozes off again after 5 seconds.

| Line | Does |
|---|---|
| `start STATE` | the state it begins in; `calm` without it |
| `part NAME x,y` | names a piece that moves as one, and the point it turns round, like a shoulder |
| `part NAME x,y on PART` | the same, but it goes along with another part, like a hand on an arm. That part comes first |
| `~NAME` before a shape | puts the shape in that part. Eyes and whole clips too |
| `move NAME SECONDS PART turn a b c ...` | turns the part through those degrees, evenly spread over the time, eased, again and again |
| the same with `x`, `y`, `size`, `wide` or `tall` | slides it that far, or scales it in per cent: evenly, or one way only. Lines with the same move name play together |
| `state NAME ...` | what a state means, in any of these words: |
| `eyes L R` | how open each eye is: 1 open, 0 shut, -1 shut and smiling, 1.2 wide. One number does both |
| `look x,y` | where the eyes point, from -1 to 1 |
| `like STATE` | borrows that state's shapes |
| `play MOVE,MOVE` | plays these moves. A move that no state names plays always |
| `then STATE SECONDS` | goes there by itself |
| `do ACTION` | after `then`: does this on the way. `state calm then calm 3 do spin` stays calm and spins every 3 seconds |
| `on EVENT STATE` | goes there when something happens. `tap` works by itself; your app can fire any other word |
| `on EVENT FROM STATE` | the same, but only while in `FROM` |
| `on EVENT ... do ACTION` | does something as well, or instead: `on tap do spin`, `on tap happy do hop` |

The actions are `hop`, `spin`, `flip`, `shake`, `grow` and `squash`. They move the whole drawing once, and work on things without a face.

## Depth, and things that hang loose

```
@pup
part head 150,180
part ear 90,80 on head
f ffb35c E 150,240 60 50 0
~head f ffb35c E 150,120 80 70 0
~ear f c9803a E 80,120 18 44 10
~head eye 120,115 18,22 0 13
~head eye 180,115 18,22 0 13
follow head 7 5
swing ear 24
```

| Line | Does |
|---|---|
| `follow PART X Y` | the part leans up to that far towards what the eyes look at. A whole head moves 5 to 8, and a nose on it 3 or 4 more. Below 0 it leans away, for hair at the back |
| `swing PART DEGREES` | the part hangs from its point, and trails behind when what it is on moves, or when the whole drawing hops or leans. It never goes further than about that |

Both stop under Reduce Motion and with `moves: false`.

## Colours and outfits

```
color fur f2a44f
color dark fur -15
choice hat none beret cap
f fur E 150,150 90 90 0
f dark E 150,220 60 20 0
?hat=beret f 3d6bff E 150,60 70 24 0
?hat=beret,cap s 2b2f45 6 L 90,72 210,72
```

| Line | Does |
|---|---|
| `color NAME RRGGBB` | names a colour, so that an app can change it. A name is a word that does not read as a colour itself |
| `color NAME OTHER -15` | the same colour as another, 15 per cent darker. Above 0 is lighter. It goes along when the other one is changed |
| `choice NAME A B ...` | something with several looks, whatever the state. It begins with the first |
| `?NAME=A` before a shape | shows only with that look. `?hat=beret,cap` with either, and `?!hat=none` with any but that one. It goes together with a state: `?happy ?hat=cap` |

In Flutter: `Sticker('fox', colors: {'fur': Colors.teal}, choices: {'hat': 'beret'})`, or `controller.choose('hat', 'beret')`.

## Shows, and things that fly off

```
state building look -.4,.8 play build
state dropping eyes -1 like happy play jump
bits confetti 150,60 34 dropping
show drop building 1.8 surprised .7 dropping 2.8 do grow
on tap show drop
```

| Line | Does |
|---|---|
| `show NAME STATE SECONDS STATE SECONDS ...` | a little play: those states one after another, and then back to where it was. Each may end with `do ACTION`. The moves of each state begin at the beginning |
| `on EVENT show NAME` | starts it. Your app can too: `controller.show('drop')` |
| `bits KIND x,y SIZE` | little things that fly from there: `zzz`, `hearts`, `tears`, `confetti`, `stars` (they go round), `notes` or `sparkles` |
| `bits KIND x,y SIZE STATE on PART` | only in that state, and going along with that part. Both may be left out, and states are written as after `?` |

Anything else that changes the state ends a show.

## Numbers from your app

A drawing can follow a number, such as a charge, a rating or a score.

```
@battery
input charge 0 100 60
part level 150,262
~level f 58d68d R 80,60 140 202 12
tie charge level tall 0 100
when charge <= 0 asleep
when charge < 20 sad
when charge >= 100 happy
```

| Line | Does |
|---|---|
| `input NAME FROM TO` | a number your app can set, and its two ends. A third number is where it begins; `FROM` without it |
| `tie INPUT PART turn a b c ...` | the part follows the input: at `a` when it is at `FROM`, at the last one when it is at `TO`, and evenly spread between. It gets there on a spring |
| the same with `x`, `y`, `size`, `wide` or `tall` | as in a move. A part scales from its own point, so put that at the bottom of what should fill up |
| `when INPUT < NUMBER STATE` | the state to be in while that is true. Also `<=`, `>`, `>=` and `=`. The first line that is true wins |

While a `when` line is true, its state stands in for the starting one: after `then calm`, a battery that is nearly empty is sad again. A picture of a drawing, like an SVG, shows its parts where they were drawn.

In Flutter: `Sticker('battery', inputs: {'charge': 40})`, or `controller.set('charge', 40)`.

The white sticker border follows every `f` and `s` outside a clip by itself. Do not draw it.
