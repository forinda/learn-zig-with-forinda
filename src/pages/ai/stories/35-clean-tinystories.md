---
title: "Clean TinyStories"
description: "Two million short stories, made plain and cut into pieces. The tokenizer from step 27 would take hours, so here's the trick that brings it down to a minute."
group: "Stories"
order: 1
step: 35-clean-tinystories
---

# Clean TinyStories

Your [tiny GPT](/ai/attention/34-a-tiny-gpt) writes sentences from a grammar of 24 words. Now it's going to read real stories: two million of them, written so that a three-year-old can follow.

They come from **TinyStories**, made in 2023 to find out how small a language model can be and still write something that makes sense. Before a network sees a single word, though, the data has to be looked at, made plain, and turned into numbers.

```text
19 MB, 21990 stories
bytes in a story: shortest 61, a tenth below 578, middle 774, a tenth above 1258, longest 4251
```

That's the small file, the one kept back for testing. The training file is a hundred times as large: **1.9 GB, 2,119,489 stories**, with 230 empty ones in it.

## Look before you train

Open the file first. Here's a line from it:

<play-plain />

The quotes aren't the ones on your keyboard. They're “curly”, and so are the apostrophes and the dashes. In the two million stories there are **757,846 characters that aren't plain text**, of 147 different kinds. There's even a dog 🐶 and a mortar board 🎓.

Each of those would become a piece of its own in the tokenizer, learned from a handful of examples. So swap the ones that have a plain twin, and drop the rest:

```text
cleaning: 757846 characters swapped, 14 dropped, 1514467 bytes fewer
```

After that, every byte is below 128. That alone takes the number of different words down from 42,509 to 40,898 in the small file: “don’t” and "don't" were two words before, and now they're one.

## The tokenizer is too slow

In [A tokenizer](/ai/words/27-a-tokenizer) you joined the commonest pair of neighbours, again and again. It works. But look at what it costs.

Each round reads the whole text to count the pairs, and then reads it again to join them. For 2,048 pieces that's 1,792 rounds. On this computer it manages about **2 MB a second**, so the 1.9 GB file would take **16 minutes for one encoding**, and learning the pairs in the first place would take far longer. It's unusable.

Two changes fix it, and real tokenizers use both.

**One: learn from counted words, not from the text.** Cut the text into words first, and count how often each comes up. In the whole file there are 377 million words, but only **283,372 different ones**. Now a pair inside "little" is counted once and weighted by how often "little" comes up, instead of being found 3 million times over. 2.5 million letters to work on, instead of 1.9 billion.

**Two: remember each word's pieces.** The commonest words come up again and again:

<play-common />

The 1,000 commonest words are 82% of all the words in the stories. So cut a word up once, keep the result, and look it up next time. In the small file, 40,898 words are cut up, and **3,767,217 are already known**.

Together:

| | Old way | With words and a cache |
| --- | --- | --- |
| Learn 1,792 pairs | hours | 23 s |
| Encode 1.9 GB | 16 min | 18 s |

There's a price. A word carries its space, so " the" is one piece and pairs can never reach over a space. The old way can join "g" and " " into one piece; this way can't. That costs a few per cent, and in exchange the pieces line up with words, which is what you want anyway.

## How many pieces?

More pieces mean shorter texts, but each piece is seen less often during training. Here's what the trade looks like, measured on stories the tokenizer never learned from:

<play-wider />

Doubling the vocabulary buys less and less. At 16,384 the new pieces are whole words with their punctuation, like "costume,", and a model would meet each of them only rarely. **2,048** is a good place to stand: 3.92 bytes a piece, and it fits in a `u16` with plenty of room.

That turns the training file into **492 million pieces**, which is 984 MB on disk, and the held-out file into 5 million.

## Read it back

The surest check is to turn the numbers back into text and read it:

```text
 Spot. Spot saw the shiny car and said, "Wow, Kitty, your car is so bright and clean!" Kitty smiled
and replied, "Thank you, Spot. I polish it every day."
```

That's the first story of the held-out file, decoded from its numbers. The quotes are plain now. Nothing else changed.

::: tip Try it
In the last figure, go from 1,024 pieces to 2,048 and then to 4,096. How much does a piece grow each time? And at what point do the new pieces stop being useful parts of words?
:::

## In the project

The data stays out of git. The program says how to get it:

<<< @/code/projects/ai/steps/35-clean-tinystories/src/stories.zig#clean

Learning from counted words. The `watch` is only there so the animation can show each join as it happens:

<<< @/code/projects/ai/steps/35-clean-tinystories/src/tokens.zig#learn-words

And the cache, which is the whole speed-up:

<<< @/code/projects/ai/steps/35-clean-tinystories/src/tokens.zig#cache

```sh
zig build run -Doptimize=ReleaseFast              # what's in the held-out file, in a few seconds
zig build run -Doptimize=ReleaseFast -- prepare   # the real run: train.bin, valid.bin and pieces.bin
zig build run -- clean                            # a line made plain, character by character
zig build run -Doptimize=ReleaseFast -- words     # how few words make up most of the text
zig build run -Doptimize=ReleaseFast -- pieces    # the vocabulary growing, join by join
```

The tests use hand-made examples, so they need no download. One of them states the price of working word by word:

<<< @/code/projects/ai/steps/35-clean-tinystories/src/stories.zig#test

`stories.zig` is new in this step, and `tokens.zig` and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/ai/steps/35-clean-tinystories`.

::: code-group
<<< @/code/projects/ai/steps/35-clean-tinystories/src/stories.zig [stories.zig]
<<< @/code/projects/ai/steps/35-clean-tinystories/src/tokens.zig [tokens.zig]
<<< @/code/projects/ai/steps/35-clean-tinystories/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/stories/35-clean-tinystories) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
