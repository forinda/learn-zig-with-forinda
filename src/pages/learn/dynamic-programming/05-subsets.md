---
title: "Sets and digits"
description: "Check your understanding of why n <= 20 names the technique, why sets are filled in decreasing order, and what the leading-zero bug revealed about the state."
group: "Dynamic programming"
order: 5
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 30
step: 35-subsets
competency: "I can recognise which dynamic programming family a problem belongs to"
---

# Sets and digits

**Read first:** [Sets and digits](/contests/dynamic-programming/05-subsets) in Contests. This lesson checks you
understood it.

## Recall

::: quiz What is the state in the tour problem?
- [ ] The current place
- [ ] The number of places visited
- [x] The set of places already visited, plus where you are now
- [ ] The cheapest tour so far

A description of what has happened, not a place in the input — which is what separates this family from the
first four.
:::

::: quiz Why are the sets filled in decreasing numerical order?
- [ ] To visit place 0 last
- [x] Because `done | bit(next)` is always numerically larger than `done`, so a set depends only on larger ones
- [ ] To keep the bits packed
- [ ] Because the answer is at set 0

Same reasoning as the interval family: read the dependency off the recurrence, then pick the order that
satisfies it.
:::

::: quiz A problem says $n \le 20$. What does that tell you?
- [ ] That brute force will fit
- [x] That it is probably a bitmask problem — $2^{20} \times 20$ is twenty million cells, and 22 would already
  be 704 MB
- [ ] That the answer is small
- [ ] Nothing in particular

Unusual, small limits are the problem setter naming the technique.
:::

::: quiz Why is the digit table only 836 cells for a limit of $10^{18}$?
- [ ] Because most numbers are rejected early
- [x] Because its size follows the number of digits, never the number itself
- [ ] Because the count fits in a u64
- [ ] Because the memo is cleared between digits

Nineteen digits, eleven previous-digit values, two flags, two flags: 19 × 11 × 2 × 2.
:::

## Predict

::: quiz Without the `started` flag, what does `countNoRepeats(19)` return, and why?

- [x] 18 — the number 0 is padded to `00`, which fails the no-repeat test, so it is wrongly excluded along
  with 11
- [ ] 19, since 0 has only one digit
- [ ] 20, since nothing is excluded
- [ ] 10, since only single digits qualify

This was a real bug in the step. The test that counts one number at a time is what found it.
:::

## Fix it

::: quiz This digit counter returns a number that is far too large. What is missing?

```zig
fn walk(digits: []const u8, i: usize, prev: usize) u64 {
    if (i == digits.len) return 1;
    var total: u64 = 0;
    var d: u8 = 0;
    while (d <= 9) : (d += 1) {
        if (prev != 0 and prev - 1 == d) continue;
        total += walk(digits, i + 1, @as(usize, d) + 1);
    }
    return total;
}
```

- [ ] The memo table
- [x] The `free` flag — without it every digit runs to 9, so it counts numbers above the limit as well as below
- [ ] The `started` flag
- [ ] The base case should return 0

The memo would make it faster and no less wrong. For `limit = 20` this counts every two-digit arrangement, not
only those up to 20.
:::

## Build it

```text
$ cd code/projects/contests/steps/35-subsets
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

The tour is checked against every order on 200 random graphs. The digit counter is checked against counting one
number at a time for twelve limits up to 523,456, plus a test pinning the `free` flag.

### Exercise

Recover the tour itself, not just its cost: record which `next` won for each state, then walk it and check the
order visits every place exactly once and returns to 0. A cost that matches proves nothing about the order.

Then write a digit problem of your own — "how many numbers up to $10^{18}$ have digits that never decrease" is a
good one — and before writing the loop, list the state's components and say what each is for. Then check it
against counting one at a time up to a few hundred thousand. If your first answer is off by one, look for a case
like the leading zero: a state that is missing a component rather than a loop that is missing a bound.

## Stretch

Six families, one method. These three are about the method rather than the families.

- **Find the family from the limits alone.** Collect ten problem statements and, reading only the constraints,
  say which family each belongs to and what the table would cost. $n \le 20$ says bitmask; $n \le 5000$ with an
  interval flavour says $O(n^2)$ and not $O(n^3)$; a limit of $10^{18}$ says digits. Then read the problems and
  check how often the limits alone were enough.
- **Measure the recursion-with-a-memo against the loop.** Every recurrence here can be run top-down with a memo
  instead of bottom-up as a loop. Implement one family both ways and measure: the memo saves writing the loop
  order and costs recursion overhead and a `filled` array. Say at what size the difference stops mattering, with
  numbers.
- **Break one on purpose.** Take the interval loop and run it over `lo` and `hi` instead of lengths. It will not
  crash; it will give answers. Work out how far off they are, and whether the error is always in one direction.
  An algorithm that fails loudly is a gift; this family fails quietly, and knowing what quiet failure looks like
  is worth an hour.
