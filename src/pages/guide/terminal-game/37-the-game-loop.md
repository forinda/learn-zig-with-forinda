---
title: "The game loop"
description: "Draw, read input, update, sleep, again: variable and fixed timesteps, the accumulator that turns real time into fixed steps, sleeping, speeding up and pausing, and why fixed steps make the game the same everywhere."
group: "A terminal game"
order: 5
step: 37-game-loop
---

# The game loop

The live race moves a kilometre at a time, with a fixed pause between: jerky, and only as fast as kilometres come.
A game redraws many times a second, reads keys every time, and moves the world on by however much time really
passed. That cycle is the **game loop**, every game has one, and the important question about it is how the world
moves on.

## Draw, read, update, sleep

```text
loop:
    draw the frame
    read the keys
    move the world on
    sleep a little
```

Sleeping stops the loop using a whole processor core to redraw the same frame thousands of times a second. About
30 frames a second is smooth enough for text: a 33 ms sleep.

```zig
try io.sleep(.fromMilliseconds(33), .awake);
```

Sleeps are never exact. Thirty of them:

```text
30 sleeps of 33 ms took 992.2 ms
```

Two milliseconds more than asked, and on a busy machine much more. So a loop can't assume each frame took 33 ms; it
has to measure.

## Moving the world: by the real time, or in fixed steps

**Variable timestep**: measure how long the frame took, and move everything on by exactly that.
`position += speed * frame_s`. Simple, and the world moves at the right speed. But the result depends on how big
the steps were. A rider whose speed depends on where it is, over 5 km, stepped four ways:

```text
steps of 0.017 s: finishes at 485.52 s
steps of 0.033 s: finishes at 485.53 s
steps of 0.100 s: finishes at 485.60 s
steps of 1.000 s: finishes at 486.00 s
```

The same race, four answers, depending on the frame rate. On a fast machine and a slow one, or with a game that
stutters for a moment, the race comes out differently. For a race the player wants to replay or compare, that's a
bug.

**Fixed timestep**: the world always moves in steps of the same size (the game's is one race second), however
often frames are drawn. Real time decides only *how many* steps to run.

## The accumulator

Each frame, add the real time that passed (scaled by the game's speed) to a running total; run one step for each
whole step it holds; keep the rest for next frame:

```zig
self.owed_s += real_s * self.speed;
var steps: u32 = 0;
while (self.owed_s >= 1 and steps < self.max_steps) : (steps += 1) self.owed_s -= 1;
```

```mermaid
flowchart TB
    frame["a frame: real time passed"] --> add["add it to what's owed"]
    add --> check{"a whole step owed?"}
    check -- yes --> step["run one race step"]
    step --> check
    check -- no --> keep["keep the rest for next frame"]
```

At 20× speed and 30 frames a second, a frame is worth about 0.67 race seconds: most frames run no step or one,
and the leftovers add up, so no time is lost or invented.

### Don't chase a stall

If the machine freezes for a minute (a laptop lid closed), the next frame owes 1 200 steps. Running them all at
once freezes the game again while it catches up. So the clock runs at most `max_steps` per frame and **drops** the
rest: after a stall, the race carries on from where it was, slightly behind real time, instead of rushing.

### Speed and pause, for free

The game's speed is just the scale on real time (`real_s * self.speed`), and pausing is adding nothing. Neither
touches the race itself, which is why the race comes out identical at 1×, 20× or 60×, paused or not.

::: tip Try it
Change the frame sleep to 100 ms (10 frames a second), then 5 ms (about 200). Does the race's result change? Does
it look different?
:::

## Which loop when

| The world | Use | Because |
|---|---|---|
| must come out the same every time (races, replays, networked games) | a fixed timestep with an accumulator | the steps don't depend on the frame rate |
| only has to look right, and nothing depends on exact results | a variable timestep | simplest |
| moves only when something happens (a menu, a board game) | no loop timing: wait for input | nothing to update between keys |
| has to keep up with real time after stalls | fixed steps, capped per frame, backlog dropped | no catching-up freeze |

What goes wrong with the wrong one: a variable timestep gives different races on different machines (and the
networked race in Part 12 would split into two different races); a fixed timestep with no cap freezes after every
stall.

## In the game

Live races run in real time now: about 30 frames a second, the race moving at 20× by default, `+` and `-` for 1×,
5×, 20× and 60×, space to pause. A new file, `loop.zig`, with the clock:

<<< @/code/steps/37-game-loop/src/loop.zig#clock

In `playRace`, the loop: draw, read every key pressed since last frame, sleep, then run the steps the clock says
(when not live, one step per round, as fast as it goes, as before):

<<< @/code/steps/37-game-loop/src/main.zig#loop

The frame's header now shows the speed, and `paused`. The tests include the one that matters most: the same race
at 1, 7 and 60 frames a second ends identically:

<<< @/code/steps/37-game-loop/src/loop.zig#tests

Run it in a terminal (or copy `code/steps/37-game-loop`). The header, early on and after pressing `+` and space:

```text
Compile Pass  start  0:03  20x
Compile Pass  km 1  2:21  60x  paused
```

The game's files (`loop.zig` is new; `main.zig` and `keys.zig` changed):

::: code-group
<<< @/code/steps/37-game-loop/src/main.zig [main.zig]
<<< @/code/steps/37-game-loop/src/loop.zig [loop.zig]
<<< @/code/steps/37-game-loop/src/keys.zig [keys.zig]
<<< @/code/steps/37-game-loop/src/terminal.zig [terminal.zig]
<<< @/code/steps/37-game-loop/src/screen.zig [screen.zig]
<<< @/code/steps/37-game-loop/src/road.zig [road.zig]
<<< @/code/steps/37-game-loop/src/race.zig [race.zig]
<<< @/code/steps/37-game-loop/src/course.zig [course.zig]
<<< @/code/steps/37-game-loop/src/field.zig [field.zig]
<<< @/code/steps/37-game-loop/src/text.zig [text.zig]
<<< @/code/steps/37-game-loop/src/input.zig [input.zig]
<<< @/code/steps/37-game-loop/src/map.zig [map.zig]
<<< @/code/steps/37-game-loop/src/season.zig [season.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/diffs/37-game-loop.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/terminal-game/37-the-game-loop) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
