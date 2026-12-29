---
title: "The greatest common divisor"
description: "Euclid's algorithm takes 90 steps at the top of a u64, and the extended version produces the identity that modular inverses are built from."
group: "Numbers"
order: 2
step: 38-gcd
level: "warm-up"
---

# The greatest common divisor

The plain gcd is three lines and everyone knows it. The **extended** version finds $x$ and $y$ with

$$ax + by = \gcd(a, b)$$

and that identity is what gives modular inverses in the next step. So this is less a topic than a tool being
sharpened.

## Euclid

<<< @/code/projects/contests/steps/38-gcd/src/gcd.zig#euclid

Why it terminates quickly: $a \bmod b$ is less than half of $a$ whenever $b \le a/2$, and otherwise
$a \bmod b$ is $a - b$, which is also less than $a/2$. So **two steps at least halve the larger number**.

```text
how many steps gcd(a, b) takes
                       a                       b   steps
     7540113804746346429     4660046610375530309      90   (consecutive Fibonacci: the worst case)
    18446744073709551615    12200160415121876738      35
     1000000000000000000      999999999999999999       2
     1000000000000000000      500000000000000000       1
```

90 steps at the top of a u64, not $10^{18}$ of them. And the worst case is a **Fibonacci pair** — which the
program checks rather than quotes, by building consecutive Fibonacci numbers until they overflow and counting
the steps.

The other three rows are the rest of the story. Two numbers even larger than the Fibonacci pair take 35 steps,
and two consecutive numbers near $10^{18}$ take **2**. Size tells you nothing about the cost; the ratio does, and
the Fibonacci pair is the ratio that is worst — each step removes as little as a step can.

## The order of operations in the lcm

The least common multiple is $\dfrac{ab}{\gcd(a,b)}$, and the order you write it in decides whether it works.

```text
lcm(4294967298, 4294967300)
  their gcd is 2
  a * b overflows u64: yes
  a / gcd * b         = 9223372049739677700
```

`a / gcd * b` cannot overflow when the answer fits, because `a / gcd` is exact. `a * b / gcd` overflows on the
way and is wrong — silently.

::: warning The first version of this page had the wrong numbers
I first wrote this with $2^{32} - 4$ and $2^{32} - 6$, and asserted the product overflowed. It does not:
$(2^{32}-4)(2^{32}-6) \approx 1.8446744 \times 10^{19}$, which still fits in a u64 whose maximum is
$1.8446744073 \times 10^{19}$. Just **over** $2^{32}$ each is what overflows. The test caught it.
:::

## The extended version

<<< @/code/projects/contests/steps/38-gcd/src/gcd.zig#extended

The recursion carries the identity back up. If $bx' + (a \bmod b)y' = g$, then substituting
$a \bmod b = a - \lfloor a/b \rfloor b$ gives

$$ay' + b\left(x' - \left\lfloor \tfrac{a}{b} \right\rfloor y'\right) = g$$

which is the line in the code.

```text
a*x + b*y = gcd(a, b)
      a      b   gcd        x        y   check
      3      5     1       +2       -1   1
     48     18     6       -1       +3   6
     17      5     1       -2       +7   1
    240     46     2       -9      +47   2
```

**Note the negatives.** They are not an edge case: for 3 and 5 the only small answer is
$3 \cdot 2 + 5 \cdot (-1) = 1$. Writing $x$ and $y$ unsigned is the most common way to get this wrong, and it
fails quietly — the arithmetic wraps to a value that still satisfies the identity modulo $2^{64}$.

## Solving $ax + by = c$

<<< @/code/projects/contests/steps/38-gcd/src/gcd.zig#solve

Solvable exactly when $\gcd(a,b)$ divides $c$ — which is the identity read backwards. Every value $ax + by$ can
take is a multiple of the gcd, and the extended algorithm shows the gcd itself is reachable.

## In the project

The identity is checked for **every** pair up to 300, and separately that the `g` it returns really is the
greatest common divisor, found by searching. Two different claims, so two different checks.

The solver's test has a branch worth copying: when it says *no solution*, the test searches a $401 \times 401$
box of $(x, y)$ and asserts none works. A function that returns null is easy to get right by always returning
null, and only the negative case catches that.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/38-gcd/src/gcd.zig [gcd.zig]
<<< @/code/projects/contests/steps/38-gcd/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/numbers/02-gcd) Quizzes on what you just read, a snippet to predict, a
bug to fix, and this step to build yourself.
:::
