---
title: "Connected or not"
description: "Check your understanding of the parent array, why joining needs a guard against joining a group to itself, and why the join order decides the cost."
group: "Disjoint sets"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 07-connected-or-not
competency: "I can keep track of which things belong to the same group"
---

# Connected or not

**Read first:** [Connected or not](/contests/disjoint-sets/01-connected-or-not) in Contests. This lesson checks you
understood it.

## Recall

::: quiz What does the parent array hold for an item that is the root of its group?
- [ ] Zero
- [ ] The size of its group
- [x] Its own index
- [ ] The index of the first item joined to it

`parent[x] == x` is how `find` knows to stop walking.
:::

::: quiz Why is answering with a graph traversal too slow?
- [ ] Traversal gives the wrong answer when groups merge
- [x] It is a full walk per question, so 200,000 questions make it $O(nm)$
- [ ] It needs an allocator
- [ ] Graphs cannot represent merging groups

The structure answers each question in a few hops instead of a walk.
:::

::: quiz Both join orders ended with one group of 100,000 and gave identical answers. What differed by 76,196×?
- [ ] The number of joins performed
- [ ] The memory used
- [x] How far items sat from their root, and so what every `find` cost
- [ ] The number of groups created along the way

Joining neighbours in order builds a chain of depth 99,999. Joining onto one root builds a tree of depth 1.
:::

::: quiz In a contest, who chooses the order the joins arrive in?
- [x] The problem setter, which is why the structure cannot rely on a kind order
- [ ] You, by sorting the input first
- [ ] Nobody: the order does not affect correctness
- [ ] The judge, at random

Correctness is unaffected. The cost is not, and a setter who knows this structure will pick the bad order.
:::

## Predict

::: quiz `join` is called on two items already in the same group. With the guard removed, what happens on the next
`find`?

```zig
const ra = self.find(a);
const rb = self.find(b);
self.parent[ra] = rb;
```

- [ ] Nothing: writing the same value twice is harmless
- [ ] The group count becomes wrong by one
- [x] `ra` and `rb` are the same root, so it points at itself — harmless — but joining `1, 0` after `0, 1` points a
  root at its own descendant and `find` loops forever
- [ ] It panics on an out-of-bounds index

The first case is benign and the second hangs. That is why the guard is a correctness check, not tidiness.
:::

## Fix it

::: quiz This `find` compiles and returns a plausible answer. What is wrong?

```zig
pub fn find(self: Sets, x: u32) u32 {
    return self.parent[x];
}
```

- [ ] It needs to return `x` when `x` is a root
- [x] It returns the parent, not the root, so two items in one group report different "roots" unless both are one
  hop down
- [ ] It should walk down rather than up
- [ ] It fails only on groups of size 1

It is right for a tree of depth 1, which is exactly what a small hand-written test tends to build — so this passes
`join(0, 1); connected(0, 1)` and fails the moment a group is three items deep.
:::

## Build it

```text
$ cd code/projects/contests/steps/07-connected-or-not
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

The tests cover the symmetry, that connection carries through a third item, that a repeated join does not hang, and
that the chain order leaves an item 63 hops from its root.

### Exercise

Add a `groupSizes` that returns how many groups there are of each size, then use it to check the two join orders
really do produce the same groups and not merely the same group count.

Then make the ratio worse. The run reports 76,196× at 100,000 items; predict what it becomes at 200,000 before
changing `n`, then check. The relationship is not linear — work out why from what `find` costs in each case.
