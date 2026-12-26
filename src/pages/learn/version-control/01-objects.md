---
title: "Objects"
description: "Check your understanding of content-addressed storage, git's object header, SHA-1 and zlib."
group: "Version control"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 01-objects
competency: "I can store data so that its name proves its contents"
---

# Objects

**Read first:** [Objects](/projects/version-control/01-objects) in Projects. This lesson checks you understood it.

## Recall

::: quiz What does content-addressed storage mean?
- [ ] Files are stored in folders by their names
- [x] Each object's name is the hash of its contents: same bytes, same name; different bytes, a different name
- [ ] Contents are encrypted with their names
- [ ] Objects are kept in order of when they were added

Storing something twice stores it once, and a name proves its contents.
:::

::: quiz What does git hash for a file, besides its contents?
- [ ] Its name and folder
- [ ] The time it was added
- [x] A header first: "blob", a space, the size in decimal, and a zero byte
- [ ] Nothing else

The header is why a file and a tree with the same bytes get different ids.
:::

::: quiz Why does read hash the object again after decompressing it?
- [ ] To find which folder it's in
- [x] To check it's what was asked for: if a byte changed on disk, the hash won't match its name
- [ ] Decompression needs the hash
- [ ] git requires it before every read

A name that proves its contents is only useful if someone checks.
:::

## Predict

Two files, `a.txt` and `b.txt`, both containing exactly `hello zit\n`, both stored with `zit hash-object -w`.

::: quiz How many objects are stored?
- [ ] Two: one per file
- [x] One: the same bytes have the same id, and the second write finds it already there
- [ ] Three: two blobs and a tree
- [ ] None until a commit

Names aren't in blobs; they're in trees (next step).
:::

## Fix it

```zig
var id: Id = undefined;
sha.final(id);
return id;
```

```text
src/object.zig:36:9: error: local variable is never mutated
src/object.zig:36:9: note: consider using 'const'
```

::: quiz What's really wrong?
- [ ] id should be const
- [x] final writes into the array through a pointer: `sha.final(&id)`; passed by value, it gets a copy and id is never filled in, which is what the compiler noticed
- [ ] Sha1 needs init first
- [ ] Id should be a slice

The error points at the symptom; the cause is a missing `&`.
:::

## Build it

### Exercise

`zit hash-object --stdin`: read the contents from standard input instead of a file, as git's own option does. Tests
first: the id for `hello zit\n` is `c7b32a4ecb2b6c5aebed4d61c38aa56be9a43791`.

```sh
zig build test --summary all
```
