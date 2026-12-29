---
title: "Rebuilding from remainders"
description: "The Chinese remainder theorem: combining congruences, when they contradict each other, and carrying one value as two remainders so a calculation that overflows can be reassembled."
group: "Numbers"
order: 5
step: 41-remainders
level: "standard"
---

# Rebuilding from remainders

Given that $x$ leaves remainder $r_1$ modulo $m_1$ and $r_2$ modulo $m_2$, find $x$.

Two reasons this is worth a step. The obvious one is that problems ask it directly. The better one is that it
lets a calculation that would overflow one modulus be done under **several small ones** and reassembled — the
same idea as working in base 10 digit by digit, with the digits being remainders.

## Combining two

<<< @/code/projects/contests/steps/41-remainders/src/remainders.zig#pair

The derivation: write $x = r_1 + m_1 t$. Then $r_1 + m_1 t \equiv r_2 \pmod{m_2}$, so
$m_1 t \equiv r_2 - r_1 \pmod{m_2}$ — a linear congruence the extended gcd from step 38 solves.

```text
x = 2 mod 3, x = 3 mod 5, x = 2 mod 7
  x = 23, and every x = 23 + 105k works
  check: 23 mod 3 = 2, mod 5 = 3, mod 7 = 2
```

The moduli multiply to 105, and the answer is unique within any run of 105 consecutive numbers. That uniqueness
is the theorem: $k$ coprime moduli multiplying to $M$ pick out exactly one value in every window of $M$.

## When they contradict

```text
when two congruences cannot both hold
  x = 1 mod 2 and x = 3 mod 4   ->  x = 3 mod 4
  x = 1 mod 2 and x = 2 mod 4   ->  impossible
  x = 3 mod 6 and x = 5 mod 10   ->  x = 15 mod 30
  x = 2 mod 6 and x = 8 mod 10   ->  x = 8 mod 30
```

The second line is a contradiction: the first congruence says odd, the second says even.

The rule is that $\gcd(m_1, m_2)$ must divide $r_2 - r_1$. With coprime moduli that is automatic, which is why
the usual statement assumes it — but "impossible" is a real answer, and worth returning rather than assuming
away. The third and fourth rows show the general case working: 6 and 10 share a factor of 2, and both pairs
happen to agree on it.

## Carrying a value as several remainders

```text
carrying one value as two remainders
  the value            123456789012345
  mod 1000000007       788148153
  mod 998244353        915143776
  rebuilt              123456789012345   correct: yes
  unique up to         998244359987710471
```

Two 30-bit moduli together address about $10^{18}$. That is the point: a calculation that overflows one of them
can be done under both and reassembled afterwards.

This is how you get an exact answer from modular arithmetic when the true answer is large but bounded. Work modulo
several primes, then rebuild — and the product of the moduli tells you the largest value you can recover.

## In the project

The cross-test finds the answer by **searching** every value below the lcm and asserts the algorithm agrees,
including on the contradictory cases where the search finds nothing. Four thousand random systems of up to four
congruences, with moduli small enough that exhaustive search is possible.

A separate test does the practical thing: pick a random value below $97 \cdot 98 \cdot 99 \cdot 101$, reduce it
by each modulus, and check it comes back. That is the use the step exists for, so it gets its own test rather
than being left as a claim in prose.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/41-remainders/src/remainders.zig [remainders.zig]
<<< @/code/projects/contests/steps/41-remainders/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/numbers/05-remainders) Quizzes on what you just read, a snippet to
predict, a bug to fix, and this step to build yourself.
:::
