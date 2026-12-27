---
title: "The training run"
description: "Ten hours, 60,000 steps, and a target the run did not reach. What the schedule does, what the curve says about stopping, and how to tell a model that is still learning from one that has finished."
group: "Stories"
order: 4
step: 38-the-training-run
---

# The training run

Everything is in place. The stories are pieces, the model is built, a step takes 215 ms instead of 16.9 seconds.
What is left is to start it and wait.

This page is about the waiting: what the schedule does, what the curve tells you, and how to know when to stop.
It is also about a number the run did not reach, which is the more useful half.

## The rate goes up, then comes down

The learning rate is how far the weights move each step. It is not one number for the whole run:

<play-climbdown />

Up for the first 200 steps, then a long fall. The warm-up is there because the weights start random, and a full-sized
step into random weights throws the model somewhere useless before it has learned anything worth keeping. The fall is
there because late in a run the model is making small corrections, and a step sized for the beginning would walk
straight past them.

```zig
pub fn rate(schedule: Schedule, at: usize) f64 {
    const warm: f64 = @floatFromInt(schedule.warm);
    if (at < schedule.warm) return schedule.top * (@as(f64, @floatFromInt(at)) + 1) / warm;
```

Both ends matter, and the shape between them matters less than people expect.

## What ten hours bought

60,000 steps, about ten hours on six threads:

<play-fallaway />

Each point is the mean over 2,000 steps, not a single reading. That is a deliberate choice: the program prints a
reading every 10 steps, and those swing about 0.2 either way depending on which windows the batch happened to draw.
A single reading tells you about the draw. The mean tells you about the model.

```text
  step 1   4.39     the first block
  step 10  2.81
  step 30  2.61
  step 60  2.50     the last block
```

Read the shape rather than the last number. Nearly all of the fall happened in the first 10,000 steps. The last
10,000 moved the mean from 2.5113 to 2.5046 — **0.007**, over an hour and a half of work.

## The target it missed

The 260K TinyStories model reports a validation loss of 1.297. The run reached **2.4823** on text it never learned
from. Those two numbers are not comparable, and the step before this one is about why:

<play-sameread />

1.297 is nats over a 512-piece vocabulary, where a piece is 2.37 bytes. Divide the cutting out and it is **0.7895
bits a character**. Our vocabulary is 2,048 pieces, 3.92 bytes each, so reading equally well means **2.145 nats a
piece**.

| | nats a piece | bits a character |
|---|---|---|
| the published model | 1.297, over 512 pieces | 0.7895 |
| **the target, over 2,048 pieces** | **2.145** | 0.7895 |
| **what this run reached** | **2.4823** | **0.9136** |

So it missed, by 0.124 bits a character — about 16% in nats. That is the honest result and it is worth sitting with
rather than explaining away.

::: warning The curve says more steps would not have fixed it
The obvious response is to train longer. The curve says no. The mean over steps 48,000–54,000 is 2.5115; over
54,000–60,000 it is 2.5050. Six thousand more steps bought 0.0065. To close a gap of 0.34 at that rate would take
something like three hundred thousand more steps, which is three weeks, and the curve is still flattening, so it
would not even get there.

The limit is not patience. It is some combination of the model's size, the data it saw, and the choices in the
schedule — and finding out which is a different experiment, not a longer run.
:::

## Stopping and starting again

A ten-hour run will be interrupted. The checkpoint holds the weights and the optimiser's own state, and `resume`
carries on from both.

A fair question is whether the optimiser state is worth keeping. `jolt` answers it by carrying on both ways from the
same checkpoint, with the same seed:

```text
step   everything   weights only
   1       2.6489         2.6489
   2       2.5981         2.5969
   7       2.4021         2.4039
  12       2.4784         2.4813
```

They are the same to three decimal places, and the differences that exist are far smaller than the swing between
neighbouring steps. **At the end of this run, the optimiser state is not worth much.** Adam's two moving averages
rebuild in a handful of steps, and at a rate that has already fallen to the floor, nothing moves far enough for the
difference to show.

Do not read that as a general rule. This is a converged model at the bottom of its schedule. Stopping at step 5,000
and dropping the optimiser state would be a different measurement, and the lesson asks you to make it.

## What it writes

```text
Once upon a time, there was a little girl named Lily. She loved to play
outside in the sun. One day, she saw a big tree with a swing on it.
```

That is a model at 2.4823 nats. The sentences are grammatical, the story holds its subject for a few lines, and it
has no idea what it is talking about. Both halves of that are what 509,888 weights buy.

## In the project

```sh
zig build run -Doptimize=ReleaseFast -- rate    # the schedule, drawn
zig build run -Doptimize=ReleaseFast -- train   # ten hours
zig build run -Doptimize=ReleaseFast -- resume  # carry on from run.net
zig build run -Doptimize=ReleaseFast -- jolt    # what the optimiser state is worth
zig build run -Doptimize=ReleaseFast -- check   # the loss on held-out text, both ways
```

`main.zig` gained the run's modes, and `run.zig` the schedule, the checkpoint and the conversion between
vocabularies. All of it is in `code/projects/ai/steps/38-the-training-run`.

::: code-group
<<< @/code/projects/ai/steps/38-the-training-run/src/run.zig [run.zig]
<<< @/code/projects/ai/steps/38-the-training-run/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/stories/38-the-training-run) Quizzes on what you just read, a snippet to
predict, a bug to fix, and this step to build yourself.
:::
