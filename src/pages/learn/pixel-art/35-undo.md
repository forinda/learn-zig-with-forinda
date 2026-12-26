---
title: "Undo"
description: "Check your understanding of changes instead of copies, going back and forth, and what counts as one step."
group: "Pixel art"
order: 4
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 45
step: 35-undo
competency: "I can give any program undo and redo with a list of changes, and test it with random keys"
---

# Undo

**Read first:** [Undo](/maths/pixel-art/35-undo) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz Why does a change keep the mark from before, and not only the new one?
- [ ] To see how old the picture is
- [x] Without it, undo wouldn't know what to put back
- [ ] For redo
- [ ] To save memory

Redo needs `after`, and undo needs `before`.
:::

::: quiz You pour paint, and 40 pixels change. How many steps is that?
- [x] One step with 40 changes
- [ ] 40 steps with one change each
- [ ] 40 steps with 40 changes
- [ ] It depends on the size of the picture

A step is what you did, and you did one thing.
:::

::: quiz You undo three steps and then paint. What happens to the three?
- [ ] They're done again, on top of the new one
- [ ] They stay, and redo still brings them back
- [ ] They're put before the new one
- [x] They're cut off, because they belonged to a picture that doesn't exist any more

The new step takes their place. After it, there's nothing left to redo.
:::

::: quiz The random test doesn't know what the picture should look like. What does it check?
- [ ] That there's at least one step
- [ ] That no key crashes the program, and nothing else
- [x] That all the way back is the empty picture, and all the way forth the last one
- [ ] That the picture is different each time

That has to be true for every row of keys, so the test can type whatever it likes.
:::

## Predict

```zig
var history: History = .{};
try history.record(gpa, "...", "r..");
try history.record(gpa, "r..", "rrr");
try history.record(gpa, "rrr", "rrr");
std.debug.print("{d} {d}", .{ history.done, history.changes.items.len });
```

::: quiz What does it print?
- [ ] `3 3`
- [ ] `3 6`
- [x] `2 3`
- [ ] `2 4`

The third call changes nothing, so it isn't a step. The first has one change, and the second has two.
:::

## Fix it

```zig
pub fn record(history: *History, gpa: std.mem.Allocator, before: []const u8, after: []const u8) !void {
    if (std.mem.eql(u8, before, after)) return;

    for (before, after, 0..) |b, a, i| {
        if (a != b) try history.changes.append(gpa, .{ .pixel = @intCast(i), .before = b, .after = a });
    }
    try history.ends.append(gpa, history.changes.items.len);
    history.done += 1;
}
```

```text
error: 'history.test.a step after going back cuts off what came next' failed:
```

::: quiz Undo works, until you go back and paint something. From then on it puts back the wrong things. What's missing?
- [ ] `done` has to be set to the length of `ends`
- [x] Before the new step, `changes` and `ends` have to be shortened to the steps that are done
- [ ] The changes have to be sorted by pixel
- [ ] `before` and `after` are swapped

The undone steps are still in the list, in front of the new one. So `done` points at an old step, and not at the one you just made.
:::

## Build it

### Exercise

Show the history. Beside the picture there's a small column with the last ten steps, each with its name ("line", "fill", "pen") and how many pixels it changed. The next step to be undone is marked, and undone ones are grey. With `[` and `]` you jump five steps at once.

Tests first: the names match the keys that were typed, jumping past the beginning stops at the empty picture, and a new step after going back takes the names of the cut off steps away too.

```sh
zig build test --summary all
```

## Stretch

Sprites for a whole team: write a function that takes a palette and a mark, and returns a palette with another colour for that mark. Then let five riders pass, each in another jersey, and with the [hues](/maths/colour/25-lightness-strength-and-hue) spread evenly round the circle.
