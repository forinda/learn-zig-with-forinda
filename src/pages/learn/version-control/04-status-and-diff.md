---
title: "Status and diff"
description: "Check your understanding of comparing sorted lists, Myers' shortest edit script, and unified diff hunks."
group: "Version control"
order: 4
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 04-status-diff
competency: "I can read and write a real tool's file formats"
---

# Status and diff

**Read first:** [Status and diff](/projects/version-control/04-status-and-diff) in Projects. This lesson checks you understood it.

## Recall

::: quiz How does compare find what changed?
- [ ] For each old file, it searches the new list
- [x] Both lists sorted by path, then walked side by side like a merge: each list read once
- [ ] It compares file sizes
- [ ] It hashes the two trees and compares the ids

One pass, as merging two sorted lists.
:::

::: quiz Why Myers' algorithm instead of Part 5's edit-distance table?
- [ ] It finds a different answer
- [x] It takes time proportional to the length times the number of edits, small when files are mostly alike; the table is length times length
- [ ] It uses no memory
- [ ] git requires it

Most diffs are of files that changed a little.
:::

::: quiz Why does a hunk header end with "line 14"?
- [ ] It's the file's 14th line, changed
- [x] git adds the nearest line above that starts with a letter, guessing it's the function the change is in
- [ ] It's the line count
- [ ] It's a comment from the author

A guess made for C, kept for every file.
:::

## Predict

A file of 20 lines; lines 3 and 11 change.

::: quiz How many hunks does zit diff show?
- [ ] One: the changes are close
- [x] Two: 7 unchanged lines (4 to 10) lie between them, more than the 3 + 3 lines of context can join
- [ ] Three
- [ ] Twenty

With lines 3 and 10 (6 unchanged between) it's one hunk. git agrees on both.
:::

## Fix it

```zig
const edits = myers(gpa, a.lines, b.lines);
defer gpa.free(edits);
```

```text
src/diff.zig:96:21: error: error union type '@typeInfo(@typeInfo(@TypeOf(diff.myers)).@"fn".return_type.?).error_union.error_set![]diff.Edit' does not support field access
src/diff.zig:96:21: note: consider using 'try', 'catch', or 'if'
```

::: quiz What's missing?
- [ ] edits should be var
- [x] `try`: myers allocates, so it can run out of memory, and its result is an error union until unwrapped
- [ ] free takes a pointer
- [ ] a.lines should be a slice

The error appears where the result is first used as a slice.
:::

## Build it

### Exercise

`zit diff --stat`: one line a file, its path, the number of lines changed, and a bar of `+` and `-`, as git's own
option prints. Tests first, against `git diff --stat`'s output for the same changes.

```sh
zig build test --summary all
```
