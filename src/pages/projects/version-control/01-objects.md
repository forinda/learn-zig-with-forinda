---
title: "Objects"
description: "What version control keeps, content-addressed storage where a file's name is the hash of its contents, SHA-1 and git's object header, zlib compression, and writing objects git itself reads."
group: "Version control"
order: 1
step: 01-objects
---

# Objects

Every step of this course lives in git: each change, who made it, and when, kept so any version can come back. This
project builds `zit`, a version control tool that keeps its history **exactly as git does**, in a `.git` folder.
Not "like git": the same bytes in the same files, so `git log` reads what `zit` commits and `zit log` reads a
repository git made. The real `git` (2.53 here) checks every step, as `redis-cli` checked the Redis server.

It builds on [binary files](/guide/file-io/45-binary-files), [hash maps](/guide/memory/20-hash-maps), and
[the key-value database](/projects/kv-database/01-a-log): both keep data that is only ever added to, never changed.

<img class="lesson-art" src="/art/agama-zit.svg" alt="Agama, the course's lizard, beside a tree of commits joined by hashes" width="400" height="300" />

## Named by contents

A file system names a file by where it is: `notes.txt` in this folder. Git names everything by **what it is**: the
**hash** of its contents, a number computed from every byte of it. Same bytes, same name; one byte different, a
completely different name. That's **content-addressed storage**, and three things follow from it:

- **Storing something twice stores it once.** A thousand commits of a file that didn't change all point at one
  copy.
- **A name proves its contents.** Read an object, hash it, compare with its name: if anything changed (a bad disk,
  a tampered file), they don't match.
- **Names can be compared without comparing contents.** Two files with the same name are the same file.

Git uses **SHA-1**, a hash of 20 bytes, written as 40 hex digits. (SHA-1 is no longer considered safe against someone
deliberately making two files with the same hash; git now detects that attack, and has a SHA-256 mode. For keeping
your own history, it's the format every git repository uses.)

## An object: a header, then the contents

Git doesn't hash the file alone. It hashes a short **header** first: the kind of object, a space, its size in
decimal, and a zero byte. A file is a **blob**:

<<< @/code/projects/zit/steps/01-objects/src/object.zig#hash

The header is why a file and a folder listing that happened to have the same bytes would still get different names.
The test checks `zit` against git's own answer:

```text
$ printf 'hello zit\n' | git hash-object --stdin
c7b32a4ecb2b6c5aebed4d61c38aa56be9a43791
```

## Stored, compressed

An object is stored in `.git/objects/c7/b32a4e...`: the first two hex digits are a folder, so no folder holds more
than a 256th of the objects. The file holds the header and contents, compressed with **zlib** (the same compression
as in PNG images and HTTP), which Zig's standard library has as `std.compress.flate`:

<<< @/code/projects/zit/steps/01-objects/src/object.zig#write

`Compress` keeps large tables (its window and hash chains), so it's allocated on the heap rather than put on the
stack. An object already stored is left alone: the same name means the same bytes.

Reading reverses it, and checks the name:

<<< @/code/projects/zit/steps/01-objects/src/object.zig#read

## Checked against git

```text
$ zit init
Initialized an empty repository in .git
$ printf 'hello zit\n' > notes.txt
$ zit hash-object -w notes.txt
c7b32a4ecb2b6c5aebed4d61c38aa56be9a43791
$ zit cat-file -p c7b32a4ecb2b6c5aebed4d61c38aa56be9a43791
hello zit
$ git cat-file -p c7b32a4ecb2b6c5aebed4d61c38aa56be9a43791
hello zit
$ git status --short
?? notes.txt
```

Git reads the object `zit` wrote, and accepts the repository `zit init` made. (`git fsck --full` reports the blob as
"dangling": it exists, but no commit points at it yet. That's the next two steps.)

::: tip Try it
Hash the same text with `zit` and with `git hash-object`. Then change one letter and hash it again: how much of the
name changes?
:::

## In the project

`src/object.zig` hashes, writes and reads objects; `src/main.zig` is `zit init`, `hash-object` and `cat-file`:

<<< @/code/projects/zit/steps/01-objects/src/main.zig#commands

The project's files:

::: code-group
<<< @/code/projects/zit/steps/01-objects/src/object.zig [object.zig]
<<< @/code/projects/zit/steps/01-objects/src/main.zig [main.zig]
<<< @/code/projects/zit/steps/01-objects/build.zig [build.zig]
<<< @/code/projects/zit/steps/01-objects/build.zig.zon [build.zig.zon]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/version-control/01-objects) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
