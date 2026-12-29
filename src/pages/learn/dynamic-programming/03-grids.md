---
title: "Grids"
description: "Check your understanding of how one row holds two rows' worth of information, why the memory limit fails before the time limit, and what one operator's change does."
group: "Dynamic programming"
order: 3
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 33-grids
competency: "I can say what a table costs in time and memory before I fill it"
---

# Grids

**Read first:** [Grids](/contests/dynamic-programming/03-grids) in Contests. This lesson checks you understood
it.

## Recall

::: quiz In `countRoutes`, what does `row[c]` hold at the moment it is read?
- [ ] This row's value, already computed
- [x] The cell above — it becomes this row's value only when it is written
- [ ] The sum of both rows
- [ ] The number of blocked cells so far

Which is why `row[c] + row[c - 1]` is "from above, plus from the left" with one array.
:::

::: quiz What is the difference between counting routes and finding the cheapest one?
- [ ] A different loop order
- [x] One operator: `min` where the counting had `+`
- [ ] A second array
- [ ] The direction of the sweep

Recognising that is most of what "which family is this?" means.
:::

::: quiz A 10,000 × 10,000 grid: what fails first, and at what size?
- [ ] The time, at 100 million cells
- [x] The memory — the whole table is 762 MB, already past most limits, while one row is 78 KB
- [ ] Neither; it is a reasonable size
- [ ] The count overflows before either

The 76 GB case is obviously impossible. The 762 MB case is the one that catches people.
:::

::: quiz Costs run 1 to 9 and the cheapest route averaged 2.79 per cell. Why so far below 5?
- [ ] Because the route is short
- [x] Because with a choice at every cell there is a great deal of room to avoid the expensive ones
- [ ] Because the costs are not uniformly distributed
- [ ] Because the corners are cheaper

A long path with a choice at every step does much better than the average of its options.
:::

## Predict

::: quiz A 3 × 3 grid with the centre cell blocked. How many routes from top-left to bottom-right, moving only
right or down?

- [x] 2 — right-right-down-down and down-down-right-right
- [ ] 6, as if nothing were blocked
- [ ] 4
- [ ] 0

Of the six routes in an open 3 × 3, four pass through the centre.
:::

## Fix it

::: quiz This returns 1 for a grid whose start is blocked. What is wrong?

```zig
for (0..rows) |r| {
    for (0..cols) |c| {
        if (r == 0 and c == 0) {
            row[c] = 1;
        } else if (blocked[r * cols + c]) {
            row[c] = 0;
        } else if (c > 0) {
            row[c] += row[c - 1];
        }
    }
}
```

- [ ] The `c > 0` branch should be `c >= 0`
- [x] The start is special-cased *before* the blocked check, so a blocked start is still given a route
- [ ] `row` is not cleared
- [ ] The rows and columns are transposed

Every other cell handles blocking correctly, so only an input with a blocked corner shows it — which is why the
step tests both corners.
:::

## Build it

```text
$ cd code/projects/contests/steps/33-grids
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

Both loops are checked against their own recurrences on 500 random grids each, plus a blocked centre, a blocked
start, a blocked finish, a single cell, and a single row.

### Exercise

Add a third move — diagonal — and work out what changes. The recurrence gains one term; does the one-row trick
still work, and if so why? Say it in terms of which cells `row[c]` holds at the moment of each read, before you
run anything.

Then make the counting version usable. Take it modulo $10^9 + 7$ so the answer means something at
20,000 × 20,000, and check against the unmodulated version on small grids where both fit. Then say what the
modulus costs per cell, measured rather than guessed.
