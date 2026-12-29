---
title: "Matching"
description: "Check your understanding of why capacity 1 everywhere expresses a matching exactly, why integrality is free, and why the direct version beats the network by 19x."
group: "Flows and matching"
order: 4
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 28-matching
competency: "I can model a matching problem as a flow"
---

# Matching

**Read first:** [Matching](/contests/flows/04-matching) in Contests. This lesson checks you understood it.

## Recall

::: quiz In the flow network for a matching, what stops a right node being used twice?
- [ ] The search marking it as tried
- [x] Its capacity-1 edge to the sink
- [ ] The source's capacity
- [ ] The allowed-pairs list

And the capacity-1 edge from the source does the same for each left node. Every constraint becomes a capacity.
:::

::: quiz Why does nobody get matched half way?
- [ ] Because the algorithm rounds the answer
- [x] Because with whole-number capacities every augmenting path pushes a whole number, so the flow is whole
  throughout
- [ ] Because each node appears once
- [ ] Because the capacities are all 1

The integrality is a consequence, not an assumption — which is why no separate argument is needed for it.
:::

::: quiz What does "displace the holder of a taken right node" correspond to in the flow network?
- [ ] Removing an edge
- [x] Augmenting along a residual edge — cancelling the earlier pairing so the flow can be rerouted
- [ ] Restarting the search
- [ ] Increasing a capacity

The direct algorithm is the same algorithm with the network left implicit.
:::

::: quiz The direct version was 19× faster than building the network. Why?
- [ ] It uses a better algorithm
- [x] It leaves the source, sink and capacities implicit, so each search walks the allowed pairs instead of a
  network three times the size
- [ ] It skips the integrality check
- [ ] It does fewer searches

Same algorithm, 2,001 searches either way. The cost is what each search has to walk.
:::

## Predict

::: quiz Four left nodes all allow only right node 0. What does the matching return?

- [x] 1 — only one of them can have it, and displacement cannot help because nobody has anywhere else to go
- [ ] 4, one per left node
- [ ] 0, since they conflict
- [ ] 2, by displacing twice

Displacement only helps when the displaced holder has an alternative. The step tests this case.
:::

## Fix it

::: quiz This `pairUp` matches fewer pairs than it should, and sometimes loops for ever. What is missing?

```zig
pub fn pairUp(pairs: Pairs, left: u32, taken_by: []i32) bool {
    for (pairs.allowed(left)) |right| {
        if (taken_by[right] == -1 or pairUp(pairs, @intCast(taken_by[right]), taken_by)) {
            taken_by[right] = @intCast(left);
            return true;
        }
    }
    return false;
}
```

- [ ] `taken_by` should be initialised to 0
- [x] The `tried` array — without it the recursion revisits right nodes it has already failed on within the same
  attempt, which on a cycle of displacements never terminates
- [ ] It should return false when `taken_by[right]` is set
- [ ] The assignment should happen before the recursion

Each attempt needs its own cleared `tried`, not one shared across attempts: a right node that could not help
*this* left node may well help the next.
:::

## Build it

```text
$ cd code/projects/contests/steps/28-matching
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

The tests cover displacement, a left node nothing allows, everyone wanting the same right node, 600 random
graphs against both the explicit flow network and every assignment by brute force, and König's theorem checked
both as a number and as a constructed cover.

### Exercise

Report the pairs, not just how many: walk `taken_by` and print who got what, then check that every pair printed
is in the allowed list and that nobody appears twice. A matching of the right size made of pairs that are not
allowed would pass a count-only test.

Then use it on something that is not two groups. A grid where some cells are blocked, and you must place pieces
so no two share a row or column, is a matching between rows and columns — write it, and say what the matching's
size means back in the grid's own terms.

Then try the harder shape: pairing within **one** group, where any two members may be paired. Find out what
breaks in the argument above, and look up what it takes to fix it — the answer has a name and is considerably
harder than this page.
