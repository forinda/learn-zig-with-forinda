---
title: "LoRA"
description: "Check your understanding of why B starts at zero, of which grids an adapter is worth fitting, and of what it means when the loss falls but the behaviour does not change."
group: "Assistant"
order: 2
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 35
step: 42-lora
competency: "I can train a small change beside frozen weights, and tell a real improvement from a falling loss"
---

# LoRA

Read [the step](/ai/assistant/42-lora) first. These questions are about the arithmetic that decides where LoRA
helps, what "frozen" actually means in the code, and the run where the loss fell and nothing happened.

## Recall

::: quiz Why does `B` start at zero rather than scattered like `A`?
- [x] So that `A·B` is zero and the model begins the tuning as exactly the model it was — a method that changes the model before it has learned anything gives results you cannot read
- [ ] Because a scattered `B` would make the slopes too large
- [ ] Because zero is faster to multiply
- [ ] Because `A` and `B` must not both be scattered or they would be identical

If both started scattered, `A·B` would be a random change bolted onto a trained model, and the first measurement
after attaching the adapters would already differ from the model you meant to tune.
:::

::: quiz A grid is 1 × 64. Why does the rule refuse to adapt it at rank 4?
- [ ] Because a 1 × 64 grid is a bias, and biases are never adapted
- [x] Because an adapter holds `rank × (rows + cols)` = 260 numbers, and the grid holds only 64 — the adapter is four times *bigger* than the thing it replaces
- [ ] Because the rank must divide both dimensions
- [ ] Because levelling rows do not take slopes

The rule is one line and it refuses them without being told anything about what they are for. That is the point of
writing it as arithmetic rather than a list.
:::

::: quiz During the backward pass, slopes land on the model's frozen weights. Why is that not a bug?
- [ ] It is a bug, and the step works around it
- [x] Because the chain from the loss to an adapter runs through those weights, so the slope has to pass through them — what makes them frozen is that the optimiser was handed the adapters and nothing else
- [ ] Because the slopes on frozen weights are always zero in practice
- [ ] Because the adapters overwrite them afterwards

Which is why the test runs a real optimiser step and then checks the weights are unchanged, rather than checking
that their slopes are zero. The slope test would fail, and the method still works.
:::

::: quiz LoRA moves 66,816 numbers against the full fine-tune's 509,888. Where does almost none of that saving come from?
- [ ] The 2048 × 64 embedding
- [x] The 64 × 8 head grids: they qualify, but a rank of 4 is half of 8, so each saves only 1.8× — and there are 120 of them
- [ ] The 64 × 256 feed-forward grids
- [ ] The 1 × 64 levelling rows

LoRA is a method for matrices much larger than its rank. This model's inner size is 64; a real one's is thousands,
and the saving is correspondingly larger.
:::

## Predict

::: quiz LoRA at 1e-4 improved the held-back loss by 5.9% and obeyed 12.4% against the base model's 8.9%, with a luck figure of 0.0125. Against the full fine-tune's 16.1% the figure is 0.0224. What do you conclude?
- [ ] That LoRA matches the full fine-tune, since both beat the base model
- [ ] That the obedience measurement is broken
- [x] That it learned to obey — one time in eighty by chance — but fell short of the full fine-tune by a gap too big to be chance either, so something about this run is holding it back
- [ ] That LoRA cannot work at any rate

Both figures matter. The first says the method works; the second says this run of it is behind. And the thing to
suspect is the rate, not the method: `B` starts at zero and 7.6× fewer numbers share the work, so the rate a full
fine-tune wants is too small. At ten times it, LoRA reaches 13.9%, and the gap to the full fine-tune can no longer
be told from chance.
:::

## Fix it

This is meant to attach the adapters to the model's weights:

```zig
pub fn leaves(lora: Lora, graph: *Graph, net: Gpt) ![]Id {
    const own = try graph.arena.alloc(Id, net.params.len);
    for (own, net.params) |*id, param| id.* = try graph.leaf(param);
    for (lora.which, lora.down, lora.up) |at, a, b| {
        const change = try graph.dot(try graph.leaf(a), try graph.leaf(b));
        own[at] = change;
    }
    return own;
}
```

::: quiz What does this build, and what would you see?
- [ ] Nothing wrong: `change` already contains the weights
- [x] It replaces each adapted grid with `A·B` instead of adding it, so the model's trained weights are thrown away — and because `B` starts at zero, the first forward pass sees zeros where its biggest matrices were
- [ ] It adds the adapter twice
- [ ] It crashes, because the shapes do not match

The shapes *do* match, which is what makes it dangerous: `A·B` is exactly the shape of `W`. The symptom is a model
that was working a moment ago and now produces nothing — and the check that catches it is the one the step opens
with, that attaching the adapters changes no number.
:::

## Build it

### Exercise

Build the step: `worthIt`, the adapters, the frozen tuning loop, and the comparison.

Write the two checks before the tuning loop, because each catches a different kind of silent failure. Attaching
the adapters must change no number — that catches the bug above, and anything else that disturbs the model before
it has learned. And a real optimiser step must leave every one of the model's weights exactly where it was — that
catches handing the wrong list to the optimiser, which would train the whole model while you believed otherwise,
and would look like unusually good results.

Then measure the behaviour and not only the loss.

```sh
zig build test --summary all
zig build run -Doptimize=ReleaseFast -- adapters 4
zig build run -Doptimize=ReleaseFast -- lift 1500 4 1e-3
zig build run -Doptimize=ReleaseFast -- obey
```

### Going further

The step measured one rank, at one rate, and the two choices are tangled: a smaller rank means fewer numbers, and
fewer numbers want a larger rate.

Pull them apart. Run rank 1, 2, 4, 8 and 16, each at 1e-4, 3e-4, 1e-3 and 3e-3, and record both the held-back loss
and the obedience. Fifteen hundred steps each is about a quarter of an hour a run, so plan which of the twenty you
actually need before you start.

Two questions worth answering from the grid. Does the best rate fall as the rank rises, and by roughly the factor
you would guess from the number of adapters? And is there a rank below which no rate recovers the full fine-tune's
behaviour — a floor on how small the change can be and still carry the instruction?

Write down what you expect for each before you run anything. Then say which of the twenty runs you could have
skipped, and how you would have known.
