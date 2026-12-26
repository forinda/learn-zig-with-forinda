---
title: "One matrix for all"
description: "Check your understanding of the extra 1, chains of changes, turning round a point, undoing, and cameras."
group: "Transforms"
order: 3
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 35
step: 14-one-matrix-for-all
competency: "I can put moves, turns, scaling and a camera into one matrix, and undo them"
---

# One matrix for all

**Read first:** [One matrix for all](/maths/transforms/14-one-matrix-for-all) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz Why does every point get an extra 1?
- [ ] To make the numbers a power of two
- [x] So that the third column is added exactly once, and that moves the point
- [ ] It's the size of the point
- [ ] It counts how often the point has moved

The other columns are multiplied by x and y. This one is multiplied by 1, whatever the point is.
:::

::: quiz You move a drawing to 3, 0 first, and then turn it by 90 degrees. Where's its middle now?
- [ ] At 3, 0
- [x] At 0, 3
- [ ] At 0, 0
- [ ] At -3, 0

A turn goes round 0, 0, so it carries the drawing along. To turn it on the spot, turn first and then move.
:::

::: quiz How do you undo "scale, then turn, then move"?
- [ ] Undo the scale, then the turn, then the move
- [x] Undo the move, then the turn, then the scale
- [ ] Do all three again
- [ ] In any order, as they're all undone in the end

The last one first, like shoes and socks.
:::

::: quiz The camera moves 2 up. What happens to the picture?
- [x] Everything goes 2 down
- [ ] Everything goes 2 up
- [ ] Everything gets larger
- [ ] Nothing, as only the camera moves

The camera's matrix moves the world the other way.
:::

## Predict

```zig
const place = chain(&.{ move(1, 0), from(matrix.scale(2, 2)), move(0, 3) });
const p = put(place, .{ .x = 1, .y = 1 });
```

::: quiz What is `p`?
- [ ] 3, 5
- [x] 4, 5
- [ ] 4, 8
- [ ] 2, 4

The move gives 2, 1, the scale 4, 2, and the last move 4, 5. The first move was made twice as large as well.
:::

## Fix it

```zig
pub fn chain(changes: []const Place) Place {
    var all = from(matrix.same);
    for (changes) |next| all = all.times(3, next);
    return all;
}
```

```text
error: 'place.test.the order matters: move and turn, or turn and move' failed:
       actual 3, not within absolute tolerance 0.0001 of expected 0
```

::: quiz Two moves in a chain work, and a move with a turn doesn't. Why?
- [x] The next change must stand on the left: `next.times(3, all)`
- [ ] `all` should start with zeros
- [ ] A turn can't be put into a 3 × 3 matrix
- [ ] The list of changes has to be sorted

The point stands on the right, so the matrix nearest to it is done first. Two moves come out the same in either order, and so they hide the bug.
:::

## Build it

### Exercise

A map you can explore. Put ten houses in a world that's much larger than the picture, each with its own place, size and turn. Then read commands from the keyboard, one for each line: `w`, `a`,
`s` and `d` move the camera, `+` and `-` zoom, and `q` and `e` tilt it. After each command, draw the world again. The camera has to move the way you see it, also when it's tilted: `w` always goes up on the *screen*. Tests first: what the camera
looks at is in the middle, zooming doesn't change that, and undoing the camera gives a point back.

```sh
zig build test --summary all
```

## Stretch

Undo it. For a matrix with a determinant that isn't 0, there's another one that takes every point back. Find it by yourself: which two arrows must it have, so that
`back.after(m)` is `same`? Start with a scale, then a turn, then a slant, and only then look for a rule for all of them. The determinant is in it. Test it with twenty matrices, and
decide what your function returns when there's no way back.
