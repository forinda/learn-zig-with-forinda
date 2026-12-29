---
title: "Path compression"
description: "Check your understanding of flattening a path on the way back from the root, why the first sweep already costs less than the uncompressed one, and why 1.0 hops is the floor."
group: "Disjoint sets"
order: 3
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 09-path-compression
competency: "I can explain why union-find is almost constant per operation"
---

# Path compression

**Read first:** [Path compression](/contests/disjoint-sets/03-path-compression) in Contests. This lesson checks you
understood it.

## Recall

::: quiz Which items get pointed at the root by one call to `find`?
- [ ] Only the item that was asked for
- [ ] Only the item's direct parent
- [x] Every item on the path walked, all the way up
- [ ] Every item in the group

That is where the saving comes from: one question about a deep item makes the whole path above it cheap.
:::

::: quiz With compression, the **first** sweep cost 2.0 hops per item while the uncompressed structure cost 9.5. Why
is the first sweep already cheaper?
- [ ] The first sweep skips items that are already roots
- [x] Items asked for early flatten paths that items asked for later would otherwise have walked
- [ ] The measurement counts hops after rewriting
- [ ] Union by size had already reduced the depth

The saving starts inside the first pass, not after it.
:::

::: quiz Every sweep after the first cost exactly 1.000 hops per item. Why exactly 1?
- [ ] Averaging rounds it to 1
- [x] Every non-root points straight at its root, so each walk is one hop — and that is the minimum possible
- [ ] One hop is the cost of the rewriting pass
- [ ] Because `n` is a power of two

There is no structure cheaper than "everything one hop from the root".
:::

::: quiz Why does the step build its deep chain by writing the parent array directly instead of by joining?
- [ ] Joining is too slow for a test
- [x] With union by size in place, the public interface cannot produce a deep tree, and a deep path is what is being
  tested
- [ ] To avoid the `ra == rb` guard
- [ ] Because `init` resets the sizes

The two improvements interact: one of them makes the other's test case unreachable through normal use.
:::

## Predict

::: quiz This version rewrites only the item asked for, not the whole path. After `find(0)` on the chain
`0→1→2→3→4`, what is `depth(2)`?

```zig
var root = x;
while (self.parent[root] != root) root = self.parent[root];
self.parent[x] = root;
return root;
```

- [ ] 1, same as the full version
- [x] 2 — item 0 now points at the root, but items 1, 2 and 3 were left where they were
- [ ] 0
- [ ] 3

This is "path halving"'s weaker cousin. It is still an improvement and still correct, but it throws away most of the
walk it already paid for.
:::

## Fix it

::: quiz This rewriting pass hangs on any path longer than one hop. Why?

```zig
var at = x;
while (self.parent[at] != root) {
    self.parent[at] = root;
    at = self.parent[at];
}
```

- [ ] The loop condition should compare against `at`
- [x] It overwrites `parent[at]` before reading it, so `at` becomes `root` immediately and the items above `x` are
  never reached — and on a path where `x` is the root's child it spins
- [ ] `root` is not yet known at that point
- [ ] It should walk from the root downwards

The fix is to save the next step first: `const next = self.parent[at]; self.parent[at] = root; at = next;`. Reading
a pointer after you have overwritten it is the classic shape of this bug.
:::

## Build it

```text
$ cd code/projects/contests/steps/09-path-compression
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

The tests check that compression changes no answer, that one find flattens the whole path it walked, that the second
find on the same path costs 1 hop, and that random joins agree with a deliberately stupid reachability check after
every single join.

### Exercise

Implement **path halving** instead: on the way up, point each item at its grandparent, in one pass with no second
walk. Then measure the three sweeps against the two-pass version.

Predict first which one wins on the first sweep and which wins afterwards, and why. Both are used in practice, and
the reason is in the numbers you are about to print.
