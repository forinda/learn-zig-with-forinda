---
title: "The training run"
description: "Check your understanding of the learning-rate schedule, of reading a training curve well enough to know when to stop, and of comparing two models whose losses are not comparable."
group: "Stories"
order: 4
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 35
step: 38-the-training-run
competency: "I can run a long training job, read its curve, and say honestly what it reached"
---

# The training run

Read [the step](/ai/stories/38-the-training-run) first. These questions are about reading a run: what the schedule
does, when more steps stop being worth it, and what it takes to compare your loss with somebody else's.

## Recall

::: quiz Why does the learning rate warm up over the first 200 steps instead of starting at the top?
- [x] Because the weights start random, and a full-sized step into random weights throws the model somewhere useless before it has learned anything worth keeping
- [ ] Because the first batches are harder than later ones
- [ ] Because the optimiser cannot compute a rate until it has 200 readings
- [ ] Because it makes the curve look smoother

The fall at the other end has a separate reason: late in a run the model is making small corrections, and a step
sized for the beginning walks straight past them.
:::

::: quiz The curve plots the mean over each block of 2,000 steps rather than single readings. Why?
- [ ] Because the program only records a loss every 2,000 steps
- [x] Because single readings swing about 0.2 either way depending on which windows that batch drew, so one reading says more about the draw than about the model
- [ ] Because the mean is always lower than the readings
- [ ] Because 30 points is the most a chart can show

Which is also why "the loss went down this step" is not evidence of anything. The swing between neighbouring steps
is larger than most of the progress in the second half of the run.
:::

::: quiz The published model reports 1.297 and this run reached 2.4823. Why is that not a loss of 1.19?
- [ ] Because one is training loss and the other is validation loss
- [x] Because the two are measured over different vocabularies — 512 pieces of 2.37 bytes against 2,048 of 3.92 — so they have to be converted to bits a character before they can be compared at all
- [ ] Because the published number is wrong
- [ ] Because nats and bits are the same unit

Converted, the target is 2.145 nats a piece and the run reached 2.4823, a real gap of 0.124 bits a character. The
comparison is still a miss — it is just a much smaller one than the raw numbers suggest.
:::

::: quiz Resuming with the optimiser state and resuming without it gave the same losses to three decimals. What does that show?
- [ ] That the optimiser state is never worth saving
- [x] That at the end of *this* run — a converged model at the bottom of its schedule — Adam's moving averages rebuild in a few steps and nothing moves far enough for the difference to show
- [ ] That the checkpoint was written incorrectly
- [ ] That Adam is not doing anything

The measurement is about one point in one run. The same test at step 5,000, with the rate still near its top, is a
different measurement — and the exercise below asks you to make it.
:::

## Predict

::: quiz The mean over steps 48,000–54,000 is 2.5115; over 54,000–60,000 it is 2.5050. The run is 0.34 nats short of its target. Roughly how many more steps would close the gap at that rate, and what should you conclude?
- [ ] About 60,000 more — one more overnight run
- [ ] About 6,000 more, since the curve is nearly flat
- [x] Of the order of 300,000 more, which is weeks — and since the curve is still flattening it would not get there anyway, so the limit is not patience
- [ ] It cannot be worked out from the numbers given

0.0065 per 6,000 steps, and 0.34 to find. The arithmetic is the point: it turns "should I train longer?" from a
feeling into a number, and the number says to change something else instead.
:::

## Fix it

This converts a loss so two vocabularies can be compared:

```zig
pub fn bitsPerCharacter(nats: f64, bytes_per_piece: f64) f64 {
    return nats / @log(2.0) / bytes_per_piece;
}

pub fn natsPerPiece(bits: f64, bytes_per_piece: f64) f64 {
    return bits / @log(2.0) * bytes_per_piece;
}
```

::: quiz One of these is wrong. Which, and what does it cost you?
- [ ] The first: it should multiply by `@log(2.0)`
- [x] The second: going back multiplies by `@log(2.0)`, so dividing gives a target about 2.08 times too large — and a target you clear by accident is worse than no target
- [ ] Both are wrong
- [ ] Neither; they are inverses

The two have to undo each other, and that is the check worth writing: convert a number out and back, and assert you
get it again. A bug here does not crash or look odd. It silently moves the goalposts.
:::

## Build it

### Exercise

Build the step: the schedule, the checkpoint, `resume`, `jolt` and `check`.

Write the conversion first, with the round-trip test. Everything else in the step is judged against the target it
produces, so a quiet error there makes ten hours of work unreadable.

Then start the run. It is long, so make stopping safe before you need it: write the checkpoint every so often, and
check that `resume` really carries on rather than starting again — step numbers that restart at 1 are the tell.

```sh
zig build test --summary all
zig build run -Doptimize=ReleaseFast -- rate
zig build run -Doptimize=ReleaseFast -- train
zig build run -Doptimize=ReleaseFast -- check
```

### Going further

The step measured what the optimiser state is worth at the *end* of a run and found it was worth almost nothing.
That is one point on a curve, and the interesting question is where it stops being true.

Checkpoint at 2,000, 10,000 and 30,000 steps as well, and run `jolt` from each. At 2,000 the rate is near its top
and the model is still moving fast; at 30,000 it is most of the way down. Plot the gap between "everything" and
"weights only" over the first dozen steps against where the checkpoint came from.

Predict the shape before you run it, and write the prediction down. Then answer the question it was really about:
if you had to stop and restart this run once a day, at which point in the schedule would dropping the optimiser
state have cost you something you could measure — and is that cost bigger or smaller than the noise between
neighbouring steps?
