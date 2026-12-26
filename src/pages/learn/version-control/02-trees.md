---
title: "Trees"
description: "Check your understanding of tree objects, git's sort order, and the Merkle tree."
group: "Version control"
order: 2
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 02-trees
competency: "I can store data so that its name proves its contents"
---

# Trees

**Read first:** [Trees](/projects/version-control/02-trees) in Projects. This lesson checks you understood it.

## Recall

::: quiz Where is a file's name kept?
- [ ] In its blob
- [x] In the tree of the folder it's in, beside its mode and its blob's id
- [ ] In the commit
- [ ] In .git/names

A blob is contents only; the same contents under two names is one blob.
:::

::: quiz Why must a tree's entries always be in the same order?
- [ ] To make ls-tree look tidy
- [x] The same folder must give the same bytes, or it would get a different id each time
- [ ] git reads them with binary search
- [ ] Folders must come first

Sorting is part of the format.
:::

::: quiz One line changes in src/main.zig. Which ids change?
- [ ] Only main.zig's blob
- [x] main.zig's blob, src's tree, and the top tree: everything on the path up; the rest keep their ids
- [ ] Every id in the project
- [ ] None until a commit

That's the Merkle tree: one id stands for everything below it.
:::

## Predict

A folder holds a file `src.txt` and a folder `src`.

::: quiz In which order are they in the tree?
- [x] src.txt, then src
- [ ] src, then src.txt
- [ ] Either: git doesn't sort
- [ ] Folders always first

The folder sorts as "src/"; "." (46) comes before "/" (47).
:::

## Fix it

```zig
try out.writer.print("{s} {s}\x00", .{ e.mode.text(), e.name });
try out.writer.writeAll(e.id);
```

```text
src/tree.zig:54:34: error: array literal requires address-of operator (&) to coerce to slice type '[]const u8'
```

::: quiz What's the fix?
- [ ] Write the id as hex
- [x] `writeAll(&e.id)`: the id is a [20]u8 array, and a pointer to it becomes a slice
- [ ] Use print with {s}
- [ ] Make Id a slice

The id goes in as 20 raw bytes, not 40 hex digits.
:::

## Build it

### Exercise

A `.zitignore` file at the top: one pattern a line (`*.log`, `zig-out`), and `write-tree` leaves out what matches.
Reuse the glob matcher from the Redis project's `KEYS`. Tests first: an ignored file doesn't change the tree's id.

```sh
zig build test --summary all
```
