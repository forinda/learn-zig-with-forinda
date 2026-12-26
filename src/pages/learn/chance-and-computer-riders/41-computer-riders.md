---
title: "Computer riders"
description: "Check your understanding of rules in order, state machines, hysteresis and seeded variety."
group: "Chance and computer riders"
order: 3
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 15
step: 41-computer-riders
competency: "I can give computer riders simple rules to decide what to do"
---

# Computer riders

**Read first:** [Computer riders](/guide/chance-and-computer-riders/41-computer-riders) in the Guide. This lesson
checks you understood it.

## Recall

::: quiz A rider with 10 energy is in the last kilometre. What does choosePlan say, and why?
- [ ] attack: it's the last kilometre
- [x] recover: the "empty" rule comes first, and the first rule that applies wins
- [ ] steady: the rules cancel out
- [ ] It depends on whether the rider is keen

Rules are checked in order; their order is the rider's priorities.
:::

::: quiz Why does a recovering rider keep recovering until 60, instead of stopping at 20?
- [ ] To save computing time
- [x] Otherwise it would attack again at 21, run out a few seconds later, and flicker between plans
- [ ] Because 60 is the steady effort
- [ ] So the player can catch up

Entering at 20 and leaving at 60 (hysteresis) keeps the plan stable.
:::

## Predict

```zig
const r1: Rider = .{ .name = 'B', .speed_mps = 10, .energy = 15, .keen = true };
const r2: Rider = .{ .name = 'C', .speed_mps = 10, .energy = 55, .plan = .recover };
const r3: Rider = .{ .name = 'D', .speed_mps = 10, .energy = 70, .keen = true };
std.debug.print("{s} {s} {s}\n", .{
    @tagName(choosePlan(r1, .flat, 500)),
    @tagName(choosePlan(r2, .flat, 500)),
    @tagName(choosePlan(r3, .climb, 5000)),
});
```

::: quiz What does it print?
- [ ] attack attack attack
- [x] recover recover attack
- [ ] recover attack attack
- [ ] recover recover steady

B is empty (15), so it recovers, last km or not. C is recovering and not back to 60 yet. D is keen, on a climb, with
energy over 50.
:::

## Fix it

`choosePlan` without its second rule:

```zig
if (rider.energy < 20) return .recover;
if (to_go_m < 1000) return .attack;
```

```text
1/1 race.test.tired riders recover, and keep recovering until they're back to 60...expected .recover, found .steady
FAIL (TestExpectedEqual)
```

::: quiz What's missing?
- [x] if (rider.plan == .recover and rider.energy < 60) return .recover; after the first rule
- [ ] if (rider.energy < 60) return .recover;
- [ ] Raising the first rule to energy < 60
- [ ] if (rider.plan == .recover) return .recover;

The rule must depend on the plan the rider is already in: below 60 *while recovering* stays recovering. Raising the
threshold for everyone would stop fresh riders from attacking under 60; "always stay recovering" never leaves.
:::

## Build it

### Exercise

A fourth plan, `follow`: a computer rider within 10 m behind another rider matches that rider's effort (it's easier
to ride in someone's wheel), unless one of the earlier rules applies. `choosePlan` needs to know the rider ahead, so
give it an extra parameter (`ahead: ?Rider`). Tests first: a rider 5 m behind an attacker follows at 5; 30 m behind
it rides steady; an empty rider still recovers even when it could follow.

```sh
zig build test --summary all
```
