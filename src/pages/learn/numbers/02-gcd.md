---
title: "The greatest common divisor"
description: "Check your understanding of why Euclid's algorithm takes 90 steps at the top of a u64, why x and y must be signed, and why the lcm's order of operations matters."
group: "Numbers"
order: 2
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 38-gcd
competency: "I can work under a modulus without overflowing"
---

# The greatest common divisor

**Read first:** [The greatest common divisor](/contests/numbers/02-gcd) in Contests. This lesson checks you
understood it.

## Recall

::: quiz Why does Euclid's algorithm take about $2\log_2 n$ steps rather than $n$?
- [ ] Because the numbers are prime
- [x] Because two steps at least halve the larger number: $a \bmod b$ is below $a/2$ when $b \le a/2$, and is
  $a - b$ otherwise
- [ ] Because of the modulo operation
- [ ] Because it is recursive

90 steps at the top of a u64, reached by a Fibonacci pair — while two even larger numbers took 35,
and two consecutive ones took 2.
:::

::: quiz Why must `x` and `y` in the extended version be signed?
- [ ] For negative inputs
- [x] Because they genuinely go negative — for 3 and 5 the only small answer is $3 \cdot 2 + 5 \cdot (-1) = 1$
- [ ] Because the gcd can be negative
- [ ] They do not need to be

And unsigned fails quietly: the arithmetic wraps to a value that still satisfies the identity modulo $2^{64}$.
:::

::: quiz Why is `a / gcd * b` right where `a * b / gcd` is wrong?
- [ ] It is faster
- [x] `a / gcd` is exact, so dividing first cannot lose anything — while `a * b` can overflow before the division
  happens
- [ ] They give different answers mathematically
- [ ] The second rounds down

The answer fits; the intermediate does not. That distinction is the whole of this stage.
:::

::: quiz $ax + by = c$ has a whole-number solution exactly when…
- [ ] $a$ and $b$ are coprime
- [x] $\gcd(a, b)$ divides $c$
- [ ] $c$ is positive
- [ ] $a$ divides $c$

Which is the identity read backwards: every value $ax + by$ can take is a multiple of the gcd, and the gcd
itself is reachable.
:::

## Predict

::: quiz What is `gcd(0, 0)`, and what is `gcd(5, 0)`?

- [x] 0 and 5 — the loop exits immediately in both cases, returning the first argument
- [ ] 1 and 5
- [ ] Both are undefined
- [ ] 0 and 0

$\gcd(a, 0) = a$ falls out of the loop structure rather than being special-cased, which is worth noticing before
you reach for a guard.
:::

## Fix it

::: quiz This extended gcd uses unsigned types. What goes wrong, and when?

```zig
pub fn extended(a: u64, b: u64) struct { g: u64, x: u64, y: u64 } {
    if (b == 0) return .{ .g = a, .x = 1, .y = 0 };
    const sub = extended(b, a % b);
    return .{ .g = sub.g, .x = sub.y, .y = sub.x -% (a / b) * sub.y };
}
```

- [ ] It crashes on overflow
- [x] It returns values that satisfy the identity only modulo $2^{64}$ — the real $x$ or $y$ is negative, and
  wrapping gives a number around $1.8 \times 10^{19}$ that passes a modular check and fails a direct one
- [ ] It loops forever
- [ ] It gets the gcd wrong

The `-%` makes it compile and makes it quiet. Used only for modular inverses it often still works, which is why
it survives in real code; used to actually solve $ax + by = c$ it is simply wrong.
:::

## Build it

```text
$ cd code/projects/contests/steps/38-gcd
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

The identity is checked for every pair up to 300, and the solver's negative case is checked by searching a
$401 \times 401$ box for a solution that must not exist.

### Exercise

Find the worst pair below $10^{18}$ for Euclid's algorithm, by search rather than by looking it up, and say what
the pairs you find have in common.

Then extend `solveLinear` to return **all** solutions rather than one: given $(x_0, y_0)$, every solution is
$(x_0 + k\frac{b}{g},\; y_0 - k\frac{a}{g})$. Write the test that proves it before you write the function, and
include a case where $a$ or $b$ is negative — the formula still holds there, and the signs are easy to get wrong.
