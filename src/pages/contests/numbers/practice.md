---
title: "Numbers: practice"
description: "Six problems on primes, divisors, modular arithmetic and remainders, with the tests as the statements and reference solutions to check against."
sidebar: "false"
step: 42-practice
---

# Numbers: practice

Six problems. Each is a short function whose difficulty is entirely in **not overflowing** and in knowing which
tool applies — none is more than a dozen lines once the right tool is picked.

The tests are the problem statements. Write the function, run `zig build test`, and compare with the reference
solution only after yours passes.

```text
$ cd code/projects/contests/steps/42-practice
$ zig build test
```

## 1. Divisors

How many divisors does $x$ have, and what do they add up to?

Both follow from the factorisation rather than from any searching. If $x = p_1^{a_1} p_2^{a_2} \cdots$ then every
divisor picks a power of each prime independently, so there are $(a_1+1)(a_2+1)\cdots$ of them.

<<< @/code/projects/contests/steps/42-practice/src/problems.zig#divisors

Checked against counting divisors one at a time for every $x$ below 3,000.

## 2. How many share no factor

How many numbers from 1 to $x$ share no factor with $x$? This is Euler's totient:

$$\varphi(x) = x \prod_{p \mid x} \left(1 - \frac{1}{p}\right)$$

<<< @/code/projects/contests/steps/42-practice/src/problems.zig#totient

Written as `x / p * (p - 1)` so it stays in whole numbers, and dividing first is exact because $p$ divides $x$.
That is step 38's lcm lesson in a different costume.

## 3. A power with an exponent of $10^{18}$

Straight from step 39. The test checks Fermat's little theorem as a property — $a^{p-1} \equiv 1$ — rather than
against a precomputed value, which is both a stronger check and one you can write without a reference.

## 4. Arrangements of a multiset

How many distinct arrangements of a multiset of letters, modulo a prime?

$$\frac{(\text{total})!}{\prod (\text{count of each letter})!}$$

<<< @/code/projects/contests/steps/42-practice/src/problems.zig#arrangements

Which needs inverse factorials, because there is no division under a modulus. "mississippi" gives
$11!/(1!\,4!\,4!\,2!) = 34{,}650$ — checkable by hand, and the test does.

## 5. Routes across a grid

Stage 6 filled a table for this. Here it is one binomial: every route is $r + c$ moves of which $r$ go down, so
the answer is $C(r+c, r)$.

<<< @/code/projects/contests/steps/42-practice/src/problems.zig#grid

No table, and it works for $r$ and $c$ up to $10^{18}$. The test fills stage 6's table as the independent answer
and compares for every grid up to $20 \times 20$ — the same problem solved by two stages, which is the point of
putting it here.

## 6. The smallest number with given remainders

<<< @/code/projects/contests/steps/42-practice/src/problems.zig#crt

Checked against searching, including the systems that have no answer.

## In the project

```text
$ zig build run -Doptimize=ReleaseFast
12 has 6 divisors adding to 28
numbers below 36 coprime to it     12
7^(10^18) mod 1000000007           259616729
arrangements of mississippi        34650
routes across a 10x10 grid         184756
smallest x: 2 mod 3, 3 mod 5, 2 mod 7   23
```

Every one of those is checkable by hand or against a known value: $\varphi(36) = 12$, mississippi is 34,650,
$C(20,10) = 184{,}756$, and 23 is the classical answer.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/42-practice/src/problems.zig [problems.zig]
<<< @/code/projects/contests/steps/42-practice/src/main.zig [main.zig]
:::
