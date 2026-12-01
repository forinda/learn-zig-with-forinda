---
title: "Status and diff"
description: "Comparing the last commit with the working folder, a merge-like walk of two sorted lists, the shortest edit script (Myers' algorithm, git's default), unified diffs with context, and git's hunk headers byte for byte."
group: "Version control"
order: 4
step: 04-status-diff
---

# Status and diff

Two questions you ask a version control tool all day: **what changed** since the last commit (`status`), and **how**
(`diff`). Both compare the last commit's tree with the folder as it is now.

## Two lists, walked together

Each side is flattened into a list of files with their full paths and ids: the commit's by reading its trees
recursively, the folder's by hashing every file (without storing it):

<<< @/code/projects/zit/steps/04-status-diff/src/worktree.zig#file

Both lists sorted by path, then walked side by side, as a merge does: a path only on the left was deleted, only on
the right was added, on both with different ids was modified. Each list is read once:

<<< @/code/projects/zit/steps/04-status-diff/src/worktree.zig#compare

```text
$ zit status
 M README.md
 M list.txt
 M numbers.txt
 D old.txt
?? new.txt
```

The same as `git status --short`. Hashing every file on every `status` is what git's index avoids: it remembers each
file's size and change time, and only hashes files whose time changed. On a large repository that's the difference
between instant and slow.

## The shortest edit script

For a modified file, `diff` shows which lines to delete and which to add. Any edit script works (delete every line,
add every new one), but a useful diff is the **shortest**: as many lines kept as possible. That's the longest common
subsequence problem, a cousin of [edit distance](/guide/data-structures/29-edit-distance) from Part 5. Part 5's table
takes time and memory proportional to both lengths multiplied: two 10 000-line files would be 100 million cells.

**Myers' algorithm** (1986, and git's default) is faster when the files are mostly alike, which they almost always
are. Picture a grid, the old file along one side and the new along the other: moving right deletes a line, moving down
inserts one, and a diagonal step, where the lines are equal, costs nothing. Myers searches outward by number of edits,
d = 0, 1, 2..., keeping for each diagonal how far a path with d edits can reach, always sliding along free diagonals as
far as they go. The first d that reaches the far corner is the shortest edit script, found in time proportional to the
files' length times d:

<<< @/code/projects/zit/steps/04-status-diff/src/diff.zig#myers

## Unified diffs

The edits are printed as **hunks**: each run of changes with up to three unchanged lines before and after, for
context. Two changes closer than seven unchanged lines share a hunk:

<<< @/code/projects/zit/steps/04-status-diff/src/diff.zig#hunks

Each hunk starts with `@@ -15,6 +15,6 @@`: six lines from line 15 of the old file, six from line 15 of the new. Then
git adds a guess at which function the change is in: the nearest line above that starts with a letter, `_` or `$`.
It was made for C, where that's usually a function's first line, and it's why a diff of a text file shows
`@@ -15,6 +15,6 @@ line 14`:

<<< @/code/projects/zit/steps/04-status-diff/src/diff.zig#funcname

## Checked against git, byte for byte

The same changes made in a git repository and a `zit` one, a line added, two lines changed far apart (two hunks), a
line removed and one added without a final newline, a file deleted:

```diff
diff --git a/list.txt b/list.txt
index 1bf3f67..5e1b1d6 100644
--- a/list.txt
+++ b/list.txt
@@ -1,3 +1,3 @@
 keep
-drop me
 keep too
+new last
\ No newline at end of file
diff --git a/numbers.txt b/numbers.txt
index c4352f8..31086c6 100644
--- a/numbers.txt
+++ b/numbers.txt
@@ -1,6 +1,6 @@
 line 1
 line 2
-line 3
+line three
 line 4
 line 5
 line 6
@@ -15,6 +15,6 @@ line 14
 line 15
 line 16
 line 17
-line 18
+line eighteen
 line 19
 line 20
diff --git a/old.txt b/old.txt
deleted file mode 100644
index 286c5f5..0000000
--- a/old.txt
+++ /dev/null
@@ -1 +0,0 @@
-gone
```

The test holds `zit diff` to `git diff`'s output for these changes, pasted in, and they're identical, every byte.
(Where several shortest scripts exist, git also moves hunks to line up with indentation, its "indent heuristic"; for
these changes it makes no difference, and `zit` doesn't have it.)

::: tip Try it
In a `zit` repository, change a file in two places 5 lines apart, then 10 lines apart. How many hunks does `zit
diff` show each time, and why?
:::

## In the project

`src/diff.zig` and `src/worktree.zig` are new; `main.zig` has `status` and `diff`. The project's files:

::: code-group
<<< @/code/projects/zit/steps/04-status-diff/src/diff.zig [diff.zig]
<<< @/code/projects/zit/steps/04-status-diff/src/worktree.zig [worktree.zig]
<<< @/code/projects/zit/steps/04-status-diff/src/main.zig [main.zig]
<<< @/code/projects/zit/steps/04-status-diff/build.zig [build.zig]
<<< @/code/projects/zit/steps/04-status-diff/build.zig.zon [build.zig.zon]
<<< @/code/projects/zit/steps/04-status-diff/src/commit.zig [commit.zig]
<<< @/code/projects/zit/steps/04-status-diff/src/object.zig [object.zig]
<<< @/code/projects/zit/steps/04-status-diff/src/refs.zig [refs.zig]
<<< @/code/projects/zit/steps/04-status-diff/src/tree.zig [tree.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/projects/zit/diffs/04-status-diff.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/version-control/04-status-and-diff) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
