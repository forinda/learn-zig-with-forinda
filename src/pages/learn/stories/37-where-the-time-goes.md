---
title: "Where the time goes"
description: "Check your understanding of measuring before optimising, of why the loss was the slow part, and of what threads can and can't give back."
group: "Stories"
order: 3
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 40
step: 37-where-the-time-goes
competency: "I can find what a program is actually waiting for, and make that faster instead of what looks slow"
---

# Where the time goes

Read [the step](/ai/stories/37-where-the-time-goes) first. These questions are about measuring before changing
anything, and about the two walls the threads ran into.

## Recall

::: quiz The backward pass does about twice the arithmetic of the forward one, and took 58 times as long. What does that tell you before you look at any code?
- [ ] That the backward pass needs more memory
- [x] That something in it isn't accounted for by the count of multiply-adds, so the count is measuring the wrong thing
- [ ] That the matrix multiply is slower backwards than forwards
- [ ] That the compiler can't optimise the backward pass

Twice the work can't take 58 times as long. The gap itself is the finding: there is work being done that nobody
counted, and the only way to learn what it is, is to measure.
:::

::: quiz Wide registers made one inner loop 3.9 times faster and the whole batch slightly slower. Why isn't that a contradiction?
- [ ] The vector instructions are slower on small arrays
- [ ] The compiler undid the change
- [x] That loop was a few per cent of the time. Making a few per cent four times faster saves a few per cent, and the rest is measurement noise
- [ ] Four doubles don't fit in a register on this machine

A change can only give back as much as the thing it changes was costing. 97% of the time was in one node that has no
matrix multiply in it at all.
:::

::: quiz Why was the loss slow at 2,048 words and not at 24?
- [ ] `@exp` is slower on large numbers
- [ ] 2,048 rows don't fit in the cache
- [x] It added up the whole row for each word of the row, so its work is the square of the vocabulary: 1,536 exps a row at 24 words, 4.2 million at 2,048
- [ ] The buffer for the shares has to be allocated

Code that is fine at one size and hopeless at another is the usual way this happens. The mistake was three steps old
and cost nothing until the vocabulary grew.
:::

::: quiz Twelve threads were slower than four. The spawning and merging was measured at 25 ms of 236. What is left?
- [x] Memory. Each helper writes its own 10.5 MB of slopes, so six of them want 63 MB against a 16 MB cache; and the twelve threads are six cores with two threads each
- [ ] The threads are fighting over the same slopes
- [ ] Zig's threads are slow to start
- [ ] The batch is too small to divide twelve ways

The merge was measured so it could be ruled out. What's left is the hardware: bandwidth first, and then the fact that
twelve logical threads are six real cores.
:::

## Predict

Here is the loop that was replaced, in the backward pass of the loss, with 64 rows and 2,048 words:

```zig
for (x.slopes[r * x.cols ..][0..x.cols], 0..) |*a, c| {
    a.* += each * (share(row, c) - @as(f64, if (c == answer) 1 else 0));
}
```

::: quiz How many times does this call `@exp` for one sentence of 64 words, and what is it for the version that works each row out once?
- [ ] 2,048 against 64
- [x] 268 million against 131 thousand: `share` adds up the whole row every time it is asked about one word
- [ ] 4.2 million against 2,048
- [ ] The same number both ways; only the order changes

64 × 2,048 × 2,048 = 268,435,456 against 64 × 2,048 = 131,072, which is 2,048 times the work. Measured, that was
16,538 ms of backward pass against 742 ms.
:::

## Fix it

Each helper keeps its own slopes, and `slopes` adds them all into one set at the end:

```zig
for (crew.helpers) |helper| {
    loss += share * try helper.result;
    for (params, helper.params) |param, own| {
        for (param.slopes, own.slopes) |*sum, *slope| {
            sum.* += share * slope.*;
        }
    }
}
```

The first batch is right. The test runs two, and the second one says:

```text
error: 'crew.test.four helpers find the same slopes as one graph' failed:
       actual 0.00758821103293255, not within absolute tolerance 0.000000000001
       of expected 0.0037941055164662785
```

::: quiz The number is exactly twice what it should be. What's missing?
- [ ] The share should be 1, not 1 / helpers
- [x] A helper's own slopes are never cleared, so the second batch adds the first batch's slopes again on top of its own
- [ ] The helpers have to be started again for each batch
- [ ] `loss` is being added twice as well

`slope.* = 0;` after the add. The main network's slopes are zeroed by the optimizer's step, but a helper's are its
own and nothing else touches them. Twice, exactly, is the clue: the same slopes counted a second time.
:::

## Build it

### Exercise

Build the step: the two inner loops with `@Vector`, the loss that works a row of shares out once, and the crew that
takes a `Job` so it can read sentences as well as pictures.

Then do the measuring in the order it was done here. Time one batch and find the slow node **before** you change
anything. Change the loss, measure again. Add the wide registers, measure again. Then the threads, from one up to as
many as your machine has, and find where they stop giving anything back. Say which wall you hit and how you know,
rather than guessing: measure the spawning and the merge on their own, so you can rule them out or in.

Tests first: four helpers find the same slopes as one graph over the whole batch, to twelve decimal places, and two
batches running one after the other give the same answer as one (which is what catches slopes left lying about).

```sh
zig build test --summary all
```

### Going further

The step claims the threads stopped because of memory, and rules out the merge by measuring it. Finish the argument
with a number. Write a small program that measures what your machine can actually move: a loop that reads and writes
a block far larger than the cache, timed, in gigabytes a second, with one thread and then with as many as you have.
Then work out what one backward pass asks for — every grid it writes, every weight's slopes, once each — and divide
by the time. If the two numbers meet, the wall is bandwidth and you have shown it. If the batch is using a small
fraction of what the machine can move, the wall is something else, and you have a new thing to find.
