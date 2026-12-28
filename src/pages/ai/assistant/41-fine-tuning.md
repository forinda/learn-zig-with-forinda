---
title: "Fine-tuning"
description: "The model writes stories but does not do what it is told. Training on instructions and answers, scoring only the answer, makes it obey more often — and the measurement says if that is luck."
group: "Assistant"
order: 1
step: 41-fine-tuning
---

# Fine-tuning

The model from stage 8 writes stories. Start it with anything and it writes a
story, because stories are all it ever saw.

So ask it for something:

```text
Tell me about a fish.

Once upon a time there was a little girl named Lily. She loved to play outside
with her friends...
```

It is not ignoring the instruction. It has no idea an instruction is a thing. To it, *"Tell me about a fish."* is
simply some words, and what usually follows words is more words.

**Fine-tuning is the same training loop on different text.** Each example is an instruction and its answer, read as
one piece of text, and the weights move the same way they did in stage 8. There is exactly one new idea.

## Score only the answer

The instruction is *given*. The model does not have to produce it — it will be handed one every time. Asking it to
predict the instruction teaches it to invent instructions, which is not the job.

So the instruction's words are read and not scored:

<play-scored />

Read is not the same as scored. Every word of the instruction is still read, and a word in the answer can look back
at all of them — that is the whole point, since the answer has to depend on what was asked. What changes is which
words count towards the loss, and so which ones send a slope back through the model.

```zig
/// The same, scoring only the rows from `from` on.
pub fn costFrom(graph: *Graph, scores: Id, answers: []const usize, from: usize) !Id {
```

Three things have to be true, and the test checks all three: the loss equals the loss on those rows worked out on
their own, it is **not** the same as scoring everything, and the slopes on the unscored rows are exactly zero.

## Examples you can check

The examples are made out of TinyStories itself. Each one asks for a story about a thing, and the answer is a real
story that contains that thing:

```text
  Tell me about a fish. | One day, a little fish named Fin was swimming near the shore.
  Tell me about a tree. | Once upon a time, in a land full of trees, there was a little cherry tree.
```

That is a deliberate choice, and the reason is the check. Afterwards, asking for each thing and counting how often
it appears is a **number**, not an opinion about whether the answers feel better.

Two details make the number mean something. Every thing is a single piece with the space in front of it — ` fish`
is piece 1142 — so "did it say it?" is an exact search, not a guess about word endings. And a story naming two of
the eighteen things is thrown away: an instruction asking for one of them would have a right answer that mentions
the other just as much.

14,413 examples from 60,000 stories, with a tenth held back.

::: tip The separator took a try to find
Encoding `<|endoftext|>` with the tokenizer gives three pieces: 60, 383, 385. Splitting 490 million pieces on those
three found **one story**. The tokenizer had learned the whole of `"\n<|endoftext|>"` as a single piece, number 387,
because it appears two million times. Encoding a string fresh does not always give the pieces that are in the file.
:::

## What tuning did

Two runs, both from the same step-25,000 checkpoint, at a tenth of the training rate — the model already knows the
language, and this is a nudge, not a new start.

| | held-back instructions | plain stories |
|---|---|---|
| before | 2.4008 | 2.6260 |
| 300 steps | 2.2349 | 2.5977 |
| 1,500 steps | **2.1950** | **2.5866** |

Both got better. That is worth stopping on, because it is not what fine-tuning usually does — normally a model
bought for one job pays for it on the others. It does not happen here, and the reason is that the answers are
TinyStories text. The model is not being pulled towards a new kind of writing, only towards starting from a given
line. On a real instruction set, written by people, the second column would go the other way.

## The check: does it obey?

Ask for each of the eighteen things fifty times, with **the same seeds for both models**, and count how often the
story contains what was asked for.

<play-obey />

```text
  all        8.9%   16.1%   of 900 tries each

  if the tuning changed nothing, a difference this big or bigger happens 0.0000 of the time
  so it is not luck
```

Because the two runs are paired — same instruction, same seed — the difference can be tested the way [tests and confidence](/ai/statistics/11-tests-and-confidence) does it: if the tuning changed nothing, each trial could
just as easily have gone the other way.

The first run I did was 300 steps, and it was not as clear:

| | obeyed | could it be luck? |
|---|---|---|
| 300 steps | 12.1% | 0.0253 |
| 1,500 steps | 16.1% | 0.0000 |

At 300 steps the program printed *"probably real, but this is not a lot of evidence"* — and it was right to. A 3-point
difference on 900 tries is the sort of thing that turns up by chance about once in forty. Five times the tuning
made it a result instead of a hint.

## Being honest about 16.1%

The model obeys about **one time in six**. That is nearly twice as often as before, and it is still mostly not
obeying.

Three of the eighteen things got *worse*, and three did not move at all. *apple* went 0 to 1; *fish* went 5 to 19.
The obvious explanation is how many examples each one had, so that is worth checking rather than assuming. Across
the eighteen, the relationship between examples and improvement is **r = +0.44**, which on eighteen points gives
$p = 0.07$: short of the usual line, so still not something to claim, but not nothing either. *car* had 658
examples and gained 8. *fish* had 204 and gained 14. *duck* had 91 and lost one.

So: the tuning worked, the amount is measured, and **why it worked for some words and not others is not something
this page can tell you.** That is the honest position, and it is the stretch exercise at the end of the lesson.

The plan for this stage says it plainly: from here on, a model this small is the wrong tool for an assistant. 509,888
weights can learn that a given word should come back in the answer, roughly, one time in six. What it cannot do is
be useful. The next steps are about the techniques; the size is a separate problem, and no amount of tuning fixes it.

## In the project

Scoring only the answer:

<<< @/code/projects/ai/steps/41-fine-tuning/src/instruct.zig#tune

Making the examples:

<<< @/code/projects/ai/steps/41-fine-tuning/src/instruct.zig#pairs

```sh
zig build run -Doptimize=ReleaseFast -- pairs      # what the examples look like
zig build run -Doptimize=ReleaseFast -- tune 1500  # the tuning run, written to tuned.net
zig build run -Doptimize=ReleaseFast -- obey       # does it do what it was told, and could that be luck
```

`instruct.zig` is new in this step, and `graph.zig` and `main.zig` changed. The other files are the same as before.
All of them are in `code/projects/ai/steps/41-fine-tuning`.

::: code-group
<<< @/code/projects/ai/steps/41-fine-tuning/src/instruct.zig [instruct.zig]
<<< @/code/projects/ai/steps/41-fine-tuning/src/graph.zig [graph.zig]
<<< @/code/projects/ai/steps/41-fine-tuning/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/assistant/41-fine-tuning) Quizzes on what you just read, a snippet to
predict, a bug to fix, and this step to build yourself.
:::
