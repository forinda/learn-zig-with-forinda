---
title: "Counting under a modulus"
description: "Check your understanding of why inverse factorials are built backwards, when a binomial coefficient is genuinely zero, and why a composite modulus rules the factorial method out entirely."
group: "Numbers"
order: 4
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 40-counting
competency: "I can count arrangements under a modulus"
---

# Counting under a modulus

**Read first:** [Counting under a modulus](/contests/numbers/04-counting) in Contests. This lesson checks you
understood it.

## Recall

::: quiz Why are the inverse factorials built from the top down?
- [ ] To save memory
- [x] Because $\frac{1}{(i-1)!} = \frac{1}{i!} \cdot i$, so one exponentiation and $n$ multiplications replace
  $n$ exponentiations
- [ ] Because the factorials are built upwards
- [ ] To avoid overflow

Measured at six or seven times faster — not the hundredfold the framing suggests, because each power is only
about 30 multiplications.
:::

::: quiz `chooseSmallK(10^18, 1000, p)` returned 0. Is that a bug?
- [ ] Yes, it overflowed
- [x] No — $10^{18} \bmod p$ is 49, so the numerator term at $i = 49$ is a multiple of $p$, and since $p$ cannot
  divide $k!$ for $k < p$, $p$ really divides $C(n, k)$
- [ ] Yes, $k$ is too large
- [ ] No, but only because $k > p$

A zero that looks like a failure and is the right answer. The test pins it down by checking it is non-zero at
exactly $k = 49$ and zero from 50 on.
:::

::: quiz Modulo 12, why can the factorial method not be used at all?
- [ ] It is too slow
- [x] It needs the inverse of $k!$, and 2 has no inverse modulo 12 — so there is nothing to multiply by
- [ ] 12 is too small
- [ ] It can, with care

Not slower: impossible. Pascal's addition-only recurrence is the answer, at $O(n^2)$.
:::

::: quiz $C(200000, 100000)$ has about 60,000 digits. What does that tell you about the problem statement?
- [ ] The problem is impossible
- [x] That asking for the answer modulo a prime is what makes it answerable, not an extra complication
- [ ] That you need big integers
- [ ] That $n$ is too large

A number with 60,000 digits cannot be printed, compared, or stored in any fixed-width type.
:::

## Predict

::: quiz What does `choose(5, 6, p, fact, inv_fact)` return?

- [x] 0 — the `if (k > n) return 0` guard, which exists because `inv_fact[n - k]` would index with a wrapped
  `usize` otherwise
- [ ] 1
- [ ] An error
- [ ] Undefined behaviour

In Zig `5 - 6` on a `usize` traps in a debug build and wraps in a release one, so the guard is what makes the
function total rather than merely tidy.
:::

## Fix it

::: quiz This builds the inverse factorials forwards. What is wrong with it?

```zig
inv_fact[0] = 1;
for (1..n + 1) |i| inv_fact[i] = m.mul(inv_fact[i - 1], m.inversePrime(i, p), p);
```

- [ ] It gives the wrong answer
- [x] Nothing mathematically — it is correct, and it does $n$ exponentiations where one suffices, which is the
  thing the backwards version exists to avoid
- [ ] `inv_fact[0]` should be 0
- [ ] It needs the factorials first

The trap in this step is not a wrong answer but an unnecessary $\log p$ factor, and the only way to see it is to
measure. The forwards version is also what the project's test compares against, which is why its table must
match exactly.
:::

## Build it

```text
$ cd code/projects/contests/steps/40-counting
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

Three independent methods are cross-checked against each other for every $(n, k)$ with $n < 60$, and every
inverse factorial is checked to multiply with its factorial to 1.

### Exercise

Implement Lucas' theorem: $C(n, k) \bmod p$ for a **small** prime $p$ and $n$ up to $10^{18}$, by writing $n$ and
$k$ in base $p$ and multiplying the digit-wise coefficients. Check it against `chooseSmallK` for $p = 7, 11, 13$
and every $n, k$ below 200, then use it where `chooseSmallK` cannot go — $p = 7$ and $n = 10^{18}$.

Then measure how much of the factorial table's build time is the single exponentiation. Predict the share before
you measure, from the fact that one power is about 30 multiplications and the table does $2n$ of them; then say
whether your prediction held.
