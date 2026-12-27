---
title: "Where the time goes"
description: "A training batch took 17 seconds. Measuring it found that almost all of that was one line in the loss, not the matrix multiplies everyone blames. Then wide registers, then threads."
group: "Stories"
order: 3
step: 37-where-the-time-goes
---

# Where the time goes

Stage 8 is going to train a real model on [TinyStories](/ai/stories/35-clean-tinystories). Before that, the training
has to be fast enough to finish. So: how long does one batch take, and where does the time go?

The model is a little larger than the one the next step trains: **2,048 pieces, 128 numbers a word, four blocks,
1,313,920 weights**. A batch is 12 pieces of writing of 64 words each. Counted from the shapes of its matrices, that
batch asks for **1,057 million multiply-adds**.

A first run, in one thread:

```text
forward 286 ms, backward 16538 ms, step 39 ms
```

Seventeen seconds a batch. A thousand batches would take five hours, and a thousand batches is nothing. But look at
the shape of it: the backward pass does about twice the arithmetic of the forward one, and it took **58 times as
long**.

That gap is the whole step. Twice the work can't take 58 times as long, so the backward pass must be doing something
the count doesn't know about.

## Guessing wrong

The obvious suspect is the matrix multiply. It's the thing that does the arithmetic, it's the thing every article
about fast neural networks is about, and this one is a plain triple loop.

So I made it four times faster first, before measuring. A register on this machine holds four doubles, and
`@Vector(4, f64)` adds four at a time:

<<< @/code/projects/ai/steps/37-where-the-time-goes/src/kernels.zig#axpy

On its own, that loop really is 3.9 times faster. Here is what it did to the batch:

```text
            forward  backward   step   batch
plain loops     286     16538     39   16862
wide loops      178     17149     42   17369
```

The forward pass got 1.6 times faster. The batch got **slower**, by a hair, which is measurement noise either way. The
work I sped up by four was not the work the clock was waiting for.

## Measuring instead

Timing the backward pass node by node says it plainly: of 1,990 nodes, **one** of them was 97% of the time. Not a
matrix multiply. The loss.

<<< @/code/projects/ai/steps/37-where-the-time-goes/src/graph.zig#share

`share(row, which)` gives one word's share of a row. To do that it has to add up the whole row, every time. The
backward pass of the loss needs every word's share, so it asked for them one at a time:

```zig
for (x.slopes[r * x.cols ..][0..x.cols], 0..) |*a, c| {
    a.* += each * (share(row, c) - @as(f64, if (c == answer) 1 else 0));
}
```

64 rows, 2,048 words a row, and the whole row added up again for each of them: **268 million `@exp` calls** for one
sentence, where 131 thousand would do.

<play-overdone />

This code is three steps old and was never slow before, because it was never asked about more than 24 words. The
work is the square of the vocabulary, so at 24 words it is 1,536 exps a row and nobody notices; at 2,048 it is four
million.

## Working the row out once

<<< @/code/projects/ai/steps/37-where-the-time-goes/src/graph.zig#shares

The forward pass now writes the whole row of shares into a buffer, and the backward pass reads them back. The slope
of cross-entropy is then just the share, with one taken off the right word:

<<< @/code/projects/ai/steps/37-where-the-time-goes/src/graph.zig#cost-back

The whole table, with both choices in turn. Every number is the program's, on an AMD Ryzen 5 5600G:

```text
one batch, in one thread, in milliseconds

softmax  inner loops  forward  backward   step   batch
per word        plain      286     16538     39   16862
per word         wide      178     17149     42   17369
   once        plain      276       742     43    1061
   once         wide      179       288     46     514
```

Sixteen seconds became one. Wide registers, worth nothing in the first two rows, are now worth **2.1 times** in the
last two, because what's left is the matrix multiplies they speed up. That ordering is not a coincidence: a trick that
makes the second-slowest thing faster does nothing at all until the slowest thing is dealt with.

<play-lanes />

## Threads

Twelve pieces of writing, and six cores to read them with. Each helper takes its share, builds its own graph, and
keeps its own set of slopes so no two threads write to the same number. At the end the sets are added together.

