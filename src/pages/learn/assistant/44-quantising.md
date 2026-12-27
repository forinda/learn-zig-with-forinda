---
title: "Quantising to 4 bits"
description: "Check your understanding of block scales, why sixteen levels need them, what the file actually saves, and why the damage from squashing each part adds up."
group: "Assistant"
order: 4
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 30
step: 44-quantising
competency: "I can store a model in four bits a weight and say exactly what it cost"
---

# Quantising to 4 bits

Read [the step](/ai/assistant/44-quantising) first. These questions are about the scale, the size arithmetic, and
reading two numbers that move together.

## Recall

::: quiz Why does each short block get its own scale, instead of one scale for the whole model?
- [x] Because one large weight would set the spacing for all of them, and the small weights — most of them — would all round to the same place
- [ ] Because a single f32 cannot represent the whole model's range
- [ ] Because the blocks are trained separately
- [ ] Because it makes the file smaller

Sixteen levels are few, so they have to be local. Within a block the weights are a similar size, and the levels sit
where the weights actually are.
:::

::: quiz At a block of 32, the file is 12.8× smaller, not 16×. Where does the rest go?
- [ ] To padding, since 509,888 does not divide evenly
- [x] To the scales: half a byte holds the code, and each block's f32 scale adds 4/32 of a byte per weight, so a weight costs 0.625 bytes rather than 0.5
- [ ] To the codes, which need five bits in practice
- [ ] To the file header

16× is the ceiling you approach as the block grows, and never reach. At a block of 8 the scales cost as much as the
codes, and the saving is only 8×.
:::

::: quiz Squashing the embedding costs 0.0354, the blocks 0.1981, the unembedding 0.0493. Squashing everything costs 0.2861. What does that tell you?
- [ ] That the parts interact, making the total worse than the sum
- [x] That the damage is additive — 0.2828 against 0.2861 — so there is no part you can protect to dodge the cost; what the model knows is spread across all of it
- [ ] That the embedding is the only part worth squashing
- [ ] That the measurement is unreliable

If the total had been much larger than the sum, the errors would be compounding and the order of squashing would
matter. It isn't, and it doesn't.
:::

::: quiz Per weight, the blocks are about three times as sensitive as the embedding. Why would that be?
- [x] The embedding is a lookup table, where a small shift moves one word slightly; the blocks are matrices whose products run through five layers, so a rounding error at the bottom has four more layers to grow in
- [ ] The blocks have more weights
- [ ] The embedding weights are larger, so they round better
- [ ] The blocks are trained longer

It is about what the weight feeds into, not how big it is. Depth multiplies small errors.
:::

## Predict

::: quiz The loss rises by 0.1736 at a block of 8 — the finest block measured, where the scales cost as much as the codes. What does that floor tell you?
- [ ] That the block size was still too coarse, and a block of 2 would cost nothing
- [x] That the cost is not mainly about scale spacing — four bits simply cannot hold what the model knows, so some loss is the price of sixteen levels however carefully you pitch them
- [ ] That the measurement includes the f32 scale's own rounding
- [ ] That the model was not trained long enough

A finer block buys less and less: the remaining error is the rounding to one of sixteen levels, which no amount of
scaling removes.
:::

## Fix it

This picks a block's scale:

```zig
pub fn scaleOf(values: []const f64) f32 {
    var big: f64 = 0;
    for (values) |v| big = @max(big, v);
    return @floatCast(big / most);
}
```

::: quiz Two things are wrong. What are they?
- [x] `@max(big, v)` should be `@max(big, @abs(v))`, since a block of all-negative weights would give a scale of 0 or a negative one; and a block of exact zeros divides by zero, giving every weight a NaN
- [ ] `most` should be 8, not 7
- [ ] The return should be f64
- [ ] `big` should start at the first value, not 0

The signed version silently destroys any block whose largest magnitude is negative — a scale of 0 makes every
weight in it zero. The zero block is the one a test is cheap to write for, and worth writing: a NaN in one weight
poisons every number downstream of it.
:::

## Build it

### Exercise

Build the step: `scaleOf`, `codeOf`, `valueOf`, `squash`, and the size arithmetic.

Write `pack` and `unpack` too, even though the measurement doesn't need them. A saving you have described is not a
saving you have made, and the round-trip test — an odd number of codes, so the last byte holds one — is where the
off-by-one lives.

Then measure: the loss at six block sizes, and each part of the model on its own. Check the parts add up before you
believe either number.

```sh
zig build test --summary all
zig build run -Doptimize=ReleaseFast -- levels
zig build run -Doptimize=ReleaseFast -- squash 60
zig build run -Doptimize=ReleaseFast -- parts
```

### Going further

The step squashes a trained model and measures the damage. The obvious next question is whether the model can be
told in advance that this is coming.

Two things to try:

- **Train a little after squashing.** Squash at a block of 32, then run a few hundred steps at a small rate,
  squashing again after each one. Does the loss come back toward 2.62, or is it stuck?
- **Leave the sensitive part alone.** Keep the blocks at f64 and squash only the embedding and unembedding. The
  step's numbers predict the cost (0.0847) and the size (about 1.9× smaller). Check both predictions, then say
  whether that trade is worth taking.

The second one is a prediction you can make before running anything, which makes it the better test of whether you
believed the additivity result.
