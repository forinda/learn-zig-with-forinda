---
title: "A KV cache"
description: "The model read the whole story back for every new word. Keeping what it already worked out makes one word's cost stop growing — and timing it found that most of the time was somewhere else entirely."
group: "Stories"
order: 6
step: 40-a-kv-cache
---

# A KV cache

[Writing a story](/ai/stories/39-choosing-words-well) goes one piece at a time: ask the model for scores, pick a
piece, add it to the story, ask again. Each of those asks reads the whole story so far.

Look at what that means at piece 120. The model works out a label and a value for all 120 pieces — and it worked out
119 of them a moment ago, then threw them away. They cannot have changed. The weights are fixed, and a word only
ever looks back, so piece 7's label is the same whether the story is 8 pieces long or 120.

So keep them.

<play-reread />

The work for a story of n pieces goes from 1 + 2 + … + n down to n. At 120 pieces that is **7,260 rows of work
against 120**.

## Two things that know where a word stands

A row can only be kept if it means the same thing later. Two parts of this model depend on *where* a word is, and a
store has to tell both of them.

**The turn.** [Word order](/ai/attention/32-word-order) marks where a word stands by turning its question and its label,
further the later it comes. `graph.spin` turns row `r` by `r` — so a single row, handed over on its own, would be
turned as if it were the first word.

```zig
/// The same, for rows that do not start at the beginning. A cache holds words already turned by where they were,
/// so when the next word arrives on its own it still has to be turned by `from`, not by 0.
pub fn spinFrom(graph: *Graph, a: Id, from: usize) !Id {
```

**The mask.** This one cost me the afternoon. `graph.soft` is not a plain softmax — it is the thing that stops a word
seeing the future:

```zig
const seen = x.values[r * x.cols ..][0..@min(r + 1, x.cols)];
```

Row `r` sees `r + 1` columns. With a store, the question is **one row**, so `r` is 0, so it saw exactly one word: the
first. The model ran, nothing crashed, and it wrote this:

```text
Once upon a timeee the a thee theee,eeeioneeeeeee,e. a thecee,eeee ae,e the the a town a home.
```

A mask that is wrong does not look like a bug. It looks like a model that cannot write. `softFrom` fixes it the same
way `spinFrom` does — by telling the row where it sits — and both are unchanged at an offset of 0, which is a test.

## The check: the same story

A cache that makes a *different* story is not a cache, it is a different model. Same seed, same opening, told both
ways:

```text
the model at step 25000: the same seed, told both ways

  every word     the same, piece for piece
  heat 0.8       the same, piece for piece
  top-k 40       the same, piece for piece
  top-p 0.9      the same, piece for piece

every way the same: true
```

Piece for piece, every way of choosing. That is the claim from the plan, and it is the one worth checking first,
because a faster wrong answer is not worth having.

## Then I timed it, and it was 1.32× faster

That is not what 7,260 rows against 120 should look like.

The rule from [where the time goes](/ai/stories/37-where-the-time-goes) is to measure instead of guessing, so:

```text
  where the 50 pieces from the store went:
    wrapping the weights        0.2 ms
    the model itself           28.8 ms
    choosing the piece        464.7 ms
```

**Choosing the piece: 93% of the time.** The cache had done its job — the model was 29 ms of a 501 ms story — and
the thing taking the rest was code from the step before, which I never timed.

Here is what step 39 shipped:

```zig
while (seen < chances.len) : (seen += 1) {
    cut = nth(chances, seen);   // reads all 2,048 chances
    sum += cut;
    if (sum >= mass) break;
}
```

`nth` finds the kth largest by reading the whole row k times, and this calls it **once for every piece it keeps**.
Step 39 measured that top-p 0.9 keeps 44 pieces on average and 185 where the model is unsure. At 185 that is about
**35 million comparisons for one word** — to choose from a row the model produced in under a millisecond.

