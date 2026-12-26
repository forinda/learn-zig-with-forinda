---
title: "Commits and branches"
description: "Check your understanding of commit objects, histories that can't be rewritten quietly, branches as files, and the index zit leaves out."
group: "Version control"
order: 3
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 03-commits
competency: "I can read and write a real tool's file formats"
---

# Commits and branches

**Read first:** [Commits and branches](/projects/version-control/03-commits) in Projects. This lesson checks you understood it.

## Recall

::: quiz Why can't an old commit be changed quietly?
- [ ] git locks old commits
- [x] Each commit names its parent by id, and an id covers every byte: change an old commit and every id after it changes
- [ ] Commits are read-only files
- [ ] The branch file has a checksum

History can only be replaced, visibly, with new commits.
:::

::: quiz What is a branch, on disk?
- [ ] A folder of commits
- [x] A file under refs/heads holding one commit's id
- [ ] A tree object
- [ ] A line in HEAD

Committing writes a new commit, then moves the branch's file to it.
:::

::: quiz Why does git status show every file as deleted in a zit repository?
- [ ] zit's objects are wrong
- [x] zit has no index; to git, an empty index means everything is staged for deletion (git reset rebuilds it)
- [ ] zit doesn't write HEAD
- [ ] git can't read zit's trees

Objects and refs agree; only git's staging area is missing.
:::

## Predict

A commit stored with time `1764613597` and zone `+0300` (18:26:37 UTC).

::: quiz What does the Date line of git log show?
- [ ] Mon Dec 1 18:26:37 2025 +0300
- [x] Mon Dec 1 21:26:37 2025 +0300
- [ ] Mon Dec 1 15:26:37 2025 +0300
- [ ] Mon Dec 1 18:26:37 2025 UTC

The clock where it was made: UTC plus three hours. zit's first version got this wrong.
:::

## Fix it

```zig
} else if (std.mem.eql(u8, key, "parent")) {
    if (c.parent == null) c.parent = object.parseHex(value);
```

```text
src/commit.zig:48:61: error: expected type '?[20]u8', found '@typeInfo(@typeInfo(@TypeOf(object.parseHex)).@"fn".return_type.?).error_union.error_set![20]u8'
```

::: quiz What's missing?
- [ ] .? on parent
- [x] `try`: parseHex fails on text that isn't 40 hex digits, and a damaged commit must be an error, not a parent
- [ ] parent should be an Id, not optional
- [ ] value must be trimmed

An error union and an optional are different things; the field wants the optional.
:::

## Build it

### Exercise

`zit branch <name>` (a new branch at the current commit) and `zit switch <name>` (HEAD names it; the folder's files
are replaced by that branch's tree). Refuse to switch if `zit status` shows changes. Tests first.

```sh
zig build test --summary all
```
