---
title: "Reading input"
description: "Reading a million numbers from a block of bytes with no allocator and no format string, and measuring how much that actually saves against the standard library."
group: "Problems and budgets"
order: 3
step: 03-reading-input
level: "standard"
---

# Reading input

A correct algorithm can still lose on the clock before it does any work. A million numbers read one character at a
time, each through a formatting layer, costs more than many of the algorithms in this section.

This step reads a million numbers out of one block of bytes, with no allocator in the loop and no format string, and
then measures whether that was worth doing.

## Read it all at once

The expensive part of reading input is rarely the parsing. It is asking the operating system for the next few bytes,
over and over. One read into one buffer, then parse from memory, removes that entirely.

A contest input is small enough to hold: a million numbers of up to seven digits is about 8 MB. Both parsers below
are given the same block of bytes already in memory, so the comparison is about parsing alone.

## Parsing by hand

Skip anything that is not part of a number, then read digits while they last:

<<< @/code/projects/contests/steps/03-reading-input/src/scan.zig#next

Two details earn their place.

**The digit count.** Without it a lone `-` reads as zero, so a malformed line becomes a plausible value instead of a
visible failure. A test pins this, because it is the kind of bug that never shows up on the examples.

**Wrapping arithmetic.** `*%` and `+%` are deliberate: a number too large for an `i64` is a broken input, and this
is not the place to find that out. The comment says so, which matters — elsewhere in this track wrapping would be a
bug, and the next page is about exactly that kind of mistake.

## Does it help?

The honest answer is: less than folklore suggests.

```text
$ zig build run -Doptimize=ReleaseFast
1000000 numbers, 7389423 bytes of input

scanner read 1000000, parseInt read 1000000, first number -145998 both ways: yes

scanner             8.82 ms
tokenize+parseInt  11.70 ms

ratio 1.33x
```

**1.33×**, not 10×. Zig's `parseInt` is good, and `tokenizeAny` does not allocate either. Both read a million
numbers in about ten milliseconds, which is a twentieth of a typical limit.

So the useful conclusion is not "always hand-roll a parser". It is that reading input is a fixed cost you can
measure once and then stop thinking about — as long as you read in bulk. The version that loses badly is the one
not timed here: a character at a time, straight from the file.

Both parsers are checked against each other before being timed, and a test asserts they return the same numbers.
Timing two things that disagree compares a parser with a bug.

## In the project

<<< @/code/projects/contests/steps/03-reading-input/src/main.zig#hand

<<< @/code/projects/contests/steps/03-reading-input/src/main.zig#stdlib

The buffers are static, declared once at file scope rather than allocated per call. A hot loop that allocates is
measuring the allocator as much as the parsing — and in a contest there is no reason to ask for memory whose
maximum size the constraints already told you.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/03-reading-input/src/scan.zig [scan.zig]
<<< @/code/projects/contests/steps/03-reading-input/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/budgets/03-reading-input) Quizzes on what you just read, a snippet to
predict, a bug to fix, and this step to build yourself.
:::
