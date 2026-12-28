---
title: "LoRA"
description: "Freeze the weights and train a small change beside them. It matches a full fine-tune with 7.6 times fewer numbers — but the first attempt moved the loss without changing the behaviour at all."
group: "Assistant"
order: 2
step: 42-lora
---

# LoRA

[Fine-tuning](/ai/assistant/41-fine-tuning) moved all 509,888 weights. That is fine here, where the whole model
fits in 4 MB. It stops being fine the moment the model is big, and it stops being fine sooner than that if you want
ten tuned models rather than one: ten full copies of the weights, for ten small changes of behaviour.

LoRA is the obvious idea, done carefully. Leave the trained weights alone and learn a small change beside them.

## W + A·B

In the forward pass a weight grid `W` becomes `W + A·B`. If `W` is `rows × cols`, then `A` is `rows × rank` and `B`
is `rank × cols`, with the rank small. `W` never moves. Only `A` and `B` are trained.

```zig
pub fn leaves(lora: Lora, graph: *Graph, net: Gpt) ![]Id {
    const own = try graph.arena.alloc(Id, net.params.len);
    for (own, net.params) |*id, param| id.* = try graph.leaf(param);
    for (lora.which, lora.down, lora.up) |at, a, b| {
```

**`B` starts at zero.** So `A·B` is zero, so the model begins the tuning as exactly the model it was. That is the
property worth testing, and the test asks for equality rather than closeness:

```zig
// Not close: the same. `B` is zero, so `A·B` is zero, and adding zero changes no number.
try std.testing.expectEqualSlices(f64, plain.at(bare).values, with.at(adapted).values);
```

The run confirms it from the other end. Before its first step, `lift` prints the held-back loss as **2.4008** — the
same number step 41 started from, to four decimals. A tuning method that quietly changes the model before it has
learned anything is one whose results you cannot read.

## Which grids are worth it

An adapter holds `rank × (rows + cols)` numbers. The grid holds `rows × cols`. So an adapter is smaller only when
the grid is large in both directions, and that one line decides everything:

<play-smallchange />

```zig
pub fn worthIt(grid: Grid, rank: usize) bool {
    return rank * (grid.rows + grid.cols) < grid.rows * grid.cols;
}
```

At rank 4 that rule picks out the big matrices and refuses the rest:

| grid | numbers | adapter | saving |
|---|---|---|---|
| 2048 × 64 | 131,072 | 8,448 | 15.5× |
| 64 × 256 | 16,384 | 1,280 | 12.8× |
| 64 × 64 | 4,096 | 512 | 8.0× |
| 64 × 8 | 512 | 288 | 1.8× |
| **1 × 64** | **64** | **260** | **0.2× — no** |

The levelling rows are the honest part of that table. A `1 × 64` grid holds 64 numbers, and a rank-4 adapter for it
would hold 260. The rule refuses them without being told to.

The `64 × 8` head grids are the other honest part. They qualify, but at 1.8× they barely save anything — a rank of 4
is half of 8. LoRA is a method for matrices much larger than its rank, and this model's are small. On a real model
the inner size is thousands, not 64, and the saving is correspondingly larger.

**66,816 numbers move instead of 509,888: 7.6 times fewer.**

## Freezing is not about the slope

A slope does reach the model's weights during the backward pass, and it has to — the chain to an adapter runs
straight through them. Nothing stops it, and nothing should.

What makes the weights frozen is that the optimiser is handed the adapters and nothing else. So the test is about
the step, not the slope:

```zig
var optimizer = lora.optimizer;
optimizer.step(lora.params);
for (before, net.params) |was, param| try std.testing.expectEqualSlices(f64, was, param.values);
```

Slopes are computed, land on the weights, and are thrown away. (With six helpers they need somewhere separate to
land, or two threads write to one buffer: each helper shares the model's numbers, which nobody writes to, and gets
slopes of its own.)

## The first run worked, and still came up short

