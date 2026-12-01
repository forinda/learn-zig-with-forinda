---
title: "Trees"
description: "A folder as an object: entries of mode, name and id, git's sort order, the executable bit, and the Merkle tree that makes one id stand for a whole folder."
group: "Version control"
order: 2
step: 02-trees
---

# Trees

A blob is a file's contents, with no name: the name `notes.txt` isn't in it. Names live one level up, in a **tree**:
a folder, as an object. Each entry is a mode (file, executable file, or folder), a name, and the id of the object it
names: a blob for a file, another tree for a folder.

## A tree's bytes

<<< @/code/projects/zit/steps/02-trees/src/tree.zig#entry

Each entry is written as its mode in octal, a space, the name, a zero byte, and the id as 20 **raw bytes** (not 40
hex digits: half the size):

<<< @/code/projects/zit/steps/02-trees/src/tree.zig#encode

### One order, one id

The same folder must always give the same bytes, or it would get a different id each time. So the entries are
sorted, in git's particular order: by name, byte by byte, except that a **folder sorts as if its name ended in
`/`**. A file `src.txt` and a folder `src`: `.` (46) comes before `/` (47), so `src.txt` is first. Get this
wrong and every tree id differs from git's, though everything else is right:

<<< @/code/projects/zit/steps/02-trees/src/tree.zig#order

## A Merkle tree

Storing a folder means storing what's in it first, because its tree needs their ids:

<<< @/code/projects/zit/steps/02-trees/src/tree.zig#write-tree

So the ids nest. Change one line in `src/main.zig`: its blob gets a new id, so `src`'s tree has different bytes and
a new id, so the top tree does too. Everything else keeps its id, and is stored once. A tree of hashes where each
hash covers the hashes below it is a **Merkle tree**, and it's why one 40-digit id stands for a whole folder, exactly.
Comparing two versions of a project starts by comparing two ids: equal, and nothing below changed.

Two things git doesn't track, and neither does `zit`: **empty folders** (a folder exists only to hold files), and
anything but files and folders (symbolic links are left out here). And of a file's permissions, git keeps exactly one
bit, **executable or not**: `100755` or `100644`. Windows has no such bit, so there every file is `100644`.

## Checked against git

A folder with a README, a source folder, a file named like the folder, an empty folder and an executable script:

```text
$ zit write-tree
bd0bcdf0c69c0d1fbba1919a7caf86e96781ebeb
$ zit ls-tree bd0bcdf0c69c0d1fbba1919a7caf86e96781ebeb
100644 blob 3457e8a6d428da8f165fe30e3f7bd8efc39b658b	README.md
100755 blob 4163036efa65bd4a469e752267498f01ea36a55c	run.sh
100644 blob 447b5edf3873fbc65bd89e6360b05adf0f56a0a6	src.txt
040000 tree 380ff6d59f89adea496c0139485b9a029384542b	src
$ git add -A && git write-tree
bd0bcdf0c69c0d1fbba1919a7caf86e96781ebeb
```

The same id. `git ls-tree` prints the same four lines (a folder's mode is stored as `40000` and shown with a leading
zero, `040000`).

<<< @/code/projects/zit/steps/02-trees/src/tree.zig#test-git

::: tip Try it
Run `zit write-tree`, change one file in a subfolder, and run it again. Use `zit ls-tree` on both ids, and on the
subfolder's ids: which changed?
:::

## In the project

`src/tree.zig` is new; `main.zig` has `write-tree` and `ls-tree`. The project's files:

::: code-group
<<< @/code/projects/zit/steps/02-trees/src/tree.zig [tree.zig]
<<< @/code/projects/zit/steps/02-trees/src/main.zig [main.zig]
<<< @/code/projects/zit/steps/02-trees/build.zig [build.zig]
<<< @/code/projects/zit/steps/02-trees/build.zig.zon [build.zig.zon]
<<< @/code/projects/zit/steps/02-trees/src/object.zig [object.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/projects/zit/diffs/02-trees.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/version-control/02-trees) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
