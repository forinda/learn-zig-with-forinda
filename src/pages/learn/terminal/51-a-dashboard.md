---
title: "A dashboard"
description: "Check your understanding of work with a budget, records that never overflow, axes of tens, and terminals that survive a crash."
group: "Terminal"
order: 7
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 70
step: 51-a-dashboard
competency: "I can build an app for the terminal that works and draws at the same time, and leaves the terminal in order even after a crash"
---

# A dashboard

**Read first:** [A dashboard](/maths/terminal/51-a-dashboard) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz The network learns for 20 milliseconds in each frame, and then it stops. Why?
- [ ] It would learn too much
- [x] So that keys and drawing get their turn many times each second
- [ ] The rate is only right for that long
- [ ] Zig allows no more

Work with a budget: as much as fits into a frame, and the rest in the next one.
:::

::: quiz The rate is too high. What happens?
- [ ] It learns faster, but it needs more memory
- [ ] It learns the wrong picture
- [ ] Nothing, the rate only changes the colours
- [x] Each step jumps over the goal, and if it's much too high, the weights grow until they're no numbers any more

In our program, 0.1 already gets stuck, and 0.3 breaks in the first round.
:::

::: quiz On an axis of tens, a curve goes down as far from 1 to 0.1 as from 0.1 to what?
- [ ] 0
- [ ] 0.05
- [x] 0.01
- [ ] −0.8

The same way down is always a tenth. It never gets to 0.
:::

::: quiz Why isn't `defer` enough to put the terminal back?
- [x] After an index out of bounds, for example, Zig stops the program, and no `defer` runs
- [ ] `defer` is too slow
- [ ] `defer` doesn't run after an error
- [ ] It is enough

After an error, `defer` does run. But a panic is no error that is passed on, it's the end. Only `panic` itself can still do something.
:::

## Predict

```zig
var record: Record = .{}; // 256 places
for (0..300) |i| record.push(@floatFromInt(i));
std.debug.print("{d} {d} {d}\n", .{ record.count, record.len, record.each });
```

::: quiz What does it print?
- [ ] `300 256 1`
- [ ] `256 44 2`
- [ ] `300 172 2`
- [x] `300 150 2`

At 256 it's full, and they become 128. From now on, two numbers make one, so the other 44 fill 22 places. 128 + 22 = 150.
:::

## Fix it

`area.height` is a `usize`. The picture may be 24 lines high, and each line has two pixels.

```zig
const width, const height = fit(photo, @min(area.width, 64), 2 * @min(area.height, 24));
```

```text
error: 'dashboard.test.every key at every size, and nothing crashes or leaks' terminated with signal ABRT with stderr:
panic: integer overflow
```

::: quiz In small windows it works. In large ones it crashes. Why?
- [ ] `usize` is too small for a window
- [ ] `fit` divides by 0
- [x] `@min` with 24 can't be more than 24, so Zig gives it the type `u5`, and 48 doesn't fit into that
- [ ] The photo is too small

A `u5` ends at 31. `@min(2 * area.height, 48)` doubles it first, while it's still a `usize`.
:::

## Build it

### Exercise

The network can paint at any size. So let the key `s` save its painting with 640 × 480 pixels as `painted.ppm`, and show "saved" in the state panel for two seconds. Then open it next to the goal, enlarged with `resize.between`. Which one do you like better?

Tests first: the file has the right size, and `photo.read` can read it again. A photo that's higher than it's wide keeps its shape. If the folder can't be written to, the app says so and goes on learning.

```sh
zig build test --summary all
```

## Stretch

The ring has 180 × 60 points, however large it is. With 200 columns, it gets holes. How many points does it need, so that no letter is left out? And can you find it out without trying?
