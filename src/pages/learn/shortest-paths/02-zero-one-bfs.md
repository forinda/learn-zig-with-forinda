---
title: "A deque for free edges"
description: "Check your understanding of why a 0-edge pushes to the front, how many distances the deque holds at once, and why weights of 2 and 5 break it."
group: "Shortest paths"
order: 2
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 20-zero-one-bfs
competency: "I can find shortest paths with the right algorithm for the weights"
---

# A deque for free edges

**Read first:** [A deque for free edges](/contests/shortest-paths/02-zero-one-bfs) in Contests. This lesson checks
you understood it.

## Recall

::: quiz Why does a 0-weight edge push to the front rather than the back?
- [ ] To keep the deque short
- [x] Because the node across it is no further away than the node being drained, so it belongs in the layer being worked on, not the next one
- [ ] Because the back is reserved for unvisited nodes
- [ ] To make the search depth-first along free edges

Pushing it to the back would let a node with a larger distance come off first, and the order the whole argument
rests on would be gone.
:::

::: quiz How many distinct distances can the deque hold at once?
- [ ] One
- [x] Two — `d` at the front and `d + 1` behind it
- [ ] As many as the graph has layers
- [ ] It depends on how many 0-edges there are

Two is exactly enough to stay sorted without comparing anything, which is why no heap is needed.
:::

::: quiz Why does the ring buffer need room for more than `n` entries?
- [ ] Because the source is pushed twice
- [x] Because a node can be pushed again, on a shorter route, before the stale copy of it comes off
- [ ] Because the front and back ends never meet
- [ ] Because every edge is pushed, not every node

The step's assertion asks for `2n + 2`, which is always enough here.
:::

::: quiz The weights are 2 and 5 instead of 0 and 1. Does the deque still work?
- [ ] Yes, after dividing both by their common factor
- [ ] Yes, since there are still only two weights
- [x] No — the two layers are no longer enough to keep the deque in order, and a heap is needed
- [ ] Yes, if the 5-edges push to the front

Two distinct weights are not the condition. One of them being zero is.
:::

## Predict

::: quiz Edges `0→1` costing 1, `0→2` costing 0 and `2→1` costing 0. What is `distance[1]`?

- [x] 0, by way of node 2
- [ ] 1, by the direct edge
- [ ] 2
- [ ] Unreachable

Two free hops beat one paid one, so the cheapest route is also the longest in edges. Counting steps would answer
1 here.
:::

## Fix it

::: quiz This search pushes every improvement to the back. On which inputs does it give a wrong answer?

```zig
const through = distance[v] + cost;
if (through >= distance[w]) continue;
distance[w] = through;
deque.pushBack(w);
```

- [ ] None: the back is where new nodes belong
- [ ] Only on graphs with cycles
- [x] Any graph where a 0-edge leads somewhere a later-drained node also reaches — the node sits behind nodes that are further away, so it is drained out of order and its edges are walked again when the shorter route arrives
- [ ] Only when the source has a 0-edge

Be precise about what "out of order" costs here, because it is not the distances. This loop re-queues a node every
time its distance improves, so a node drained too early is simply drained again later and the answers come out
right — it is not settled for good when it is popped. What the order buys is each node being finished on its
*first* pop. Lose it and you lose the $O(n + m)$, not the answer: the same search becomes relax-until-stable
wearing a queue.
:::

## Build it

```text
$ cd code/projects/contests/steps/20-zero-one-bfs
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

The tests cover the free detour beating the paid edge, a case where counting steps would be wrong, an unreachable
node, the deque wrapping past the end of its buffer, and every source of 800 random 0–1 graphs against relaxing
until nothing changes.

### Exercise

Find the assertion that already fires if any weight is neither 0 nor 1 — it is the loop at the top of
`zeroOneBfs` — and feed it weights of 2 and 5 to watch it catch them. Then write the version that does not have
it, and notice what the caller gets instead: a wrong answer and no complaint. A structure with a precondition
that nothing checks is a trap for whoever reuses it.

Then find out how wrong it goes with the check gone. Run weights of 2 and 5, and compare against
relaxing until nothing changes — count how many nodes disagree. Predict first whether the deque's answers will
be too high or too low, and say why.
