---
title: "Rebuilding from remainders"
description: "Check your understanding of when two congruences contradict each other, why the answer is unique modulo the lcm, and how several small moduli reassemble a value that overflows one."
group: "Numbers"
order: 5
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 41-remainders
competency: "I can work under a modulus without overflowing"
---

# Rebuilding from remainders

**Read first:** [Rebuilding from remainders](/contests/numbers/05-remainders) in Contests. This lesson checks you
understood it.

## Recall

::: quiz When do two congruences $x \equiv r_1 \pmod{m_1}$ and $x \equiv r_2 \pmod{m_2}$ have a solution?
- [ ] Always
- [ ] Only when the moduli are coprime
- [x] Exactly when $\gcd(m_1, m_2)$ divides $r_2 - r_1$ — automatic for coprime moduli, which is why the usual
  statement assumes them
- [ ] When $r_1 = r_2$

$x \equiv 1 \pmod 2$ and $x \equiv 2 \pmod 4$ is the contradiction: odd against even.
:::

::: quiz The combined answer is unique modulo what?
- [ ] $m_1 \cdot m_2$
- [x] $\mathrm{lcm}(m_1, m_2)$ — which is the product only when the moduli are coprime
- [ ] $\gcd(m_1, m_2)$
- [ ] $m_1 + m_2$

Combining $x \equiv 3 \pmod 6$ and $x \equiv 5 \pmod{10}$ gives a single answer modulo 30, not 60.
:::

::: quiz Why carry a value as several remainders at all?
- [ ] To save memory
- [x] Because a calculation that overflows one modulus can be done under several small ones and reassembled —
  two 30-bit moduli together address about $10^{18}$
- [ ] To make it faster
- [ ] For security

The same idea as working in base 10 one digit at a time, with remainders for digits.
:::

::: quiz Why does the derivation reduce to a linear congruence?
- [ ] Because of the theorem
- [x] Because writing $x = r_1 + m_1 t$ turns the second congruence into $m_1 t \equiv r_2 - r_1 \pmod{m_2}$,
  which is exactly what the extended gcd solves
- [ ] Because the moduli are coprime
- [ ] Because remainders are linear

Which is why step 38 came first: this step is that identity being used.
:::

## Predict

::: quiz What does `combineAll` return for a single congruence $x \equiv 5 \pmod 7$, and for an empty list?

- [x] $(5, 7)$ and $(0, 1)$ — one congruence is already combined, and everything is $0$ modulo 1
- [ ] $(5, 7)$ and null
- [ ] $(5, 1)$ and $(0, 0)$
- [ ] Both are errors

The empty case matters because the loop folds left from the first element; returning $(0, 1)$ makes it the
identity for combining rather than a special case the callers must handle.
:::

## Fix it

::: quiz This combine assumes the moduli are coprime. What does it do on $x \equiv 1 \pmod 2$, $x \equiv 2 \pmod 4$?

```zig
pub fn combine(r1: i64, m1: i64, r2: i64, m2: i64) struct { r: i64, m: i64 } {
    const e = extended(m1, m2);
    const t = @mod((r2 - r1) * e.x, m2);
    return .{ .r = @mod(r1 + m1 * t, m1 * m2), .m = m1 * m2 };
}
```

- [ ] It returns null
- [x] It returns a confident wrong answer — there is no such $x$, and it reports one anyway, having divided
  nothing by the gcd and multiplied the moduli instead of taking their lcm
- [ ] It crashes
- [ ] It returns the right answer

Two separate bugs with one cause. The gcd must divide $r_2 - r_1$ for a solution to exist, and the modulus of
the combined congruence is the lcm, not the product. Both only show up when the moduli share a factor, which
contest inputs often arrange.
:::

## Build it

```text
$ cd code/projects/contests/steps/41-remainders
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

Four thousand random systems are checked against exhaustive search, including the contradictory ones where the
search must find nothing.

### Exercise

Take the contradictory case $x \equiv 1 \pmod 2$, $x \equiv 2 \pmod 4$, and work out by hand how many of the
$2 \times 4 = 8$ possible remainder pairs are contradictory. Then check your count by program, and say what
fraction of pairs are solvable in general for moduli sharing a factor $g$.

Then write the version that takes the moduli already factorised and combines prime powers directly, which is how
you handle a modulus like $2^{20}$ without the gcd dance. Compare its answers with `combineAll` on 1,000 random
systems.

## Stretch

Write `combineAll` so it cannot overflow. The lcm grows as you fold, and with four moduli near $10^5$ the product
is near $10^{20}$ — past a u64 — even when each step's arithmetic looks small. Decide what the function should do
when the combined modulus no longer fits, and make the test prove it does that rather than wrapping.

Then use the technique for what it is for: compute $C(1000, 500)$ **exactly** by computing it modulo several
primes near $10^9$ and reassembling, and say how many primes you need. Derive the count from the answer's size in
bits before you run it, then check your derivation against what the program needs.
