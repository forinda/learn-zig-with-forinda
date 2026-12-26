---
title: "A tokenizer"
description: "Networks need numbers, not letters. Cut text into pieces that come up often, let the program find them by itself, and never meet an unknown word again."
group: "Words"
order: 1
step: 27-a-tokenizer
---

# A tokenizer

You've taught a network to see. Now it's going to read. At the end of this path, it writes stories, and this stage prepares the ground for that.

You may have started already: in the neural network project, you gave [words numbers](/projects/neural-network/08-words), found out [what kind of word](/projects/neural-network/09-a-tagger) each one is, and built [a small writer](/projects/neural-network/10-a-writer). If not, look at the first of them, at least. We go on from there.

## 24 words aren't enough

That writer knew 24 words. Each had a number, and the network a row of weights for it. Now show it the word "bicycle". It isn't in the list, so it has no number. The program has to give up.

You could write a longer list. But there's always one more word: names, typing errors, "steeperer", and what about 🚲?

Or you take the letters. In a computer, every text is a row of bytes, and there are only 256 different ones. (An ë takes two of them, and a 🚲 four.) So no text is unknown any more. But now the rows get long. This short story has 2,932 bytes. And a single letter means nothing: to know what "hill" is, the network first has to learn to spell.

So you want something in between: pieces that are as long as possible, and still work for every text.

## Join what comes up often

The idea is surprisingly simple. Start with single bytes. Then find the two neighbours that come up most often in a text, and make a new piece out of them. And again. And again.

In "hug pug hug bug", `u` and `g` stand next to each other four times. No other pair does that. So `ug` becomes a piece, with the number 256, the first one after the bytes. In the next round, `ug` counts like a letter, and can be joined with something else.

That's called **byte pair encoding**, BPE for short. Here it is with a little story:

<play-join />

First come pairs such as `e` with a space, and `he`. The sixth pair is already the word "the", with a space on both sides. After about a hundred, there are whole words. And at the end, the program has found "the little tree" and "said the old rider", since this story keeps on saying them.

Nobody told it what a word is. It only counted.

Each piece is called a **token**, and the program a **tokenizer**. All large language models have one, and most of them work like this.

## Any text will do

For a new text, join the same pairs in the same order:

<play-typing />

"The old rider" is just two tokens, since both come up in the story. "Strawberry" doesn't, so it falls apart into small pieces. But it still works! In the worst case, a piece is a single byte. Then there are more tokens, but nothing is unknown.

And it always comes back exactly as it was. Each number stands for certain bytes, so you only have to write them one after another.

One more thing you can see here. For a model, `the hill` with a space in front is **one** number, 324. It doesn't see any letters in it. That's why language models have trouble when you ask how many r's there are in a word. They'd have to have learned that by heart.

## How many pieces?

You decide when to stop:

<play-sizes />

```text
the story: 2932 bytes
   pieces   tokens   bytes per token
      256     2932              1.00
      300     1592              1.84
      400      944              3.11
      512      652              4.50
      563      550              5.33
```

At 563, it's over: no pair comes up twice any more.

Fewer tokens are good. The network has less to read, and sees further back with the same effort. But each piece needs weights of its own, and it only learns something about a piece that comes up often enough. "id the old rider" is number 440. How often will you need that?

So a larger text is better. This is "Alice in Wonderland", with 174,311 bytes:

```text
   pieces   tokens   bytes per token
      256   174311              1.00
      300   116006              1.50
      400    90951              1.92
      512    79141              2.20
     1024    58992              2.95
     2048    46274              3.77
```

The first 256 new pieces take away more than half. The next 1,536 together only take away another 32,867. Large models have between 50,000 and 200,000 pieces, and get to about four bytes for each token in English.

In other languages, it's often fewer, since these tokenizers have mostly seen English. The same sentence then costs more tokens, so more time and more money.

::: tip Try it
Type your name in the second figure. How many tokens is it? Now type it three times, one after another. Does it get better? Why not?
:::

## In the project

The whole tokenizer is a list of pairs. Learning, encoding and decoding all use it:

<<< @/code/projects/ai/steps/27-a-tokenizer/src/tokens.zig#tokenizer

`decode` calls itself. A piece is either a byte, or two pieces, and for those the same goes again.

Joining works in place, since the result is never longer than what was there before:

<<< @/code/projects/ai/steps/27-a-tokenizer/src/tokens.zig#join

And a hash map counts the pairs:

<<< @/code/projects/ai/steps/27-a-tokenizer/src/tokens.zig#commonest

A hash map has no fixed order. So if two pairs are equally common, it could be this one today and that one tomorrow. That would be bad, since a network learns with these numbers. That's why there's a rule: the smaller one wins.

```sh
zig build run                                  # the first pairs, the longest pieces, and three sentences
zig build run -- join                          # the pieces grow together
zig build run -- type                          # sentences type themselves
zig build run -- sizes                         # the story gets shorter and shorter
zig build run -- split "a hug for everyone"    # your own text
zig build run -Doptimize=ReleaseFast -- file my.txt   # learns from a file
```

You find [Alice in Wonderland](https://www.gutenberg.org/ebooks/11) and thousands of other books at Project Gutenberg, free, as text files.

The test that counts most is the one for the way back. It takes a sentence with an ë and a 🚲, and even 500 random bytes that aren't text at all:

<<< @/code/projects/ai/steps/27-a-tokenizer/src/tokens.zig#test

`tokens.zig` and `story.txt` are new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/ai/steps/27-a-tokenizer`.

::: code-group
<<< @/code/projects/ai/steps/27-a-tokenizer/src/tokens.zig [tokens.zig]
<<< @/code/projects/ai/steps/27-a-tokenizer/src/story.txt [story.txt]
<<< @/code/projects/ai/steps/27-a-tokenizer/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/words/27-a-tokenizer) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