The [crew from step 25](/ai/images/25-photos) already did this for pictures. It now takes a `Job`, so
the same threads can read sentences:

<<< @/code/projects/ai/steps/37-where-the-time-goes/src/crew.zig#crew

A test says the threads change nothing but the time: four helpers find the same slopes, to twelve decimal places, as
one graph over the whole batch.

```text
threads   batch   speed-up   per thread   spawning and adding up alone
      1     532       1.00          100%                           2.8 ms
      2     345       1.54           77%                           7.9 ms
      3     244       2.18           73%                           7.3 ms
      4     215       2.47           62%                          10.6 ms
      6     221       2.41           40%                          14.2 ms
     12     236       2.25           19%                          25.4 ms
```

<play-helpers />

Two threads give 1.54 times, not 2. Four give 2.47, and then it stops: six is no better than four, and twelve is
worse than six.

The last column rules out the obvious answer. Starting the threads and adding the twelve sets of slopes together
costs 25 ms of the 236, about a tenth, so the merge is not what's eating the gain.

What's left is memory. Each helper keeps its own 1,313,920 slopes, which is 10.5 MB, and writes to all of them. Six
helpers want 63 MB of it against a 16 MB cache, so the threads spend their time waiting for the same memory, not
computing. And this machine's twelve threads are six cores with two threads each: past six, threads share a core's
arithmetic, and there was nothing left over to share.

## Why a GPU is the next thing, and not this step

Put the whole run together: 16,862 ms a batch at the start, 215 ms now, **78 times faster**, and none of that is a
cleverer model or a worse answer. The slopes are the same slopes.

A GPU would be the next step up, and for exactly the reason the threads stopped: it isn't that it has more
arithmetic, it's that it has ten to twenty times the memory bandwidth to feed it. That's the wall we just hit.

It isn't in this step, and the reason is honest: Zig 0.17 can compile for SPIR-V and PTX, but there's no GPU runtime
in its standard library, so running a kernel means binding Vulkan or CUDA, and this course adds no dependencies. The
step that would teach is the one this one just did: find the slowest thing, then make it faster.

::: tip Try it
In the first figure, drag the vocabulary down to 24, the size of the sentences in step 29. The two lines nearly meet,
which is why nothing was wrong then. Then in the last figure, look at where the measurements leave the straight line:
it is already below it at two threads, before any of the reasons above have had a chance to bite.
:::

## In the project

The two inner loops, written so the machine does four numbers at once:

<<< @/code/projects/ai/steps/37-where-the-time-goes/src/kernels.zig#inner

The crew that gives each helper its own slopes:

<<< @/code/projects/ai/steps/37-where-the-time-goes/src/speed.zig#work

Timing one batch, in three parts:

<<< @/code/projects/ai/steps/37-where-the-time-goes/src/speed.zig#time

```sh
zig build run -Doptimize=ReleaseFast             # the whole table, in about a minute and a half
zig build run -Doptimize=ReleaseFast -- time     # the batch shrinking as each change goes in
zig build run -- wide                            # one number at a time against four
zig build run -Doptimize=ReleaseFast -- threads  # helpers taking a share each, and the clock
```

`kernels.zig` and `speed.zig` are new in this step, and `graph.zig`, `crew.zig` and `main.zig` changed. The other
files are the same as before. All of them are in `code/projects/ai/steps/37-where-the-time-goes`.

::: code-group
<<< @/code/projects/ai/steps/37-where-the-time-goes/src/kernels.zig [kernels.zig]
<<< @/code/projects/ai/steps/37-where-the-time-goes/src/speed.zig [speed.zig]
<<< @/code/projects/ai/steps/37-where-the-time-goes/src/graph.zig [graph.zig]
<<< @/code/projects/ai/steps/37-where-the-time-goes/src/crew.zig [crew.zig]
<<< @/code/projects/ai/steps/37-where-the-time-goes/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/stories/37-where-the-time-goes) Quizzes on what you just read, a snippet to
predict, a bug to fix, and this step to build yourself.
:::
