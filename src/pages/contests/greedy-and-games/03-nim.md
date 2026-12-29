---
title: "Nim, and one exclusive-or"
description: "The first player wins exactly when the xor of the pile sizes is non-zero. Two claims prove it, and the search that would confirm it by definition gives up at twenty-one stones."
group: "Greedy and games"
order: 3
step: 57-nim
level: "standard"
---

# Nim, and one exclusive-or

Two players alternate. On each turn a player removes any positive number of stones from exactly one pile.
Whoever takes the last stone wins. Both play perfectly.

The answer is one line: **the first player wins exactly when the exclusive-or of the pile sizes is non-zero.**

That is not obvious, and the whole value of this step is the proof — which is two claims about what a move can
and cannot do.

<<< @/code/projects/contests/steps/57-nim/src/nim.zig#xor

**From nim-sum zero, every move leaves non-zero.** A move changes exactly one pile, from $a$ to $b$ with
$b \ne a$. The new nim-sum is $0 \oplus a \oplus b = a \oplus b$, which is non-zero precisely because
$b \ne a$.

**From nim-sum $s \ne 0$, some move leaves zero.** Let $h$ be the highest set bit of $s$. Some pile has that bit
set — the bit got into the nim-sum from somewhere. Call it $a$, and let $b = a \oplus s$. Since $a$ and $s$
share the bit at $h$, the exclusive-or clears it, so $b < a$ and the move is legal. The new nim-sum is
$s \oplus a \oplus b = 0$.

Together: a player facing non-zero hands their opponent zero every turn until the piles are empty, and the empty
position has nim-sum zero and no moves — a loss for whoever faces it.

## The proof, written out

<<< @/code/projects/contests/steps/57-nim/src/nim.zig#move

The second claim is constructive, so this function *is* that half of the proof. Find the highest set bit of the
nim-sum, find a pile with that bit set, reduce it to `pile xor sum`. The assertion `target < p` is the claim
being checked at runtime rather than assumed.

```text
small positions, and the move that wins them
            piles   nim-sum   to move   the winning move
  1 2                     3      wins   take 1 from pile 1 (leaving 1)
  1 2 3                   0     loses   none: every move loses
  3 4 5                   2      wins   take 2 from pile 0 (leaving 1)
  1 3 5 7                 0     loses   none: every move loses
  10 20 30                0     loses   none: every move loses
```

`1 3 5 7` is a classic puzzle precisely because the sizes look unbalanced and the exclusive-or says otherwise.

## Why not just search

```text
the xor rule against searching the game tree (budget 200000000 positions)
        position     search   formula   agree          positions       time
  3 3               loses     loses     yes                137        0 ms
  4 4               loses     loses     yes                825        0 ms
  5 5               loses     loses     yes               5361        0 ms
  5 6 7              wins      wins     yes            6616880       24 ms
  6 7 8           gave up      wins       -          200000000      718 ms
  7 8 9           gave up      wins       -          200000000      719 ms
  8 9 10          gave up      wins       -          200000000      723 ms
```

`5 6 7` is eighteen stones and finishes in 24 ms. `6 7 8` is twenty-one stones and exhausts two hundred million
positions without answering. **Three more stones.**

The search explores every *order* of play rather than every position, and there are far more orders than
positions. Memoising by position would fix that and still leave a table of $(a+1)(b+1)(c+1)$ entries, which is
hopeless when a pile holds a billion stones.

The formula is three exclusive-ors whatever the sizes are. That gap is what the proof buys — and the budget in
the code is the honest part, since without it the search simply does not return.

## Misère: almost the same rule

<<< @/code/projects/contests/steps/57-nim/src/nim.zig#misere

```text
misere Nim: taking the last stone LOSES
            piles   normal   misere   same?
  1                   wins    loses      no
  1 1                loses     wins      no
  1 1 1               wins    loses      no
  1 1 1 1            loses     wins      no
  1 1 2               wins     wins     yes
  1 2 3              loses    loses     yes
  3 5 7               wins     wins     yes
```

The two rules differ **only** where every pile has one stone, and there misère is simple parity — the exact
opposite of the normal answer. Everywhere else they agree.

The reason is worth having: a player holding a pile of two or more chooses whether to leave an odd or an even
number of single-stone piles, so the parity question never becomes binding until it is already decided. "Almost
the same" is doing real work here, and the condition is `some pile has two or more`, not a special case list.

## In the project

The two claims of the proof are checked **directly**, which is more interesting than checking the conclusion: for
20,000 random positions, if the nim-sum is zero the test enumerates *every* legal move and asserts each leaves
non-zero; if it is non-zero, it asserts `winningMove` finds a move to zero.

Both rules are then checked against the definition applied to the combined game — winning if some move leads to
a losing position, with no mention of exclusive-or — over 3,000 random positions of up to four piles.

That reference **remembers** each position's verdict, and the memoising is worth a sentence. It is not borrowing
from the formula: the recursion is unchanged. It only stops the search re-deriving the same position through
every order of play, which is the exact thing that made the version in the program give up at twenty-one stones.
Without it the test does not terminate; with it, it runs in a second.

The misère reference inverts in exactly one line — a player facing an empty position has *won* — and that line
is the whole difference between the two games.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/57-nim/src/nim.zig [nim.zig]
<<< @/code/projects/contests/steps/57-nim/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/greedy-and-games/03-nim) Quizzes on what you just read, a snippet to
predict, a bug to fix, and this step to build yourself.
:::
