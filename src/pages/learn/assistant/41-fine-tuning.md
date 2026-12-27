---
title: "Fine-tuning"
description: "Check your understanding of why the instruction is read but not scored, of what makes a fine-tuning result checkable, and of when a measured difference is evidence."
group: "Assistant"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 35
step: 41-fine-tuning
competency: "I can go on training a model for a new job, and measure whether it actually got better at it"
---

# Fine-tuning

Read [the step](/ai/assistant/41-fine-tuning) first. These questions are about the one thing fine-tuning changes in
the training loop, and about what it takes for "it got better" to be a claim rather than an impression.

## Recall

::: quiz Why is the instruction read but not scored?
- [ ] Because the instruction's words are not in the vocabulary
- [ ] Because reading it would let the model see the future
- [x] Because the instruction is given every time, so asking the model to predict it teaches it to invent instructions instead of answering them
- [ ] Because scoring it would make the loss too large to train on

Read and scored are different things. Every word of the instruction is read — a word in the answer has to be able to
look back at it, or the answer could not depend on what was asked. Only the scoring changes.
:::

::: quiz What makes "did it obey?" a number here rather than an opinion?
- [x] The thing asked for is a single piece, and the answer either contains that piece or it doesn't
- [ ] The answers were read and graded by hand
- [ ] The loss on held-back examples went down
- [ ] A larger model was used as a judge

The loss going down says the model fits the examples better. It does not say the model does what it is told. Those
are different claims, and only the second one is what fine-tuning was for.
:::

::: quiz A story that names both "cat" and "tree" is thrown away. Why?
- [ ] Because two things make the example too long
- [ ] Because the tokenizer can't encode two things
- [x] Because an instruction asking for one of them would have a right answer that mentions the other just as much, so the example teaches nothing about following the instruction
- [ ] Because stories with two things are rare

The example has to make the instruction matter. If the same story is an equally good answer to two different
instructions, it cannot teach the model to tell them apart.
:::

::: quiz After tuning, the loss on plain stories also went *down*. Why is that not the usual result?
- [ ] Because the learning rate was too low to change anything
- [x] Because the answers are TinyStories text, so the model isn't being pulled towards a new kind of writing — on instructions written by people, general ability usually gets worse
- [ ] Because the loss on plain stories is not measured properly
- [ ] Because fine-tuning never affects anything but the last layer

A model bought for one job normally pays for it on the others. Here the bill is near zero, and the reason is a
property of these particular examples, not of fine-tuning.
:::

## Predict

::: quiz 300 steps of tuning moved obedience from 8.9% to 12.0%, with a luck figure of 0.0316. What does that number mean, and what should you do with it?
- [ ] That the result is 3.16% better than chance
- [ ] That the result is wrong 3.16% of the time
- [x] That if the tuning changed nothing, a difference this big or bigger would turn up about once in thirty by chance — which is weak evidence, so gather more
- [ ] That the result is certain, since 0.0316 is below 0.05

Which is exactly what happened: five times the tuning took it to 15.2% with a luck figure of 0.0000. A result that
only just clears a threshold is a reason to look again, not a reason to celebrate.
:::

## Fix it

This is meant to score only the answer:

```zig
pub fn costFrom(graph: *Graph, scores: Id, answers: []const usize, from: usize) !Id {
    const x = graph.at(scores);
    const chances = try graph.arena.alloc(f64, x.values.len);
    const id = try graph.new(1, 1, .{ .cost = .{ .scores = scores, .answers = answers, .chances = chances, .from = from } });
    const scored: f64 = @floatFromInt(x.rows);
    for (answers[from..], from..) |answer, r| {
        shares(x.values[r * x.cols ..][0..x.cols], chances[r * x.cols ..][0..x.cols]);
        graph.at(id).values[0] -= @log(chances[r * x.cols + answer]) / scored;
    }
    return id;
}
```

::: quiz With 128 rows and `from = 7`, what does this report, and why is it a difficult bug to notice?
- [ ] It crashes on the first row
- [ ] It scores the instruction as well as the answer
- [x] It adds up the right 121 rows but divides by 128, so every loss is reported about 5% too low — and it still trains, because the slopes are only scaled
- [ ] It scores nothing at all

The model would still learn, slightly more slowly. What breaks is every number you compare: the before-and-after
table, the held-back loss, the decision about whether tuning helped. `x.rows - from` is the fix.
:::

## Build it

### Exercise

Build the step: `costFrom`, the examples, and the two runs.

Write `costFrom` first and test it three ways before tuning anything — the loss matches the same rows scored on
their own, it differs from scoring everything, and the unscored rows' slopes are zero. The bug above is the reason:
a loss that is quietly wrong by a constant still trains, so only a test catches it.

Then make the examples and *look at them* with `pairs` before you tune. Decoding a few, with a mark where the
scoring starts, is how you find out that your separator is wrong — one story out of 490 million pieces is a very
visible failure, and only if you look.

```sh
zig build test --summary all
zig build run -Doptimize=ReleaseFast -- pairs
zig build run -Doptimize=ReleaseFast -- tune 1500
zig build run -Doptimize=ReleaseFast -- obey
```

### Going further

The step leaves a question open: four of the eighteen things got worse, three did not move, and how many examples a
thing had does not explain it (r = +0.26 over eighteen points, which is nothing).

Find out what does. Some things worth measuring, each of which is a different guess about the cause:

- How often the thing appears in TinyStories as a whole, not just in the tuning set. A word the model already wrote
  freely may have had less room to improve — *boat* started at 14 of 50 and stayed there.
- Where in its stories the thing usually appears. A word that normally turns up in the first sentence is easier to
  produce from an instruction than one that arrives at the end.
- How many *other* pieces the word shares its spelling with — ` fish` is one piece, but *fishing* and *fishes* are
  not, and the check only counts the exact piece.

Pick one, measure it, and say whether it explains the pattern. Write down what you expect first. The honest answer
may be that eighteen things is too few to tell, which is itself worth establishing: work out how many things you
would need for a correlation of 0.26 to be distinguishable from zero, and say whether this experiment could ever
have answered the question.
