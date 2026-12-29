---
title: "Connected or not"
description: "Keeping track of which things belong to the same group while the groups keep merging, with a structure of one array, and the join order that makes it cost a full walk of the input."
group: "Disjoint sets"
order: 1
step: 07-connected-or-not
level: "warm-up"
---

# Connected or not

A question that turns up everywhere: are these two things in the same group? Asked while the groups keep merging,
and asked far too often to answer by searching.

Part 5's [graphs](/guide/data-structures/31-graphs) can answer it — walk from one and see whether you reach the
other. That is a full traversal per question. With 200,000 questions it is $O(nm)$, and
[what fits](/contests/budgets/01-what-fits) already told you what to do with a number like that.

## One array

Each group is a tree, and every item points at its parent. The item at the top points at itself, and that root is
what the group is called. Two things are in the same group when walking up from each ends at the same place.

That is the entire structure: one array of parents.

<<< @/code/projects/contests/steps/07-connected-or-not/src/sets.zig#find

Joining two groups is one write — point one root at the other:

<<< @/code/projects/contests/steps/07-connected-or-not/src/sets.zig#join

The `ra == rb` guard looks like a tidiness check. It is not. Without it, joining two items already in the same
group points a root at something below itself, and `find` walks a loop that never ends.

## The order you are not given

Here is what the structure costs when the joins arrive in an unhelpful order. Both runs below end with the same
200,000 items in the same single group, and both answer every question correctly:

<<< @/code/projects/contests/steps/07-connected-or-not/src/main.zig#chain

<<< @/code/projects/contests/steps/07-connected-or-not/src/main.zig#star

```text
$ zig build run -Doptimize=ReleaseFast
built in fast, 100000 items

joined in order:  1 group, item 0 is 99999 hops from its root
                  1000 finds took 124.4 ms

joined onto one:  1 group, item 0 is 0 hops from its root
                  1000 finds took 0.0016 ms

Same groups, same answers, 76196x the cost.
```

**76,196 times.** Joining neighbours in order points each old root at the new one, so the tree is a chain and `find`
walks all of it. Joining everything onto one root gives a tree of depth 1.

The answers are identical. The only difference is the order the joins arrived in, and in a problem that order is
given to you.

## In the project

The structure is twenty lines and the tests are longer, which is the right proportion here: this is a thing other
algorithms will be built on, so the properties worth pinning are the boring ones. That joining is symmetric. That
connection carries through a third item. That joining the same pair twice changes nothing and does not hang.

The last test states the failure this step exists to show:

```zig
test "joined in a chain, the structure degenerates into a chain" {
    var buf: [64]u32 = undefined;
    const s = Sets.init(&buf);
    for (0..63) |i| s.join(@intCast(i), @intCast(i + 1));
    try testing.expectEqual(@as(usize, 1), s.groups());
    try testing.expectEqual(@as(usize, 63), s.deepest());
}
```

Sixty-four items, one group, and something sitting 63 hops down. The next step fixes that with one comparison.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/07-connected-or-not/src/sets.zig [sets.zig]
<<< @/code/projects/contests/steps/07-connected-or-not/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/disjoint-sets/01-connected-or-not) Quizzes on what you just read, a snippet
to predict, a bug to fix, and this step to build yourself.
:::
