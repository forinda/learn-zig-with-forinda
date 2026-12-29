---
title: "Hashing a string"
description: "Check your understanding of the prefix trick, what the birthday bound does and does not tell you, and why a power-of-two modulus is breakable."
group: "Strings"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 43-hashing
competency: "I can hash substrings and state the chance of a collision"
---

# Hashing a string

**Read first:** [Hashing a string](/contests/strings/01-hashing) in Contests. This lesson checks you understood it.

## Recall

::: quiz Hashing beat the scan by 34× on the measured input. What was that input?
- [ ] Random text
- [x] All one letter — the scan's worst case, where every comparison runs to the end; on random text the scan
  stops at the first character and the gap disappears
- [ ] English text
- [ ] Two letters

Which is why what hashing buys is a guarantee, not a speed-up on typical input.
:::

::: quiz Four million strings, modulus $2^{61}-1$, and zero collisions measured. What does that show?
- [ ] That hashing is safe
- [x] That the arithmetic is right — $k^2/2m$ predicts one collision about every 288,000 runs, so finding none is
  the overwhelmingly likely outcome either way
- [ ] That the modulus is too large
- [ ] Nothing at all

The measurement confirms the prediction, not the technique.
:::

::: quiz Why is a modulus of $2^{64}$ (letting the arithmetic wrap) breakable?
- [ ] It overflows
- [x] Thue-Morse strings collide under **every** base for a power-of-two modulus — a whole family, not a
  particular case
- [ ] It is not prime enough
- [ ] The base must be prime instead

So a contest with anti-hash tests finds them, and your code is right while your modulus is wrong.
:::

::: quiz A hash comparison reports two substrings as equal. What can go wrong, and what cannot?
- [ ] It can miss a match but never report a false one
- [x] It can report a false match; it can never miss one, because equal strings always hash equally
- [ ] Either can happen
- [ ] Neither can happen

Two different claims with different likelihoods, which is why the project's test checks them separately.
:::

## Predict

::: quiz What is `h.of(4, 4)` — the hash of an empty substring taken at position 4?

- [x] 0, and the same as `h.of(7, 7)` — `prefix[4] - prefix[4] * power[0]` is `prefix[4] - prefix[4]`
- [ ] `prefix[4]`
- [ ] Undefined
- [ ] The hash of `s[4]`

Worth checking rather than assuming, because an empty range is where off-by-one errors in the shift show up.
:::

## Fix it

::: quiz This substring hash is wrong. Where?

```zig
pub fn of(self: Hash, from: usize, to: usize) u64 {
    return sub(self.prefix[to], mul(self.prefix[from], self.power[to]));
}
```

- [ ] `sub` should be `add`
- [x] The power is `to`, not `to - from` — the prefix must be shifted by the **length** of the substring, not by
  its end position
- [ ] `prefix[from]` should be `prefix[from - 1]`
- [ ] Nothing

Right whenever `from` is 0 and wrong everywhere else, so it passes any test that only hashes prefixes. The
project's test hashes every substring of a 43-character string against a direct computation, which is what
catches it.
:::

## Build it

```text
$ cd code/projects/contests/steps/43-hashing
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

Every substring of a 43-character string is checked against hashing it from scratch, and the match-finding test
checks for false matches and missed matches as separate claims.

### Exercise

Build a Thue-Morse pair yourself and confirm the collision under wrapping arithmetic — then find the shortest
pair that collides. Report the length, and say whether a contest string limit of 1,000 would be enough room for
an adversary.

Then measure double hashing: two independent moduli, a match requiring both. Work out the new collision bound
before measuring, and say what it costs in time. The question worth answering is whether doubling the cost is
ever the right call when $2^{61}-1$ already gives you one collision in 288,000 runs.
