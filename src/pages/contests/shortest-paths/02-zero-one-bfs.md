---
title: "A deque for free edges"
description: "When edges cost 0 or 1, a queue with two ends does a heap's job: still one pass, still no comparisons, and the smallest possible change to the search that already worked."
group: "Shortest paths"
order: 2
step: 20-zero-one-bfs
level: "standard"
---

# A deque for free edges

A plain queue works because each node enters it one layer further out than the last. Give one edge a weight of 0
and that breaks: the node across it belongs in the **current** layer, not the next one.

The repair is as small as the damage.

## One end becomes two

<<< @/code/projects/contests/steps/20-zero-one-bfs/src/zeroone.zig#search

A 1-edge pushes to the back, as before. A 0-edge pushes to the **front**, because the node across it is no
further away than the node being drained.

Taken at the distances they were *pushed with*, the deque then holds at most two values at any moment — `d` at
the front and `d + 1` behind — so it is still in order, and each node is still finished the first time it comes
off. That is a heap's job done by a queue with two ends: $O(n + m)$ rather than $O(m \log n)$, and not one
comparison of distances in the whole run.

"Pushed with" is doing real work in that sentence. The deque holds node numbers, not distances, and a node
already sitting in it can have its distance lowered before its entry comes off. Read the deque's entries against
the distance array as it stands *now* and you can find three values, out of order. The ordering the argument
needs is the one the entries had when they went in, and the stale entry is harmless: by the time it surfaces, the
node is already settled nearer and nothing it offers is accepted.

The ring buffer underneath needs room for more than `n` entries, because a node can be pushed again before the
stale copy of it comes off:

<<< @/code/projects/contests/steps/20-zero-one-bfs/src/zeroone.zig#deque

## On a grid

The shape this fits is any "fewest walls to break" problem: a grid where most moves are free and some cost.

```text
$ zig build run -Doptimize=ReleaseFast
built in fast, a 1000x1000 grid: 1000000 nodes, 3996000 edges, 70% of them costing 1

0-1 search with a deque       35.26 ms
  corner to corner costs 428, over a path of at least 1998 moves
  142 million nodes and edges a second, and not one comparison of distances

on a 150x150 grid, against relaxing until nothing changes
  deque                   0.468 ms
  relax until stable      4.004 ms, 41 sweeps
  same answer: yes, deque 9x faster
```

A million nodes in 35 ms. The corner-to-corner route costs 428 over a path of at least 1,998 moves, which is the
whole point: most of those moves are free, and the algorithm is finding the ones that are not.

## What counting steps would have said

<<< @/code/projects/contests/steps/20-zero-one-bfs/src/main.zig#steps

```text
counting steps instead disagrees on 22498 of 22500 nodes
and overstates one of them by 229: it counts moves, not what they cost.
```

Not "sometimes wrong". Wrong on **22,498 of 22,500** nodes, and out by 229 on the worst of them. The previous
step's search is not a rough approximation here; it is answering a different question.

## When to reach for it

A deque is the right tool in exactly one situation, and it is narrow: **every weight is 0 or 1**. Two distinct
weights that are not 0 and 1 — say 2 and 5 — break it, because the deque's two layers are no longer enough to
keep the order.

That is worth knowing because the next step handles any **non-negative** weights, and costs a $\log n$ factor to
do it — negative weights are step 22's problem, because Dijkstra's settling argument needs that no edge
subtracts. If
your weights really are 0 and 1, this is free speed; if they are not, do not force them.

## In the project

The exhaustive test runs every source of 800 random 0–1 graphs against relaxing until nothing changes.

The deque has its own test, separate from the search: push, pop, and push again so that the head wraps past the
end of the buffer, then check both ends still come back in order. A ring buffer that is only ever exercised
through the search gets tested on the paths the search happens to take, which are not the awkward ones.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/20-zero-one-bfs/src/zeroone.zig [zeroone.zig]
<<< @/code/projects/contests/steps/20-zero-one-bfs/src/graph.zig [graph.zig]
<<< @/code/projects/contests/steps/20-zero-one-bfs/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/shortest-paths/02-zero-one-bfs) Quizzes on what you just read, a snippet
to predict, a bug to fix, and this step to build yourself.
:::
