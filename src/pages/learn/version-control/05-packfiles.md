---
title: "Packfiles"
description: "Check your understanding of packs, the .idx fan-out table, deltas and their chains, and packed-refs."
group: "Version control"
order: 5
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 05-packfiles
competency: "I can read and write a real tool's file formats"
---

# Packfiles

**Read first:** [Packfiles](/projects/version-control/05-packfiles) in Projects. This lesson checks you understood it.

## Recall

::: quiz What does the fan-out table in an .idx file do?
- [ ] It lists the pack's files
- [x] It says how many ids start with each byte or less, so a binary search only looks among ids with the same first byte
- [ ] It compresses the ids
- [ ] It holds the deltas

256 counts narrow a million ids to a few thousand at once.
:::

::: quiz What is a delta?
- [ ] A compressed object
- [x] Instructions to build an object from another one (its base): copy these bytes from it, insert these new ones
- [ ] The difference between two commits
- [ ] A packed branch

A one-line change in a large file becomes a few bytes.
:::

::: quiz What caught the wrong type numbering in zit's first pack reader?
- [ ] A crash
- [ ] git verify-pack
- [x] The id check: an object read as the wrong kind hashes to a different id than the one asked for
- [ ] The fan-out table

Checking every name against its contents catches bugs too, not only bad disks.
:::

## Predict

A blob stored as a delta, whose base is a delta, whose base is a whole blob.

::: quiz How many deltas are applied to read it?
- [ ] 0
- [ ] 1
- [x] 2: the base's delta first, then the blob's own
- [ ] 3

A chain is followed to its whole object, then applied back up.
:::

## Fix it

The pack reader's switch on the object type, without its last prong:

```text
src/pack.zig:86:9: error: switch must handle all possibilities
```

::: quiz Why, when only types 1 to 4, 6 and 7 exist?
- [ ] The switch needs a default for speed
- [x] The type is a u3, eight values; 0 and 5 aren't used by git but can be in a damaged pack, so they must be handled (as Corrupt)
- [ ] Types go up to 255
- [ ] Zig requires else in every switch

The switch makes you decide what an impossible value means; here, a damaged pack.
:::

## Build it

### Exercise

`zit verify-pack <file.idx>`: every object in the pack, with its id, kind, size and, for deltas, chain depth, like
`git verify-pack -v`. Tests first, on `testdata/stages.git`: 19 whole objects, 5 deltas, deepest chain 3.

```sh
zig build test --summary all
```

## Stretch

Writing packs: `zit gc` packs every loose object into one pack and its index, finding delta bases by trying each blob
against the previous version of the same path. `git verify-pack` and `git fsck` must accept the result.
