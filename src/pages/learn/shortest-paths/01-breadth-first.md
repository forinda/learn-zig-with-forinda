---
title: "Breadth first"
description: "Check your understanding of why a queue gives shortest paths, what the flat graph layout buys, and the one assumption the whole argument rests on."
group: "Shortest paths"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 19-breadth-first
competency: "I can find shortest paths with the right algorithm for the weights"
---

# Breadth first

**Read first:** [Breadth first](/contests/shortest-paths/01-breadth-first) in Contests. This lesson checks you
understood it.

## Recall

::: quiz Why does taking nodes off a queue give shortest paths?
- [ ] Because the queue is sorted as nodes are added
- [x] Because each node leaves one layer further out than the last, so the queue is already in order of distance
- [ ] Because every node is visited twice
- [ ] Because the graph is stored flat

Nobody sorts it. The order falls out of adding each node's neighbours behind it.
:::

::: quiz Which assumption does that argument depend on?
- [ ] That the graph is connected
- [ ] That no node has more than one edge to another
- [x] That every edge costs the same
- [ ] That the graph has no cycles

It is the assumption the next four steps are about losing.
:::

::: quiz In `Graph.build`, why does the last loop shift every offset back down by one?
- [ ] To leave room for a sentinel
- [x] Because placing the edges advanced each node's cursor until it sat where the next node begins
- [ ] Because the node count is one less than the array length
- [ ] To sort each node's neighbours

The cursors and the offsets are the same array, which is what makes the second pass free and the shift necessary.
:::

::: quiz The queue beat sweeping by 2× on the million-edge random graph and 3,196× on a 20,000-node ring. Why the
difference?
- [ ] The ring has fewer edges, so the queue has less to do
- [x] Sweeping costs one round per layer, and the random graph's chords make everything nine steps from
  everything while the ring's far side is 10,000 steps away
- [ ] The random graph does not fit in cache
- [ ] The ring measurement is dominated by noise

The cost of the slow version follows the graph's diameter. Pick the graph that shows that, not the one that hides
it.
:::

## Predict

::: quiz A graph has edges `0→1`, `1→2`, `2→3` and `0→3`. The search starts at 0. What is `distance[3]`?

- [x] 1, by the direct edge
- [ ] 3, by the long way round
- [ ] 0
- [ ] Unreachable

Both routes exist, and the queue reaches 3 by the shorter one first. If the direct edge were expensive and the
others cheap, this answer would be the wrong one — which is the step's closing point.
:::

## Fix it

::: quiz This search sets the distance correctly but can run for ever on a graph with a cycle. What is missing?

```zig
while (head < tail) {
    const v = queue[head];
    head += 1;
    for (g.neighbours(v)) |w| {
        distance[w] = distance[v] + 1;
        queue[tail] = w;
        tail += 1;
    }
}
```

- [ ] `head` should be reset after each layer
- [x] The check that `w` has not been reached already — without it a node is queued once per edge into it, and a
  cycle queues it for ever
- [ ] `distance[v] + 1` should be `distance[v]`
- [ ] The queue needs to be a deque

On a tree it terminates and even gives the right answer, which is the worst kind of bug: the test you would write
first passes.
:::

## Build it

```text
$ cd code/projects/contests/steps/19-breadth-first
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

The tests check a worked example, the offsets of a graph whose middle node has no edges, a node nothing reaches,
and every source of 500 random graphs against relaxing until nothing changes.

### Exercise

Record the route, not only its length: keep a `from` array, set it when a node is first reached, and walk it back
from the target. Test that the path it gives really is a path — that consecutive nodes are joined by an edge —
rather than only that its length matches.

Then measure the thing the page asserts. Build rings of several sizes and plot the sweep count against the
diameter. It should be the diameter minus one, every time.
