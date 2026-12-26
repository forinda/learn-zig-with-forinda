---
title: "Testing a random game"
description: "Check your understanding of fixed seeds, many seeds, properties and tolerances, then build a daily race."
group: "Chance and computer riders"
order: 4
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 42-many-seeds
competency: "I can use seeded randomness and still test my program"
---

# Testing a random game

**Read first:** [Testing a random game](/guide/chance-and-computer-riders/42-testing-a-random-game) in the Guide.
This lesson checks you understood it.

## Recall

::: quiz Which of these is a property: true for every seed?
- [ ] Heap wins
- [x] Every race ends with a winner, in under an hour
- [ ] There's exactly one puncture
- [ ] The race takes 21:43

A property holds whatever the seed. The others are true of some races and not others.
:::

::: quiz The tests run 200 seeds. Do they give the same answer every time they run?
- [x] Yes: the seeds are fixed (0 to 199), so the races are the same every run
- [ ] No: each run uses new random races
- [ ] Only in release builds
- [ ] Only if nothing punctures

Many seeds isn't "random tests": it's 200 fixed, repeatable races.
:::

## Predict

Over seeds 0 to 199, the wins were `{ 26, 30, 17, 32, 10, 21, 15, 49 }` for A to H.

::: quiz Which test on those numbers is a good one?
- [ ] Heap wins exactly 49
- [ ] Every rider wins exactly 25
- [x] Nobody wins more than 120 (60%)
- [ ] Heap wins the most

The exact numbers change with any change to the rules or the chances, and nothing would be wrong. "Nobody wins most
races" is what the game should guarantee, with room for chance.
:::

## Fix it

```zig
test "punctures come at the right rate" {
    var punctures: u32 = 0;
    for (0..200) |seed| punctures += simulate(seed).punctures;
    try std.testing.expectEqual(@as(u32, 100), punctures);
}
```

```text
1/1 sim.test.exact rate...expected 100, found 111
FAIL (TestExpectedEqual)
```

::: quiz What's the fix?
- [x] Allow for chance: expect punctures between 60 and 140
- [ ] Change the expected number to 111
- [ ] Run 2 000 seeds so it comes out at exactly 1 000
- [ ] Lower the puncture chance until it's 100

Random counts are never exactly the expected number. Writing in 111 makes the test pass today and fail after any
harmless change; more seeds narrow the spread but don't make it exact; tuning the game to the test is backwards.
:::

## Build it

### Exercise

Add a property test: in every one of the 200 races, no rider's energy goes below 0 or above 100, and every effort is
1 to 5. That needs `simulate` to report more than its result: give it an optional callback, or a second function that
checks each step as it goes. Then break a rule on purpose (attack at effort 6) and watch the test catch it.

```sh
zig build test --summary all
```

## Stretch

**Part 7's challenge: the daily race.** Everyone who plays today gets the same race: the seed comes from the date
(the days since 1970, from `std.Io.Timestamp`), and tomorrow's race is different. Show the date and seed at the start,
and keep your best time for today's race.

- A test that two runs on the same day give the same race (pass the date in, so the test chooses it).
- A test over many dates that every daily race finishes with a winner.
- A test that today's and tomorrow's races differ.

Any daily race that's the same all day, different tomorrow, and passes the tests counts.
