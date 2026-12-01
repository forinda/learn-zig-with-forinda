---
title: "Packfiles"
description: "Why git packs objects, the .idx index (a fan-out table and binary search), the pack's object headers, deltas against other objects and their copy and insert instructions, packed-refs, and reading every object of a real clone."
group: "Version control"
order: 5
step: 05-packfiles
---

# Packfiles

One compressed file per object is simple, and wasteful: a 2 000-line file changed one line at a time across 50 commits
is 50 nearly identical copies. So when a repository is cloned, fetched or tidied (`git gc`), git **packs** it: every
object into one file, `.git/objects/pack/pack-….pack`, many stored as a **delta**, "that other object, with these
changes". An index beside it, the `.idx`, says where each object starts. A repository you clone has nothing else:
reading packs is what lets `zit` work on real repositories.

## Finding an object: the index

The `.idx` file holds every id in the pack, **sorted**, and where each object starts. Before them is a **fan-out
table** of 256 counts: entry `b` is how many ids start with a byte up to `b`. So the ids starting with `0x8c` are
between two neighbouring counts, and a [binary search](/guide/data-structures/25-binary-search) among only those finds
the one:

<<< @/code/projects/zit/steps/05-packfiles/src/pack.zig#index

Numbers in packs are **big-endian** (most significant byte first), unlike the little-endian records of
[the key-value log](/projects/kv-database/01-a-log): each format chooses, and the reader follows.

## An object in the pack

Each object starts with a small header: a 3-bit type and the object's size, packed into a variable number of bytes
(the top bit of each says whether another follows). Then its zlib-compressed data. Types 1 to 4 are a whole commit,
tree, blob or tag. Types 6 and 7 are **deltas**:

<<< @/code/projects/zit/steps/05-packfiles/src/pack.zig#pack

The pack numbers its types 1 commit, 2 tree, 3 blob, 4 tag, which isn't the order of `zit`'s `Kind`. The first
version converted by position and got every kind wrong; the id check caught it at once (the hash of "blob ..." isn't
the hash of "commit ..."). Reading by an explicit table fixed it.

## Deltas

A delta is a list of instructions for building an object out of another one, its **base**:

- **copy**: take this many bytes from the base, starting here;
- **insert**: add these new bytes.

A file with one changed line becomes "copy the first 900 bytes, insert the new line, copy the rest": a few bytes
instead of a few thousand. An offset delta's base is earlier in the same pack, a distance back; a ref delta names its
base by id. A base can itself be a delta, so reading an object can mean applying a **chain** of deltas, each built on
the one before:

<<< @/code/projects/zit/steps/05-packfiles/src/pack.zig#apply

Finally, reading an object: loose first, then each pack. Whichever way it came, its contents are hashed and compared
with the id asked for:

<<< @/code/projects/zit/steps/05-packfiles/src/pack.zig#read-any

Branches can be packed too: a packed repository keeps them in one file, `packed-refs`:

<<< @/code/projects/zit/steps/05-packfiles/src/refs.zig#packed-refs

## Checked against git

The tests read a small repository git made and packed (`testdata/stages.git`: six commits, 24 objects, five of them
deltas, chains up to three deep), every object, each checked against its id:

<<< @/code/projects/zit/steps/05-packfiles/src/pack.zig#test-all

And on something bigger, a clone of this course's own repository: 2 666 objects in one 1.8 MB pack, with delta chains
up to 36 deep.

```text
$ git clone --no-local <this course's repository> clone && cd clone
$ zit log        # 33 commits, in 8 ms: the same ids and dates as git log --first-parent
$ zit cat-file -p 61a4b3487d8583c57d7f1953b4108819a0e56c1c    # a blob stored as a chain of 5 deltas
```

The blob's 772 bytes are identical to `git cat-file -p`'s, and every one of the 2 666 objects reads back and matches
its id.

## What git adds

| Feature | What it's for |
|---|---|
| the **index** (staging area) | committing part of your changes; a fast status (only files whose time changed are hashed) |
| **merges** and three-way merging | joining branches: a commit with two parents, and conflicts when both changed the same lines |
| **writing** packs, and choosing delta bases | small clones and fetches (`zit` reads packs but writes loose objects) |
| the network protocol | `clone`, `fetch` and `push`, sending only the objects the other side doesn't have |
| tags, stashes, reflogs, hooks, config | names for releases, put-aside work, a record of where branches were |
| SHA-256 repositories | a stronger hash, for the future |

Each is built on what `zit` has: objects named by their contents, trees that make one id stand for a folder,
commits that make one id stand for a history, and refs that give those ids names.

::: tip Try it
Clone any repository with `git clone`, then run `zit log` in it, and `zit cat-file -p` on a commit's tree.
:::

## In the project

`src/pack.zig` is new; everything that reads objects now uses `readAny`; `refs.zig` reads `packed-refs`; the
fixture is `testdata/stages.git`. The project's files:

::: code-group
<<< @/code/projects/zit/steps/05-packfiles/src/pack.zig [pack.zig]
<<< @/code/projects/zit/steps/05-packfiles/src/refs.zig [refs.zig]
<<< @/code/projects/zit/steps/05-packfiles/src/main.zig [main.zig]
<<< @/code/projects/zit/steps/05-packfiles/build.zig [build.zig]
<<< @/code/projects/zit/steps/05-packfiles/build.zig.zon [build.zig.zon]
<<< @/code/projects/zit/steps/05-packfiles/src/commit.zig [commit.zig]
<<< @/code/projects/zit/steps/05-packfiles/src/diff.zig [diff.zig]
<<< @/code/projects/zit/steps/05-packfiles/src/object.zig [object.zig]
<<< @/code/projects/zit/steps/05-packfiles/src/tree.zig [tree.zig]
<<< @/code/projects/zit/steps/05-packfiles/src/worktree.zig [worktree.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/projects/zit/diffs/05-packfiles.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/version-control/05-packfiles) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
