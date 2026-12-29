---
title: "Working under a modulus"
description: "Check your understanding of where modular overflow really lives, why squaring beats looping by a factor of millions, and when a modular inverse does not exist."
group: "Numbers"
order: 3
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 39-modular
competency: "I can work under a modulus without overflowing"
---

# Working under a modulus

**Read first:** [Working under a modulus](/contests/numbers/03-modular) in Contests. This lesson checks you
understood it.

## Recall

::: quiz `mul(a, b, m)` with $a$ and $b$ both near $2^{64}$ returned 2. How?
- [ ] The values were small
- [x] $a$ is $-1$ and $b$ is $-2$ modulo $p$, so the answer is 2 — the overflow was in the intermediate product,
  not in the answer
- [ ] It overflowed and wrapped to 2
- [ ] The modulus was 2

Which is why `(a * b) % m` is the wrong shape: it computes the intermediate before reducing.
:::

::: quiz At an exponent of $10^9$ the loop took 3,006 ms and squaring took 0.00013 ms. What does squaring's time
look like at $10^{18}$?
- [ ] About 1,000 times longer
- [x] 0.00020 ms — barely moved, because the work is $\log_2 e$ and the exponent growing by $10^9$ adds 30 steps
- [ ] It cannot reach that exponent
- [ ] About 3 ms

The loop at $10^{18}$ would take roughly 95 years, extrapolating from the measured $10^9$ row.
:::

::: quiz When does $b$ have no inverse modulo $m$?
- [ ] When $b > m$
- [x] When $\gcd(b, m) \ne 1$ — and then there is genuinely no such $x$, not merely none we can find
- [ ] When $m$ is prime
- [ ] When $b$ is even

Which is why `inverse` returns an optional and why contest moduli are prime.
:::

::: quiz What happens if you use Fermat's $a^{m-2}$ shortcut on a composite modulus?
- [ ] It crashes
- [ ] It returns zero
- [x] It returns a number that is not an inverse — confidently wrong rather than failing, which is the trap
- [ ] It is correct but slower

`inversePrime(4, 10)` gives something, and multiplying it by 4 does not give 1.
:::

## Predict

::: quiz What does `power(0, 0, m)` return, and `power(5, 3, 1)`?

- [x] 1 and 0 — the loop starts `result` at 1 and never enters, and everything is 0 modulo 1
- [ ] 0 and 0
- [ ] 1 and 5
- [ ] Both are errors

Both fall out of the structure. The `m == 1` guard exists because `1 % 1` is 0, not 1, and without it `result`
would start wrong.
:::

## Fix it

::: quiz This modular addition is wrong for large moduli. Where?

```zig
pub fn add(a: u64, b: u64, m: u64) u64 {
    return (a % m + b % m) % m;
}
```

- [ ] The `% m` should come after
- [x] `a % m + b % m` can reach almost $2m$, which overflows when $m$ is above $2^{63}$ — the sum is the
  intermediate that does not fit
- [ ] It should use u128 for the modulo
- [ ] `b % m` is redundant

Correct for every modulus a contest will give you and wrong at the top of the type, which is exactly the kind of
bug that survives all your tests. Subtracting the modulus when it would overflow keeps every intermediate
below $m$.
:::

## Build it

```text
$ cd code/projects/contests/steps/39-modular
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

The inverse test walks every modulus from 2 to 60 and every residue, and when it reports no inverse it proves
that by trying all $m$ candidates — rather than trusting the gcd condition under test.

### Exercise

Measure `mul` with the u128 widening against a version that uses Russian-peasant doubling (adding instead of
multiplying, $\log m$ steps). Report both times. The widening should win on a 64-bit machine; say by how much,
and say when the doubling version would be the one you need.

Then write `inverseAll(n, p)` — the inverses of $1$ through $n$ modulo a prime $p$ in $O(n)$ total, using
`inv[i] = -(p/i) * inv[p % i] % p`. Derive why that works from $p = \lfloor p/i \rfloor i + (p \bmod i)$ before
you code it, and check every entry against `inversePrime`.
