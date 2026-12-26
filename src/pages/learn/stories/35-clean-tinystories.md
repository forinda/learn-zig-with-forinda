---
title: "Clean TinyStories"
description: "Check your understanding of cleaning real data, of why the simple tokenizer is too slow, and of what a word-by-word one costs."
group: "Stories"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 45
step: 35-clean-tinystories
competency: "I can take a large text apart, make it plain, and turn it into pieces fast enough to use"
---

# Clean TinyStories

**Read first:** [Clean TinyStories](/ai/stories/35-clean-tinystories) in AI from scratch. This lesson checks you understood it.

## Recall

::: quiz Why swap the curly quotes for plain ones before learning the pieces?
- [ ] They take more disk space
- [ ] A network can't read them
- [x] Otherwise “don’t” and "don't" are two different words, and rare pieces are learned for characters that mean the same thing
- [ ] They break the file format

Cleaning took the small file from 42,509 different words down to 40,898.
:::

::: quiz Learning from counted words instead of from the text gives nearly the same pieces. Why is it so much faster?
- [ ] It looks at fewer rounds
- [x] A pair inside a common word is counted once and weighted, instead of being found again at every place that word stands
- [ ] It uses several threads
- [ ] It skips rare words

2.5 million letters of different words, against 1.9 billion bytes of text.
:::

::: quiz What does the cache actually save?
- [ ] Reading the file
- [ ] Counting the pairs
- [x] Cutting up a word that has already been cut up before
- [ ] Writing the numbers

In the held-out file, 40,898 words were cut up and 3,767,217 were already known.
:::

::: quiz A vocabulary of 16,384 holds 5.00 bytes a piece, and 2,048 holds 3.92. Why not take the larger one?
- [ ] It doesn't fit in a u16
- [ ] It's slower to encode
- [x] The extra pieces are whole words with their punctuation, which a model would meet too rarely to learn well
- [ ] It makes the text longer

Each doubling buys less, and the price is paid in training.
:::

## Predict

```zig
var counts: std.StringHashMapUnmanaged(usize) = .empty;
try tokens.countWords(a, "the cat the cat", &counts);
std.debug.print("{d}\n", .{counts.count()});
```

::: quiz What does it print?
- [ ] 2
- [x] 3
- [ ] 4
- [ ] 1

A word carries its space: "the" at the start isn't " the" in the middle. So "the", " cat" and " the".
:::

## Fix it

```zig
pub fn load(io: std.Io, arena: Allocator, name: []const u8) ![]const u16 {
    const bytes = try std.Io.Dir.cwd().readFileAlloc(io, name, arena, .limited(4_000_000_000));
    return std.mem.bytesAsSlice(u16, bytes);
}
```

```text
thread 1 panic: incorrect alignment
```

::: quiz It works on some files and not on others. What's wrong?
- [ ] The limit is too small
- [ ] `u16` is the wrong type
- [x] Bytes from a file may start at any address, and a `u16` wants an even one. Read each number instead
- [ ] The file has to be opened as binary

`readInt` also says which way round the bytes go, so a file written here can be read on a computer that counts the other way.
:::

## Build it

### Exercise

Build the step: cleaning, the stories one at a time, learning from counted words, and the cache.

Then measure the price of working word by word yourself. Learn 2,048 pieces both ways from the **held-out** file, which is small enough for the slow way, and encode it with each. How many pieces does each give, and how long does each take? Then look at the ten pieces the slow way has and the fast way hasn't.

Tests first: cleaning leaves nothing above 127, whatever bytes go in. An empty story is skipped. A piece from counted words never reaches over a space. And the cache gives exactly what cutting each word up would.

If you'd like more: the cache keeps a whole word's pieces. Find out how much further you can go. Count the words of the training file in each of several threads, over its own part, and add the counts up at the end. Then do the same for the encoding, writing each part's numbers into its own place. Measure both against one thread, with 1, 2, 4 and 6 of them, and say where the gain stops and why. One warning: a word may straddle the place where you cut the file, so decide what each thread does at its two ends, and check that the result is the same as with one thread.

```sh
zig build test --summary all
```