Step 39's own comment defended it: *"a sort of all of them for a top-k of 40 is work thrown away."* That is true for
top-k, which calls `nth` once. It is wrong for top-p, which calls it over and over, and I did not notice because I
never put a clock on it.

Putting the row in order once costs about 22 thousand comparisons. A test pins the new one against the old walk on
160 random rows, so the fix cannot quietly change which pieces survive.

| choosing 50 pieces | |
|---|---|
| step 39's walk | 464.7 ms |
| in order, once | 8.6 ms |
| | **54× faster** |

## What the cache is actually worth

With the choosing no longer in the way, the same measurement again:

```text
the model at step 25000: 50 pieces, nucleus 0.9, the same seed

  reading it all again      324.0 ms
  from the store             34.6 ms
  faster by                  9.36x

  the same story: true
  the store holds 81920 numbers, 640.0 KB
```

And where that comes from — the cost of **one more piece**, by how much story there is already:

<play-cost />

The left column grows with the story; the right one barely moves. That is the whole idea, and it is why the saving
compounds: a 50-piece story gains 9×, while one more piece at 120 gains 37×.

## What it costs

640 KB, for a model whose weights are 4 MB. Two numbers for every place, every head, every block:

```
2 × 128 places × 8 heads × 5 blocks × 8 numbers a head = 81,920 numbers
```

That is the trade, and it is the trade every language model makes. The store grows with the length of the text and
with the size of the model, and on a real one it is measured in gigabytes — which is why a long conversation costs
more to continue than a short one, and why context windows have a price.

The story also stops at 128 pieces, because that is how many places the model has. That is not a new limit: it never
saw more than 128 in training either.

## Milestone 2

Type the first line, and it writes the rest.

```text
Once upon a time in a beautiful house with lovely nectariines.
The pigs of people around and sorted some Quackers from the chest normal elephant and found a tape. She was so proud
```

That is a model trained from an empty file, in Zig: a tokenizer, an autograd engine, an optimiser, attention, and
now a cache, with no library doing the interesting part. It is also, plainly, not good. *nectariines* is not a word
and the pigs make no sense. It has 509,888 weights and it is two-fifths of the way through its training.

Both things are true, and the second one is the next stage's problem.

## In the project

One word looking back at a store instead of at a text:

<<< @/code/projects/ai/steps/40-a-kv-cache/src/cache.zig#look

What the store holds:

<<< @/code/projects/ai/steps/40-a-kv-cache/src/cache.zig#cache

Telling a story with it:

<<< @/code/projects/ai/steps/40-a-kv-cache/src/tell.zig#fast

```sh
zig build run -Doptimize=ReleaseFast -- kept    # the same story, told both ways
zig build run -Doptimize=ReleaseFast -- speed   # a whole story, timed, and where the time went
zig build run -Doptimize=ReleaseFast -- grow    # the cost of one more piece, as the story gets longer
```

`cache.zig` is new in this step, and `graph.zig`, `block.zig`, `gpt.zig`, `tell.zig`, `choose.zig` and `main.zig`
changed. The other files are the same as before. All of them are in `code/projects/ai/steps/40-a-kv-cache`.

::: code-group
<<< @/code/projects/ai/steps/40-a-kv-cache/src/cache.zig [cache.zig]
<<< @/code/projects/ai/steps/40-a-kv-cache/src/graph.zig [graph.zig]
<<< @/code/projects/ai/steps/40-a-kv-cache/src/block.zig [block.zig]
<<< @/code/projects/ai/steps/40-a-kv-cache/src/gpt.zig [gpt.zig]
<<< @/code/projects/ai/steps/40-a-kv-cache/src/tell.zig [tell.zig]
<<< @/code/projects/ai/steps/40-a-kv-cache/src/choose.zig [choose.zig]
<<< @/code/projects/ai/steps/40-a-kv-cache/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/stories/40-a-kv-cache) Quizzes on what you just read, a snippet to predict,
a bug to fix, and this step to build yourself.
:::
