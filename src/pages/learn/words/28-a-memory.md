---
title: "A memory"
description: "Check your understanding of a network that keeps what matters in a few numbers, uses the same weights for each word, and learns through time."
group: "Words"
order: 2
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 50
step: 28-a-memory
competency: "I can build a network that reads a text of any length into a memory, and send slopes back through time"
---

# A memory

**Read first:** [A memory](/ai/words/28-a-memory) in AI from scratch. This lesson checks you understood it.

## Recall

::: quiz A recurrent network with 480 weights reads a sentence of 10 words. How many weights does it need for one of 1,000 words?
- [x] 480
- [ ] 4,800
- [ ] 48,000
- [ ] 480,000

It uses the same weights for every word. Only the graph for learning gets longer.
:::

::: quiz What does the network still have of the first word when it reads the seventh?
- [ ] The word itself
- [ ] Nothing
- [x] Only what it left behind in the memory
- [ ] The slope of the first word

If the memory doesn't keep something, it's gone. There's no way to look it up.
:::

::: quiz Why does the same row of weights get several slopes in one pass backwards?
- [ ] There are several texts in a batch
- [x] It was used once for each word, and each use has a share in the loss
- [ ] The graph makes copies of it
- [ ] Adam needs two

They're all added up. That's the rule for every number that's used more than once.
:::

::: quiz A network adds up a row of numbers for each word and has no memory otherwise. What can't it tell apart?
- [ ] "the rider" and "the road"
- [x] "the rider sees the team" and "the team sees the rider"
- [ ] "the rider" and "the rider the rider"
- [ ] Nothing, a sum is enough

A sum doesn't depend on the order. In a recurrent network it does, since each word meets a memory that has already changed.
:::

## Predict

```zig
// A memory of one number. The weight of the word is 1, U is -1, and there's no bias.
var h: f64 = 0;
for ([_]f64{ 2, 0, 0 }) |x| h = std.math.tanh(x - h);
```

::: quiz Which signs does `h` have, one after another?
- [ ] +, +, +
- [x] +, −, +
- [ ] +, 0, 0
- [ ] +, −, −

0.96, then tanh(−0.96) = −0.75, then tanh(0.75) = 0.63. With a negative weight, the memory flips over each time, and still keeps a trace of the 2.
:::

## Fix it

```zig
/// Reads one word, and says what could come next.
pub fn read(reader: *Reader, word: u8, chances: []f64) void {
    // ... reader.next = tanh(word W + reader.memory U + b)
    // ... chances = softmax of the scores from reader.memory
}
```

```text
error: 'memory.test.the reader gives the same chances as the graph' failed:
       actual 0.25, not within absolute tolerance 0.000000000001 of expected 0.2097294421635724
```

::: quiz All four words have a chance of exactly 0.25, whatever it reads. What's missing between the two lines?
- [ ] A bias
- [ ] The softmax
- [x] `std.mem.swap([]f64, &reader.memory, &reader.next)`: the new memory never takes the place of the old one
- [ ] `@memset(reader.memory, 0)`

The memory stays empty. In this test, the biases of the scores are 0 at the start, so all words get the same score.
:::

## Build it

### Exercise

Build the step: the recurrent network with its loss through time, and the reader that writes.

Then test its memory. Take 200 pairs of long sentences that are the same, except that one has its adjective at the start and the other one near the end. For how many pairs does the network get both right, at the place where an adjective comes or doesn't come? Do that for memories of 2, 4, 8 and 16 numbers.

Tests first: with $U = 0$, the first word makes no difference to the last guess. The reader and the graph agree. And a text of a single word and its follower gives the same slopes as a normal network with one layer. Then make the table. How many numbers does it need for this grammar?

If you'd like more: let it read your story from the last step, with the tokens from your tokenizer as its words. The grammar is gone now, so there's no best loss to compare with. Keep the last tenth of the story for testing. What does it write? And how soon does the loss for that last tenth begin to rise?

```sh
zig build test --summary all
```
