---
title: "Counting under a modulus"
description: "C(200000, 100000) has 60,000 digits. Factorial tables, inverses built backwards from a single exponentiation, and the one case where Pascal's triangle is the only option."
group: "Numbers"
order: 4
step: 40-counting
level: "standard"
---

# Counting under a modulus

"How many ways" problems almost always want the answer modulo a prime, because the true answer has thousands of
digits.

```text
how big the answers get
          C(n, n/2)   digits in the true answer
                 10                          3
                 50                         15
                100                         30
               1000                        300
             200000                      60204
```

At $n = 200{,}000$ the answer has about **60,000 digits**. A problem asking for it modulo a prime is not making
the question harder — it is making it answerable at all.

## Factorials, and inverses built backwards

<<< @/code/projects/contests/steps/40-counting/src/counting.zig#factorials

The inverses are built **backwards** from one exponentiation rather than one per entry, because
$\frac{1}{(i-1)!} = \frac{1}{i!} \cdot i$.

```text
factorials and their inverses up to 1000000, modulo 1000000007
  one exponentiation per entry       89.0 ms
  backwards from a single one        12.3 ms
  same table: yes, and backwards is 6x faster
```

Six or seven times, not the hundredfold that "one power against a million powers" suggests. Each power is only
about 30 multiplications, so the saving is $30\times$ on the inverse half of a job whose other half was already
multiplications. Worth doing, and worth not overselling.

## One coefficient, with no table

<<< @/code/projects/contests/steps/40-counting/src/counting.zig#single

$$C(n, k) = \frac{n(n-1)\cdots(n-k+1)}{k!}$$

needs $k$ multiplications and one inverse, so it follows $k$ alone. A factorial table to $10^{18}$ cannot exist;
this works there.

```text
one coefficient, with no table
                            n     k            C(n, k) mod p
          1000000000000000000     1                 49   0.0001 ms
          1000000000000000000     2               1176   0.0001 ms
          1000000000000000000    10          217822480   0.0002 ms
          1000000000000000000  1000                  0   0.0032 ms
```

The last row is 0, and **that is the right answer, not a bug**. $10^{18} \bmod p$ is 49, so the numerator term
at $i = 49$ is a multiple of $p$ and the whole product vanishes. Since $p$ cannot divide $k!$ for $k < p$, $p$
really does divide $C(n, k)$ itself.

The first row checks the second: $C(n, 1) = n$, and $10^{18} \equiv (10^9)^2 \equiv (-7)^2 = 49$. Then
$C(n, 2) = \frac{n(n-1)}{2} \equiv \frac{49 \cdot 48}{2} = 1176$. Both by hand.

## When the modulus is not prime

<<< @/code/projects/contests/steps/40-counting/src/counting.zig#pascal

```text
C(20, k) modulo 12, which is not prime
      1    8   10    0    9    0    0    0    6    8    4
  The factorial method needs the inverse of k! modulo 12, and inverse(2, 12) is none.
```

This is not a case where the factorial method is merely slower. It **cannot be used at all**: it needs the
inverse of $k!$, and 2 has no inverse modulo 12. Pascal's addition-only recurrence is $O(n^2)$ instead of $O(n)$
and requires no primality, which is the trade.

## In the project

The three routines are cross-checked against each other and against Pascal's triangle for every $(n, k)$ with
$n < 60$ — three independent methods agreeing, not two.

The inverse factorials get a test of their own, because they are built backwards from a single exponentiation:
an error at the top would propagate silently through the entire table, and the only way to catch it is to check
every entry multiplies with its factorial to 1.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/40-counting/src/counting.zig [counting.zig]
<<< @/code/projects/contests/steps/40-counting/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/numbers/04-counting) Quizzes on what you just read, a snippet to
predict, a bug to fix, and this step to build yourself.
:::