1,500 steps from the same checkpoint step 41 used, at the same rate it used:

| | held-back loss | obeyed |
|---|---|---|
| the base model | 2.4008 | 8.9% |
| LoRA, rank 4 | **2.2594** (5.9% better) | **12.4%** |

Both moved. Asked for each of the eighteen things fifty times, with the same seeds, LoRA got 12.4% against the base
model's 8.9%, and a paired test puts a difference that size at **0.0125** — about one time in eighty by chance, so
the behaviour really did change.

But it is not the full fine-tune's 16.1%, and that gap is not chance either: the same test puts it at **0.0224**.
So at this rate LoRA does the right kind of thing and not enough of it, which is a reason to look at the rate
rather than at the method.

::: tip An earlier version of this page said the opposite
It reported the loss falling while obedience stayed put, and drew the lesson that a falling loss is not evidence
that a model does what you want. That lesson is still true, and step 41 is still built around it. This run is no
longer the demonstration of it, because the examples it learns from were wrong: one in six of them asked for a
thing and showed an answer without that thing in it. Fixed, the low rate moves obedience as well. The numbers
here are from the fixed examples, and the old reading is left in rather than quietly replaced, because a page
that teaches measurement should show what happened when its own measurement changed.
:::

## The rate was still wrong

Two things make LoRA want a bigger rate than a full fine-tune. `B` starts at zero, so the adapters begin with no
say at all and have to climb out of nothing. And there are 7.6 times fewer numbers sharing the work, so each one
has to move further to make the same difference.

Ten times the rate, everything else the same:

<play-matched />

| | numbers moved | held-back loss | obeyed |
|---|---|---|---|
| the base model | — | 2.4008 | 8.9% |
| LoRA at 1e-4 | 66,816 | 2.2594 | 12.4% |
| **LoRA at 1e-3** | **66,816** | **2.2200** | **13.9%** |
| the full fine-tune | 509,888 | 2.1950 | 16.1% |

```text
if that pair were equally good, a difference this big or bigger would happen:
  LoRA against the base model        0.0007 of the time
  LoRA against the full fine-tune    0.1666 of the time
```

So LoRA, moving 7.6 times fewer numbers, **cannot be told apart from the full fine-tune**. 13.9% against 16.1% is
a gap, and a wider one than the rate below it left, but chance produces a gap that size about one time in six, so
there is no evidence the two differ. The rate is what changed that: at 1e-4 the gap to the full fine-tune was
small enough to measure, and at 1e-3 it is not.

Be careful about what that does and does not say. It is one rank, one task, one model, and 900 tries — enough to
separate both rates from the base model, not enough to call a 2.2-point gap either way. The claim is "no evidence
of a difference", which is not the same as "the same".

## What you get for it

The adapters are 66,816 numbers, about 522 KB. Ten tuned behaviours cost ten sets of those plus one copy of the
model, rather than ten copies of the model. And since the adapters fold back in — `W + A·B` is just a grid —
what you ship is an ordinary model of exactly the usual size, which is what `lift` writes to `lora.net`.

## In the project

<<< @/code/projects/ai/steps/42-lora/src/lora.zig#worth

```sh
zig build run -Doptimize=ReleaseFast -- adapters 4      # which grids, and how many numbers
zig build run -Doptimize=ReleaseFast -- lift 1500 4 1e-3  # the LoRA run, folded into lora.net
zig build run -Doptimize=ReleaseFast -- obey            # base, full fine-tune and LoRA, side by side
```

`lora.zig` is new. The other files are the same as step 41's, except `main.zig`, which gained the two modes and a
three-way `obey`.

::: code-group
<<< @/code/projects/ai/steps/42-lora/src/lora.zig [lora.zig]
<<< @/code/projects/ai/steps/42-lora/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/assistant/42-lora) Quizzes on what you just read, a snippet to predict, a
bug to fix, and this step to build yourself.
:::
