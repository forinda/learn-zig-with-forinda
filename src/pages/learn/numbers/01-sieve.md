---
title: "Primes and factors"
description: "Check your understanding of the sieve's two bounds, why the factor table makes factorising a walk, and why two numbers of the same size can differ by a factor of thousands."
group: "Numbers"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 37-sieve
competency: "I can find primes and factorise quickly"
---

# Primes and factors

**Read first:** [Primes and factors](/contests/numbers/01-sieve) in Contests. This lesson checks you understood
it.

## Recall

::: quiz Why does the inner loop start at `p * p` rather than `2 * p`?
- [ ] To save memory
- [x] Because any smaller multiple of `p` has a factor below `p` and was already marked when that factor was
  reached
- [ ] Because `p * p` is the first composite
- [ ] To avoid marking `p` itself

The same observation gives the outer bound of $\sqrt n$, and together they are what makes the sieve
$O(n \log \log n)$.
:::

::: quiz What does recording the smallest prime factor instead of a flag buy you?
- [ ] A smaller table
- [x] Factorising becomes a walk — divide by the recorded factor and repeat, with no searching and at most
  $\log_2 n$ steps
- [ ] It finds large primes faster
- [ ] It works for numbers beyond the table

Because each division at least halves the number.
:::

::: quiz Factorising every number to 200,000 took 5.06 ms with a table and 29.69 ms without. How does the 5.06
split?
- [ ] Evenly
- [x] 0.80 ms to build the table and 4.26 ms to walk it — the table is nearly free, the saving is in the walking
- [ ] Almost all in building
- [ ] The build is not counted

Which also tells you that building the table for a handful of numbers would not pay.
:::

::: quiz Why did $10^{18}$ factorise in 0 ms and a prime near $10^{18}$ take 1,624 ms?
- [ ] The first was cached
- [x] The cost follows the number's shape: small factors strip it at once, while a prime makes the loop run the
  whole way to $\sqrt n$
- [ ] The first is a power of ten
- [ ] The second overflowed

Two numbers of identical magnitude, differing by a factor of thousands.
:::

## Predict

::: quiz What does `trialDivide(512)` return, and `trialDivide(997)`?

- [x] One pair each: `(2, 9)` for 512, and `(997, 1)` for 997
- [ ] Nine pairs for 512, one for 997
- [ ] `(2, 9)` and `(997, 0)`
- [ ] `(512, 1)` and `(997, 1)`

A prime factorises to itself with power 1 — handled by the `if (n > 1)` after the loop, which is the line people
forget.
:::

## Fix it

::: quiz This trial division loses the largest prime factor of some numbers. What is missing?

```zig
var p: u64 = 2;
while (p * p <= n) : (p += 1) {
    if (n % p != 0) continue;
    var power: u32 = 0;
    while (n % p == 0) { n /= p; power += 1; }
    out[count] = .{ p, power };
    count += 1;
}
return count;
```

- [ ] The loop should run to `n`, not `p * p`
- [x] The check after the loop — whatever is left when no factor below $\sqrt n$ remains is itself prime, and
  must be recorded
- [ ] `power` should start at 1
- [ ] The `continue` skips the first factor

It is right for any number whose largest prime factor appears below its own square root, which is most small
numbers — and wrong for every prime.
:::

## Build it

```text
$ cd code/projects/contests/steps/37-sieve
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

The sieve is checked against trial division for every number up to 20,000, and the two factorisations are
checked both to agree and to multiply back to the original.

### Exercise

Count the sieve's inner-loop steps and compare them with $n \log \log n$. Then change the inner loop to start at
`2 * p` and count again: the answers stay the same and the work should rise noticeably. Say by how much, measured.

Then find the worst number below $10^{12}$ for trial division, and say what makes it worst before you search. If
your prediction was "a prime", check whether the largest prime below $10^{12}$ really is slower than a product of
two primes near $10^6$ — and if it is not, work out why.
