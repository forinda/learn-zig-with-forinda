---
title: "Word order"
description: "Check your understanding of why attention doesn't know the order of words, and of two ways to tell it."
group: "Attention"
order: 3
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 45
step: 32-word-order
competency: "I can tell a network where each word stands, with learned vectors or by turning, and say which of them works in longer texts"
---

# Word order

**Read first:** [Word order](/ai/attention/32-word-order) in AI from scratch. This lesson checks you understood it.

## Recall

::: quiz Why can't a single attention head without marks tell "dog bites man" from "man bites dog"?
- [ ] The two sentences have the same length
- [x] It adds up what the words hand over, and a sum doesn't depend on the order
- [ ] The mask hides the first word
- [ ] It hasn't learned the word "bites"

Each word gets the same share, wherever it stands, and hands over the same value.
:::

::: quiz A network has learned vectors for its places, and it only ever saw texts of 24 words. What happens at word 40?
- [ ] It uses the vector of place 24 again
- [ ] It works a bit more slowly
- [x] It gets a vector that was never trained, so it's as random as at the start
- [ ] Nothing, places are all alike

A vector only learns when it's used. No text ever reached that place.
:::

::: quiz Each place turns an arrow by 20°. The question is at place 12 and the label at place 9. How far apart are they turned?
- [ ] 20°
- [x] 60°
- [ ] 180°
- [ ] 240°

240° and 180°, so 60° between them. At places 1,012 and 1,009, it would be the same.
:::

::: quiz Why aren't the values turned as well?
- [ ] They have too many numbers
- [ ] It would take too long
- [ ] They have no slopes
- [x] Only questions and labels are compared, and it's their angle that carries the distance

A value is what's handed over. If it were turned, the same word would arrive as something different from each place.
:::

## Predict

```zig
// One pair, which turns by a quarter of a circle at each place.
// A question looks for three places back. Which distances fit just as well?
for (0..12) |distance| {
    const angle = (@as(f64, @floatFromInt(distance)) - 3) * std.math.pi / 2.0;
    if (@cos(angle) > 0.99) std.debug.print("{d} ", .{distance});
}
```

::: quiz What does it print?
- [ ] `3`
- [ ] `3 6 9`
- [x] `3 7 11`
- [ ] `1 3 5 7 9 11`

After four quarters, the arrow points in the same direction again. That's why there are several pairs with different speeds.
:::

## Fix it

```zig
/// Turns all pairs of `from`, and adds them to `to`. `way` is 1 or -1.
fn turnPairs(shape: Grid, from: []const f64, to: []f64, way: f64) void { ... }

// in backward:
.spin => |of| turnPairs(out, out.slopes, graph.at(of).slopes, 1),
```

```text
error: 'graph.test.every slope agrees with the measured one' failed:
       actual -0.3021327636397253, not within absolute tolerance 0.0000001 of expected -0.29178345656299953
```

::: quiz The network calculates the right results. Still, it learns badly. What's wrong?
- [ ] Slopes don't need to be turned at all
- [ ] The slopes have to be turned twice as far
- [x] The slopes have to be turned back, with -1
- [ ] `from` and `to` are the wrong way around

If you turn a number forward by 30°, a wish at the result has to be turned back by 30° to be a wish at the start.
:::

## Build it

### Exercise

Build the step: `spin`, the three kinds of marks, and the test with the word three places before.

Then ask for something harder: the network should say which word stood **ten** places before. Make the table again. And try other speeds: replace the 100 in `angle` by 10 and by 10,000, and look at the texts of 96 words. Which one works best here, and what happens to the slowest arrows?

Tests first: turning by 0 places changes nothing. Turning never makes an arrow longer or shorter. And turning forward and back gives the same numbers again.

If you'd like more: there's a third way, without any vectors or turning: ALiBi. Each head takes something away from its scores, and more for words that are further back. With $s$ as the strength of the head, a word that's $n$ places back loses $s \cdot n$. Build it, with four heads of different strengths, and let it take the same test. Then think of a task where this way must fail, and one where it beats turning.

```sh
zig build test --summary all
```
