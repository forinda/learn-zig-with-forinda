---
title: "Almost constant"
description: "Check your understanding of what the amortised measurement shows, why the cost per walk can be below one hop, and the difference between a flat table and a proof."
group: "Disjoint sets"
order: 4
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 10-almost-constant
competency: "I can explain why union-find is almost constant per operation"
---

# Almost constant

**Read first:** [Almost constant](/contests/disjoint-sets/04-almost-constant) in Contests. This lesson checks you
understood it.

## Recall

::: quiz `n` grew 4096-fold and the cost per walk went from 0.565 to 0.563. What would the last row have been if the
cost were logarithmic?
- [ ] About the same, since logs grow slowly
- [x] About 2.2× the first, because $\log_2 n$ went from 10 to 22
- [ ] About 4096× the first
- [ ] Impossible to say without the constant factor

That is the comparison the table is built to make, and it is the one the test asserts.
:::

::: quiz How can the average cost be *less than one hop* per walk?
- [ ] The hops are counted after rewriting
- [x] Most walks start at an item that is already a root or already points straight at one, costing zero or one hop
- [ ] Division by the number of operations rather than the number of walks
- [ ] Because three in four operations are questions

Compression leaves almost everything one hop from its root, and roots themselves cost nothing.
:::

::: quiz What does the measurement **not** establish?
- [ ] That the cost is flat across these sizes
- [ ] That the structure is fast enough to treat as constant when budgeting
- [x] That no adversarial sequence of operations behaves worse — that is what the $\alpha(n)$ theorem is for
- [ ] That compression and union by size work together

The operations are random. The theorem is what covers the sequences a setter would choose on purpose.
:::

::: quiz Why is the claim about *sequences* rather than individual operations?
- [ ] Because a single operation is too fast to time
- [x] A single `find` on a fresh structure really can cost $\log_2 n$ hops; what cannot happen is many of them in a
  row
- [ ] Because joins and finds must be counted together
- [ ] Because the first operation is always the most expensive

That is what "amortised" means, and it is why the first sweep in the previous step cost 2.0 and the rest cost 1.0.
:::

## Predict

::: quiz The run is changed so that **every** operation is a join and none is a question. What happens to the
measured hops per walk?

- [x] It is undefined: the code divides by a count of question-walks that is now zero
- [ ] It rises, because joins are more expensive than questions
- [ ] It falls to zero, because joins do not walk
- [ ] It is unchanged: `join` calls `find` internally

`walks` becomes `operations * 3 / 4 * 2` with no questions performed, so the figure divides real work by a count
that does not describe it. A measurement whose denominator stops matching its numerator is worse than no
measurement, and this is the shape that bug takes.
:::

## Fix it

::: quiz This version counts hops using `find` rather than `findCounting`, then reports the total. Why is the number
meaningless?

```zig
for (0..operations) |_| {
    const before = s.depth(a);
    _ = s.find(a);
    hops += before;
}
```

- [ ] `depth` and `find` disagree about the root
- [x] `depth` is measured before `find`, but an earlier operation in the same run may already have flattened the
  path — so this counts the structure's state, not the work this walk did
- [ ] It double-counts, since `find` also walks
- [ ] `depth` is $O(n)$ and swamps the measurement

It is subtly wrong rather than obviously wrong: the totals look plausible and drift from the truth as compression
accumulates. Counting inside the walk is the only way to count the walk.
:::

## Build it

```text
$ cd code/projects/contests/steps/10-almost-constant
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

Your figures will differ from 0.563. What should hold is the shape: flat as `n` grows by three orders of magnitude,
and well under the $\log_2 n$ the structure guarantees as a worst case.

### Exercise

Change the mix. Try one join in two, then one in ten, then one in a hundred, and watch what the cost per walk does.
Predict the direction before each run and write down why.

Then try to *break* it: construct a sequence of operations, not random ones, that makes the cost per walk as high as
you can manage. Report the best you achieve. The theorem says you cannot get far, and finding out how far is the
most direct way to believe it.

