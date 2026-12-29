---
title: "Path compression"
description: "Making every walk pay for itself by pointing the whole path at the root, measured as 9.5 hops per item falling to 1 and staying there."
group: "Disjoint sets"
order: 3
step: 09-path-compression
level: "standard"
---

# Path compression

Union by size bounds a walk by $\log_2 n$. Path compression attacks a different thing: having walked a path the
expensive way once, nobody should ever walk it again.

## Flatten on the way back

<<< @/code/projects/contests/steps/09-path-compression/src/sets.zig#find

Two passes. The first finds the root the usual way. The second walks the same path again and points everything it
touches straight at the root.

Not just the item that was asked for — **everything on the path**. That is the whole idea. One question about a deep
item makes every item above it cheap for every future question.

Doing it in one pass needs recursion, or an explicit stack. This needs neither, and a solution holding a million
items has good reason to avoid both.

## What it costs, measured

Take the worst join order from the last step, then ask for every item's root, three times over:

<<< @/code/projects/contests/steps/09-path-compression/src/main.zig#sweeps

```text
$ zig build run -Doptimize=ReleaseFast
built in fast, 1048576 items, log2(n) = 20

deepest item after joining: 19 hops

  sweep    total hops   per item
      1       2097112      2.000
      2       1048575      1.000
      3       1048575      1.000

with the rewriting pass removed:
  sweep    total hops   per item
      1       9961474      9.500
      2       9961474      9.500
      3       9961474      9.500
```

Read the two tables against each other.

**Without compression**, every sweep costs 9.5 hops per item, forever. That is the average depth of the structure,
and nothing ever changes it. Ask the same question a thousand times and pay a thousand times.

**With compression**, the first sweep costs 2.0 hops per item — already better than 9.5, because items asked for
early flatten the paths that items asked for later would have walked. Every sweep after it costs exactly 1.0, and
1.0 is the floor: one hop from an item to the root it now points at directly.

The deepest item started at 19 hops. After one sweep, nothing is more than 1 hop deep. A test asserts exactly that.

## The part worth being careful about

Compression changes the shape of the structure but not a single answer. The step's tests check that deliberately:
the same joins, the same questions, the same results as the two previous steps.

There is also a test that builds a chain by writing the parent array directly, rather than by joining — because once
union by size is in place, you cannot *construct* a deep tree through the public interface, and the thing being
tested is what happens to a deep path.

<<< @/code/projects/contests/steps/09-path-compression/src/sets.zig#flatten

The second of those is the one that states the point: the first walk costs 4 hops, the second costs 1.

## In the project

The hardest test to write here is the one that checks the answers rather than the shape. It runs random joins and,
after every single one, compares every pair against a deliberately stupid reachability check — repeated sweeps over
the recorded pairs until nothing changes. That is $O(n^2 m)$ and runs on 40 items, which is the right trade: the
slow version has no cleverness in it to be wrong.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/09-path-compression/src/sets.zig [sets.zig]
<<< @/code/projects/contests/steps/09-path-compression/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/disjoint-sets/03-path-compression) Quizzes on what you just read, a snippet
to predict, a bug to fix, and this step to build yourself.
:::
