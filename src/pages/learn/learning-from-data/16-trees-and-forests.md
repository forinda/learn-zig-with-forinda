---
title: "Trees and forests"
description: "Check your understanding of good questions, trees that grow too far, and why many of them vote better than one."
group: "Learning from data"
order: 5
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 45
step: 16-trees-and-forests
competency: "I can grow a decision tree from its best questions, and say why a forest beats its trees"
---

# Trees and forests

**Read first:** [Trees and forests](/ai/learning-from-data/16-trees-and-forests) in AI from scratch. This lesson checks you understood it.

## Recall

::: quiz A group has 9 yes and 1 no. How mixed is it?
- [ ] 0.1
- [ ] 0.9
- [x] 0.18
- [ ] 0.5

2 × 0.9 × 0.1. That's how likely two draws from it are different.
:::

::: quiz A tree may ask as many questions as it likes. How good is it on the rows it learned?
- [ ] About 88%
- [x] 100%, unless two equal rows have different answers
- [ ] It depends on the rate
- [ ] That's a matter of luck

It goes on until every leaf is pure. That says nothing about other rows.
:::

::: quiz Why does each tree get its own draw of the rows?
- [ ] So that it's faster
- [ ] So that no row is left out
- [x] So that the trees make different mistakes, which cancel out in the vote
- [ ] So that each tree gets better

A single tree even gets a bit worse. But a hundred times the same tree would be no better than one.
:::

::: quiz One input is in kilometres, another in euros. What do you have to do before you grow a forest?
- [x] Nothing
- [ ] Scale both
- [ ] Leave one out
- [ ] Turn them into yes and no

It only compares each input with an edge. The unit doesn't change which rows are below it.
:::

## Predict

```zig
const a = mixed(0, 8);
const b = mixed(4, 8);
const c = mixed(8, 8);
```

::: quiz What are `a`, `b` and `c`?
- [ ] 0, 0.5 and 1
- [x] 0, 0.5 and 0
- [ ] 1, 0.5 and 0
- [ ] 0, 1 and 0

All yes is just as pure as all no. It's highest in the middle.
:::

## Fix it

Somebody finds this line unnecessary and deletes it:

```zig
if (a == b) continue; // no edge fits between two equal numbers
```

```text
error: 'tree.test.it finds the question that separates best' failed:
       expected null, found .{ .input = 0, .edge = 1, .left = 0 }
```

::: quiz Two rows, both with the value 1. What does the program promise now, and what's wrong with it?
- [ ] Nothing, 0 is the best result there is
- [x] It counts one row as below 1 and the other as above, but both are at 1. No edge can do that
- [ ] The edge should be 0
- [ ] There should be a third group

The question looks perfect, and in reality all the rows end up on one side. The other group is empty, and `grow` then divides by 0.
:::

## Build it

### Exercise

Build the step: the measure, the best question, the tree and the forest.

Then get a fair result for free. Every tree has missed some rows in its draw, about 37% of them. So for each row, let only those trees vote that have never seen it. That's called **out of bag**, and it saves you the part to choose with.

Tests first: a draw of 300 out of 300 misses between 30% and 44% of the rows. (Why 37%? A row is missed with $(1 - \frac{1}{300})^{300}$. Do you know that number?) And the result out of bag is within 5 percentage points of the one on 2000 other rows. Then use it: how many questions deep should your trees go?

If you'd like more: let each new tree correct the ones before it. Begin with the share of yes for everybody. Then grow a small tree, three questions deep, that predicts how far off you are for each row, and add a tenth of its answer. Repeat that 100 times. For this, the tree has to predict numbers, so a good question is now one that makes the variance in both groups small. That's gradient boosting. In what way is it walking downhill? And can it overfit, unlike the forest, if you take more and more trees?

```sh
zig build test --summary all
```
