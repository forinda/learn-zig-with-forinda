---
title: "Nim, and one exclusive-or"
description: "Check your understanding of the two claims that prove the xor rule, why twenty-one stones defeat a search, and the one condition under which misère differs."
group: "Greedy and games"
order: 3
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 30
step: 57-nim
competency: "I can find the winning move in an impartial game"
---

# Nim, and one exclusive-or

**Read first:** [Nim, and one exclusive-or](/contests/greedy-and-games/03-nim) in Contests. This lesson checks
you understood it.

## Recall

::: quiz Why does every move from a nim-sum of zero leave a non-zero nim-sum?
- [ ] Because the piles shrink
- [x] Because a move changes one pile from $a$ to $b \ne a$, and the new nim-sum is $a \oplus b$, which is
  non-zero precisely because the two differ
- [ ] Because zero is the empty position
- [ ] It does not; some moves keep it at zero

One line, and it is half the proof.
:::

::: quiz From a nim-sum of $s \ne 0$, how do you find the move to zero?
- [ ] Take all of the largest pile
- [x] Take the highest set bit of $s$, find a pile with that bit set, and reduce it to `pile xor s` — the shared
  bit guarantees the result is smaller, so the move is legal
- [ ] Equalise the two largest piles
- [ ] Search the moves

The argument that such a pile exists is that the bit got into the nim-sum from somewhere.
:::

::: quiz `5 6 7` searched in 24 ms; `6 7 8` exhausted 200 million positions. Why does three stones do that?
- [ ] Because 6 7 8 has a larger nim-sum
- [x] Because the search explores every **order** of play rather than every position, and the orders grow far
  faster than the positions do
- [ ] Because the budget was too small
- [ ] Because the piles are closer together

Memoising by position would fix the orders problem and still leave $(a+1)(b+1)(c+1)$ entries.
:::

::: quiz Under what condition does misère Nim differ from normal Nim?
- [ ] When the number of piles is odd
- [x] Only when every pile has exactly one stone — then it is parity, the opposite of the normal answer, and
  everywhere else the two rules agree
- [ ] When the nim-sum is zero
- [ ] When there are more than three piles

Because a player holding a pile of two or more chooses how the single-stone endgame is reached.
:::

## Predict

::: quiz A position has piles `0 0 5`. What does `firstPlayerWins` return, and what is the winning move?

- [x] True, and the move is to take all 5 — the nim-sum is 5, its highest bit is in the only non-empty pile, and
  `5 xor 5 = 0`
- [ ] False, since two piles are empty
- [ ] True, but `winningMove` returns null
- [ ] It depends on the pile order

Empty piles contribute nothing to the exclusive-or and need no special handling, which is worth checking rather
than assuming — a formulation that filtered them out first would be doing unnecessary work.
:::

## Fix it

::: quiz This `winningMove` compiles and is wrong. Which input shows it?

```zig
const s = nimSum(piles);
if (s == 0) return null;
for (piles, 0..) |p, i| {
    const target = p ^ s;
    if (target < p) return .{ .pile = i, .take = p - target };
}
unreachable;
```

- [ ] Nothing is wrong with it
- [x] Nothing — `target < p` holds exactly when the pile has the nim-sum's highest set bit, so this finds the
  same move by a different test
- [ ] A position with an empty pile
- [ ] A position with one pile

The trap is assuming the high-bit search is essential. It is the *proof's* construction; `target < p` is an
equivalent test, and knowing why they agree is the point. The `unreachable` is still justified for the same
reason: some pile has that bit.
:::

## Build it

```text
$ cd code/projects/contests/steps/57-nim
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

The two claims of the proof are checked directly over 20,000 positions — enumerating every legal move from each
zero position — and both rules against the definition applied to the combined game, memoised by position so the
reference terminates at all.

### Exercise

Measure how large a position the search can answer within one second, and predict the next size before you run
it. Report both numbers, including where your prediction was wrong.

Then implement **Moore's Nim**, where a player may take from up to $k$ piles in one turn. The rule generalises:
write the pile sizes in binary and require each bit column to sum to zero modulo $k+1$. Check it against a
search for $k = 2$ on small piles, and say what the ordinary xor rule is a special case of.
