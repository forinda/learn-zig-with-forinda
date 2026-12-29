---
title: "A recurrence, then a loop"
description: "Check your understanding of why the recurrence comes first, what the sweep direction decides, and how to say what a table costs before filling it."
group: "Dynamic programming"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 31-recurrences
competency: "I can turn a problem into a recurrence and then into a loop"
---

# A recurrence, then a loop

**Read first:** [A recurrence, then a loop](/contests/dynamic-programming/01-recurrences) in Contests. This
lesson checks you understood it.

## Recall

::: quiz What makes the exponential recursion into a dynamic programming problem?
- [ ] That it has a base case
- [x] That there are only $n \cdot (room + 1)$ distinct questions, so the repeated ones are the entire cost
- [ ] That the values are whole numbers
- [ ] That it can be written as a loop

At 28 items there are 1,708 distinct questions and the recursion asked about 270 million.
:::

::: quiz What does the downwards sweep over `r` achieve?
- [ ] It visits the heaviest items first
- [x] It makes each item read the row as it was *before* that item, so the item can be used at most once
- [ ] It avoids an overflow
- [ ] It keeps the row sorted

Sweeping upwards answers a different question — each item usable any number of times — and answers it correctly.
:::

::: quiz In the knapsack loop, what drives the memory?
- [ ] The number of items
- [x] `room` alone, because only one row is kept
- [ ] The largest value
- [ ] Both, multiplied

Which is why 100,000 items and 10,000 room fits in 78 KB.
:::

::: quiz A problem says $n \le 100{,}000$ and $room \le 100{,}000$. What does that tell you?
- [ ] To use one row instead of a table
- [ ] To use 64-bit values
- [x] That this recurrence is the wrong idea — $n \cdot room$ is $10^{10}$ cells, and no tidier code fixes that
- [ ] Nothing, until you measure it

Working the product out takes ten seconds. Discovering it after writing the loop takes an hour.
:::

## Predict

::: quiz One item of weight 3 and value 10, and a bag of room 10. What does `best` return, and what does
`bestRepeating` return?

- [x] 10 and 30 — once-only takes it once, repeating fits three of them
- [ ] 10 and 10, since there is only one item
- [ ] 30 and 30
- [ ] 10 and 33

The two functions differ by the direction of one `while`, and the step has a test pinning exactly this
difference.
:::

## Fix it

::: quiz This knapsack loop reports values that are too large. What is wrong?

```zig
for (items) |item| {
    if (item.weight > room) continue;
    var r: u32 = item.weight;
    while (r <= room) : (r += 1) {
        row[r] = @max(row[r], row[r - item.weight] + item.value);
    }
}
```

- [ ] The guard should be `>=`
- [x] The sweep runs upwards, so `row[r - w]` may already include this item and the item gets used more than
  once
- [ ] `@max` should be `@min`
- [ ] `row` should be cleared inside the item loop

Nothing about it looks wrong, and on inputs where no item is worth repeating it gives the right answer. That is
what makes it a bug worth being able to name rather than spot.
:::

## Build it

```text
$ cd code/projects/contests/steps/31-recurrences
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

The tests check the loop against the recurrence it came from — the recursion is the specification — on 300
random cases each for the once-only and repeating versions, plus a worked example, an item heavier than the bag,
empty inputs, and the sweep direction.

### Exercise

Report which items were taken, not only the total. Keep enough information to walk the choice back, then check
that the items named really do fit in the room and really do add to the reported value. A total that matches
proves neither.

Then work out, on paper, the table size for three problems before coding any of them: 1,000 items and room
1,000,000; 50 items and room $10^9$; 20 items and room $10^{18}$. For each, say whether the knapsack recurrence
is usable, and if not, what in the limits told you.
