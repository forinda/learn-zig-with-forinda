---
title: "How far it agrees with the start"
description: "Check your understanding of the window, why the comparison count stays under 2n, and why the cycling-alphabet column counts fewer substrings than two letters."
group: "Strings"
order: 3
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 45-z-function
competency: "I can match a pattern in linear time"
---

# How far it agrees with the start

**Read first:** [How far it agrees with the start](/contests/strings/03-z-function) in Contests. This lesson
checks you understood it.

## Recall

::: quiz What is the window $[l, r)$ in the Z function?
- [ ] The part of the string already processed
- [x] The match furthest to the right found so far — `s[l..r]` equals `s[0..r-l]`, so positions inside it have a
  corresponding position at the start whose Z value is already known
- [ ] The current pattern
- [ ] The remaining suffix

Which is why this is easier to derive than the prefix function: the thing being reused is visible.
:::

::: quiz Why does `k = @min(r - i, z[i - l])` take the minimum?
- [ ] To avoid overflow
- [x] Because `z[i - l]` is only trustworthy as far as the window guarantees — past $r$ nothing is known, so a
  larger value there would be an unchecked claim
- [ ] Because `r - i` is always smaller
- [ ] To keep the loop linear

Taking `z[i - l]` without the minimum is the classic bug, and it is correct whenever the value happens to fit.
:::

::: quiz The comparison count for a string of all one letter was exactly $n - 1$. Why so low?
- [ ] Because the string is short
- [x] Because every position is inside the window and every value is read off with no comparison at all — the
  only comparisons are the ones that fail at the end
- [ ] Because the comparisons are cheap
- [ ] Because the Z values are all equal

The hardest input is the one with the *least* structure, the opposite of the scan's worst case in step 44.
:::

::: quiz Cycling 90 symbols counted **fewer** distinct substrings than two random letters. How?
- [ ] The count is wrong
- [x] Because past 90 characters the cycle repeats heavily, and repetition is what reduces the count — the
  alphabet size is not what decides it
- [ ] Because 90 symbols is too many
- [ ] Because random text has more letters

At $n = 1600$: 139,995 against 1,265,683.
:::

## Predict

::: quiz What is `z[0]`, and why is it set rather than computed?

- [x] The whole length, by convention — the string trivially agrees with itself, and computing it would make the
  loop compare $n$ characters for no information
- [ ] 0, because position 0 has no prefix before it
- [ ] 1
- [ ] It is left undefined

Some presentations use 0 instead. Either works as long as every reader of the array knows which, which is why
this one says so in the doc comment.
:::

## Fix it

::: quiz This Z function omits the sentinel when finding a pattern. What goes wrong?

```zig
@memcpy(joined[0..pattern.len], pattern);
@memcpy(joined[pattern.len..][0..text.len], text);
zFunction(joined[0 .. pattern.len + text.len], z);
```

- [ ] It crashes
- [x] A Z value can run past the join, so a match that spans the boundary between pattern and text is reported
  as a match in the text
- [ ] It finds no matches
- [ ] The Z values are all zero

Searching for `ab` in text starting `b` is enough to show it: the joined string is `abb…`, and the algorithm has
no way to know where one ended. The separator must appear in neither string, which is why the project asserts it
rather than trusting it.
:::

## Build it

```text
$ cd code/projects/contests/steps/45-z-function
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

Three cross-tests against three different independent answers: direct suffix comparison, the obvious scan, and a
hash set of every substring.

### Exercise

Write the conversion between the two arrays: given the prefix function of a string, produce its Z function, and
the reverse. Both are possible in $O(n)$, and the fact that they carry the same information is what makes it
possible. Check your conversion against both algorithms run directly, for 1,000 random strings.

Then find the input that maximises the comparison count and report how close to $2n$ you can get. Predict its
shape first — the page says the hardest input has the *least* structure, so say what that means concretely before
you search.
