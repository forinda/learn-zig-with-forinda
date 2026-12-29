---
title: "Reading input"
description: "Check your understanding of reading input in bulk, parsing without an allocator, and what the measured difference against the standard library actually was."
group: "Problems and budgets"
order: 3
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 03-reading-input
competency: "I can read large input quickly in Zig"
---

# Reading input

**Read first:** [Reading input](/contests/budgets/03-reading-input) in Contests. This lesson checks you understood it.

## Recall

::: quiz Where does the time actually go when reading a million numbers slowly?
- [ ] Converting digits to integers
- [x] Asking the operating system for the next few bytes, over and over
- [ ] Allocating the result array
- [ ] Skipping whitespace between numbers

One read into one buffer removes it. Parsing from memory afterwards is comparatively cheap.
:::

::: quiz The hand-written scanner beat `tokenizeAny` + `parseInt` by 1.33×. What follows from that?
- [ ] Always hand-roll the parser; 33% is a third of the time limit
- [ ] Never hand-roll the parser; the standard library is always faster
- [x] Reading input is a fixed cost worth measuring once, as long as you read in bulk
- [ ] The measurement was too noisy to conclude anything

Both read a million numbers in about ten milliseconds. The version that actually loses is the one not timed: a
character at a time, straight from the file.
:::

::: quiz Why are `text` and `values` declared at file scope rather than allocated in the function?
- [ ] Zig cannot allocate arrays that large
- [ ] File-scope variables are faster to index
- [x] A loop that allocates measures the allocator too, and the constraints already fixed the maximum size
- [ ] It makes the buffers available to the tests

If the problem says `n ≤ 1000000`, nothing is gained by asking for that memory at run time.
:::

::: quiz Why does the program check both parsers return the same numbers before timing them?
- [x] Timing two things that disagree compares a parser with a bug
- [ ] To warm the cache before the first measurement
- [ ] Because `parseInt` can fail and the scanner cannot
- [ ] To make sure the input was generated correctly

A fast wrong answer is not a result.
:::

## Predict

::: quiz The scanner reads `"7 -"`. What does the second `next()` return?

```zig
if (digits == 0) return null;
return if (negative) -value else value;
```

- [ ] `0`
- [x] `null`, because a lone minus sign has no digits after it
- [ ] `-0`
- [ ] It loops forever

Without the digit count it would return 0, turning a malformed line into a plausible value. That is the bug the
check exists to prevent.
:::

## Fix it

::: quiz This `skipGaps` is meant to step over spaces and newlines. What breaks?

```zig
fn skipGaps(self: *Scanner) void {
    while (self.pos < self.bytes.len and self.bytes[self.pos] == ' ') self.pos += 1;
}
```

- [ ] Nothing: numbers are separated by spaces
- [x] It stops at the first newline, so `next` sees `'\n'`, reads no digits and returns null early
- [ ] It runs past the end of the slice
- [ ] It skips digits as well as spaces

Input is lines, not one long space-separated row. Testing only `"1 2 3"` would miss this; the step's test uses
spaces, tabs, newlines and carriage returns in one string for exactly that reason.
:::

## Build it

```text
$ cd code/projects/contests/steps/03-reading-input
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

The tests cover the separators, the ends of the input, negatives, a lone minus sign, and agreement with
`std.fmt.parseInt` on the same text.

### Exercise

Add a `nextUnsigned` that returns `?u64` and rejects a leading `-` rather than negating. Write the test first:
`"5 -5"` should give `5`, then `null`.

Then measure the thing the page says loses badly. Replace the bulk read with a loop that takes one byte at a time
from the file, and time a thousand numbers — not a million, or you will be waiting. Work out from that what a
million would have cost.
