---
title: "Working under a modulus"
description: "Where the overflow actually lives: not in the answer but in the value on the way there. Plus fast exponentiation — 3,006 ms against 0.00013 ms — and why there is no division."
group: "Numbers"
order: 3
step: 39-modular
level: "standard"
---

# Working under a modulus

The answer to a counting problem is often astronomically large, so problems ask for it modulo something — almost
always a prime, and almost always $10^9 + 7$ or $998244353$. That is not a complication added to the problem; it
is what makes the problem answerable.

Three things go wrong, and all three are about the **intermediate** values rather than the answer.

## The overflow is not in the answer

<<< @/code/projects/contests/steps/39-modular/src/modular.zig#basics

```text
working modulo 18446744073709551557, the largest prime below 2^64
  a + b overflows u64: yes, yet add(a, b) = 18446744073709551554
  a * b overflows u64: yes, yet mul(a, b) = 2
```

Both answers are small. $a$ is $-1$ and $b$ is $-2$ modulo $p$, so their product is 2.

The overflow was **never in the answer**. It was in the value on the way there, which is why `(a * b) % m` is the
wrong shape and widening to a u128 is the fix. `add` likewise does not compute `a + b` and reduce: subtracting
the modulus when it would overflow gives the same answer with no intermediate above $m$.

## Raising to a power

<<< @/code/projects/contests/steps/39-modular/src/modular.zig#power

Square the base, halve the exponent, multiply the answer in whenever the exponent is odd.

```text
raising to a power, modulo 1000000007
          exponent     multiplications        loop     squaring
              1000                  10       0.0 ms   0.00009 ms
           1000000                  20       3.8 ms   0.00012 ms
        1000000000                  30    3006.5 ms   0.00013 ms
  1000000000000000000                 60        years   0.00020 ms
```

Read the middle column: it is how many multiplications squaring needs, about $\log_2 e$. At $10^9$ the loop
takes 3 seconds and squaring takes 130 **nanoseconds**. At $10^{18}$, extrapolating from the $10^9$ row, the
loop would take about **95 years** — and squaring takes 60 steps.

Notice also that squaring's own times barely move: 0.00009 ms to 0.00020 ms while the exponent grows by a factor
of $10^{15}$. That is what logarithmic means when you can see it.

## There is no division

<<< @/code/projects/contests/steps/39-modular/src/modular.zig#inverse

$a/b \bmod m$ is $a \cdot b^{-1} \bmod m$, where $b^{-1}$ is the value with $b \cdot b^{-1} \equiv 1$.

```text
dividing, which means multiplying by an inverse
        a / b   mod        inverse of b     answer   check
      6 / 3       7                   5          2   2 * 3 = 6
      1 / 2       7                   4          4   4 * 2 = 1
     10 / 7      13                   2          7   7 * 7 = 10
      1 / 2       4                none       none   gcd(2, 4) is not 1
      1 / 6       9                none       none   gcd(6, 9) is not 1
```

The last two have **no answer at all**, and that is not a failure to compute one: there is genuinely no $x$ with
$2x \equiv 1 \pmod 4$. An inverse exists exactly when $b$ and the modulus share no factor — which is why contest
moduli are prime, and why `inverse` returns an optional rather than a number.

### Fermat's shortcut, and its trap

When $m$ is prime, $a^{m-1} \equiv 1$, so $a^{m-2}$ is the inverse. Shorter to write and needs no extended gcd.

But it is **only** valid for a prime modulus, and on a composite one it returns a confidently wrong number
instead of failing. The test pins that down: 4 has no inverse mod 10, `inversePrime(4, 10)` gives something
anyway, and multiplying it back does not give 1.

## In the project

The inverse test walks every modulus from 2 to 60 and every residue, and for each one checks two things: that
when $\gcd(a, m) = 1$ the inverse exists and inverts, and that when it does not, **no** inverse exists — proved
by trying all $m$ candidates rather than trusting the gcd condition we are testing.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/39-modular/src/modular.zig [modular.zig]
<<< @/code/projects/contests/steps/39-modular/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/numbers/03-modular) Quizzes on what you just read, a snippet to predict,
a bug to fix, and this step to build yourself.
:::
