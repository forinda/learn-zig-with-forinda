---
title: "Union by size"
description: "Check your understanding of why hanging the smaller group under the larger bounds every walk by log2 n, and why the previous step's worst order became this one's best."
group: "Disjoint sets"
order: 2
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 08-union-by-size
competency: "I can keep track of which things belong to the same group"
---

# Union by size

**Read first:** [Union by size](/contests/disjoint-sets/02-union-by-size) in Contests. This lesson checks you
understood it.

## Recall

::: quiz Why does hanging the smaller group under the larger bound depth by $\log_2 n$?
- [ ] Because the larger group is always shallower
- [x] An item only gets deeper when its group is the smaller one, and then its group at least doubles — which can
  happen at most $\log_2 n$ times
- [ ] Because the sizes are stored at the root
- [ ] Because merging two trees of depth $d$ gives depth $d + 1$

The doubling is what caps it. Nothing can double past $n$ more than $\log_2 n$ times.
:::

::: quiz The chain join order left the previous step at depth 99,999 and this step at depth 1. Why?
- [ ] Because the sizes are compared
- [x] Joining `i` to `i+1` always puts a group of one item under a group of `i`, so the lone item hangs off the big
  root and nothing else moves
- [ ] Because the chain is sorted
- [ ] Because path compression flattened it

The rule turns the previous step's worst input into its best, which is why finding the real worst case takes thought.
:::

::: quiz What join order actually costs union by size the most?
- [ ] Joining everything onto item 0
- [ ] Joining neighbours in order
- [x] Merging equal against equal, doubling each round — a knockout tournament
- [ ] A random order

The swap only leaves a tree deeper when the groups were the same size, so that order makes it happen every round.
:::

::: quiz Under the worst order at 100,000 items, how many sat at the full depth of 16?
- [ ] About half of them
- [ ] 6,188
- [x] Two
- [ ] None: the bound is never reached

The bound is tight but almost nothing reaches it. The average depth is far lower, which the next steps make precise.
:::

## Predict

::: quiz The comparison is written with `>=` instead of `>`, so equal sizes also swap. What changes?

```zig
if (self.size[ra] >= self.size[rb]) std.mem.swap(u32, &ra, &rb);
```

- [x] Nothing that matters: with equal sizes either choice is as good, so the bound and the depths are unaffected
- [ ] The bound becomes $\log_2 n + 1$
- [ ] Groups end up with the wrong sizes
- [ ] The tournament order no longer reaches depth 16

When the two are the same size, "smaller under larger" has no preference. Both versions are correct.
:::

## Fix it

::: quiz This `join` keeps the size array but updates it in the wrong place. What goes wrong, and when?

```zig
if (self.size[ra] > self.size[rb]) std.mem.swap(u32, &ra, &rb);
self.parent[ra] = rb;
self.size[ra] += self.size[rb];
```

- [ ] Nothing: the sizes are symmetric
- [x] The size is added to the root that just stopped being a root, so the surviving root keeps its old size and the
  rule starts comparing wrong numbers
- [ ] It double-counts, making every group twice its real size
- [ ] It panics when the two groups are equal in size

`ra` is now a child. Its size is never read again, and `rb`'s size is stale — so from then on the structure hangs
large groups under small ones and the bound is gone. The test that totals the sizes catches it.
:::

## Build it

```text
$ cd code/projects/contests/steps/08-union-by-size
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

The tests assert the bound under 200 random join orders, and that the tournament order reaches exactly 16 at
$2^{16}$ items — a number rather than an inequality, so a weakened rule is caught.

### Exercise

Union by **rank** is the usual alternative: track the tree's height rather than its size, and hang the shorter under
the taller. Implement it alongside, then check that both give the same depth bound under the tournament order.

Then find a join order where the two disagree about which root survives, and work out whether either is worse for
depth. The answer is more interesting than it looks.
