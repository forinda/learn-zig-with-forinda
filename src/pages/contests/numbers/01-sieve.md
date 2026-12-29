---
title: "Primes and factors"
description: "The sieve, and why factorising one number and factorising many are different problems: 0 ms against 1,624 ms for two numbers of the same size."
group: "Numbers"
order: 1
step: 37-sieve
level: "warm-up"
---

# Primes and factors

Two jobs that look like one. Finding every prime up to $n$ is a sieve. Factorising **one** number is trial
division. If you will factorise **many**, the sieve can be made to answer that too, and the difference is large.

## The sieve

<<< @/code/projects/contests/steps/37-sieve/src/sieve.zig#sieve

Two bounds, and both are the same observation twice.

The inner loop starts at `p * p`, not `2 * p`: any smaller multiple of `p` has a factor below `p` and was
already marked when that factor was reached. The outer loop stops at $\sqrt n$, because a composite larger than
that has already been marked by its smaller factor.

Together they are what makes this $O(n \log \log n)$ rather than $O(n \log n)$.

```text
$ zig build run -Doptimize=ReleaseFast
every prime up to 50000000
  found 3001134 of them in 350 ms
  that is one in 16.7, and n/ln(n) predicts 2820471
```

Three million primes in 350 ms. The prediction is the prime number theorem, and the agreement — 2.82 million
predicted against 3.00 million found — is why you can guess how many primes a range holds without computing
them.

## Factorising many numbers

<<< @/code/projects/contests/steps/37-sieve/src/sieve.zig#smallest

The sieve again with one change: record the factor instead of a flag. That turns factorising into a **walk** —
divide by `smallest[x]` and repeat — with no searching at all, and at most $\log_2 n$ divisions, because each
step at least halves the number.

```text
factorising every number from 2 to 200000
  trial division each time      29.69 ms
  one sieve, then a walk         5.06 ms  (0.80 to build, 4.26 to walk)
  same 544996 prime powers: yes, and the table is 6x faster
```

Note how the 5.06 ms splits: 0.80 ms to build the table and 4.26 ms to use it. The table is nearly free; the
saving is in the walking.

## Factorising one number

<<< @/code/projects/contests/steps/37-sieve/src/sieve.zig#trial

```text
factorising one number, with no table
                    number                     factors        time
                1000000007   1000000007   0 ms
       1000000000000000000   2^18 5^18   0 ms
        897612484786617600   2^8 3^4 5^2 7^2 11 13 17 19 23 29 31 37   0 ms
              999999999989   999999999989   2 ms
       1000000000000000003   1000000000000000003   1624 ms
```

Look at the spread rather than the slowest line. $10^{18}$ with small factors is stripped instantly. A **prime**
near $10^{18}$ makes the loop run the whole way to $\sqrt n$ — 1,624 ms.

So the cost follows the number's **shape**, not its size. Two numbers of identical magnitude differ by a factor
of thousands depending on whether they have small factors, and the worst case is a prime at about $10^9$ steps.

A sieve that far would need an exabyte, so for one number there is no table to reach for.

## In the project

The sieve is checked against trial division for **every** number up to 20,000 — not a sample, all of them, since
it is cheap enough to do exhaustively and leaves no gap to argue about.

The factorisation test makes two separate claims: that the two methods agree, and that the prime powers multiply
back to the original number. Both could agree and both be wrong; multiplying back catches that.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/37-sieve/src/sieve.zig [sieve.zig]
<<< @/code/projects/contests/steps/37-sieve/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/numbers/01-sieve) Quizzes on what you just read, a snippet to predict, a
bug to fix, and this step to build yourself.
:::
