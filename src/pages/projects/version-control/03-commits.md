---
title: "Commits and branches"
description: "A commit as an object (tree, parent, author, message), history as a chain of ids that can't be rewritten quietly, branches as files holding an id, HEAD, and git log's format."
group: "Version control"
order: 3
step: 03-commits
---

# Commits and branches

A tree is a snapshot. A **commit** says which snapshot, who made it and when, why (the message), and which commit
came before: its **parent**.

<<< @/code/projects/zit/steps/03-commits/src/commit.zig#commit

<<< @/code/projects/zit/steps/03-commits/src/commit.zig#encode

A commit names its parent by id, and an id covers every byte it names. So a commit's id stands for its whole history:
change any old commit, and its id changes, so its child's parent line changes, so the child's id changes, and so on
to the newest. History can't be edited quietly; it can only be replaced, visibly. (That's what `git rebase` does: it
makes new commits.)

The test makes the same commits as `git commit-tree` with the same tree, author, time and message, and gets git's
ids: `17b7b59…` and `ab84b0e…`.

## Branches are files

A **branch** is a name for a commit: the file `.git/refs/heads/main` holds 40 hex digits and a newline. **HEAD** says
which branch you're on: `ref: refs/heads/main`. Committing writes the new commit, then moves the branch to it:

<<< @/code/projects/zit/steps/03-commits/src/refs.zig#update

Writing beside the file, then renaming over it, is the same atomic replace as
[compaction](/projects/kv-database/04-compaction): a crash leaves the old id or the new one. Git names the temporary
file `main.lock`, and `zit` does too.

## The log

`zit log` starts at the branch's commit and follows parents back, printing as `git log` does:

<<< @/code/projects/zit/steps/03-commits/src/commit.zig#log

Dates are shown as the clock read where the commit was made: the stored time plus its zone's offset (`+0300` is three
hours ahead of UTC). The first version got this wrong (it printed UTC times beside the zone), and running `zit log`
on a real repository caught it: a commit made at 20:46 in a +0300 time zone showed as 17:46.

<<< @/code/projects/zit/steps/03-commits/src/commit.zig#date

```text
$ zit commit -m "First commit"
[main 74cfe8b] First commit
$ zit commit -m "Say what it is"
[main cb75c88] Say what it is
$ git log --oneline
cb75c88 Say what it is
74cfe8b First commit
```

Git reads the history, and `git fsck --full` finds nothing wrong with it.

### What zit leaves out: the index

`git status` in a `zit` repository is confused, though:

```text
$ git status --short
D  README.md
?? README.md
```

Git keeps a third thing besides objects and refs: the **index** (`.git/index`, the "staging area"), a binary list of
every tracked file with its id and the time and size it had when last hashed. `git add` updates it, and `git commit`
commits what's in it, not what's in the folder. `zit` has no index: `zit commit` commits the whole folder as it is.
To git, an empty index means "everything's staged for deletion". `git reset` rebuilds the index from the last commit,
and then git and `zit` agree again. The index's other job, making `git status` fast by not hashing unchanged files,
comes up in the next step.

::: tip Try it
Make three commits with `zit`, then run `git log --stat` and `git show HEAD~1` on them.
:::

## In the project

`src/commit.zig` and `src/refs.zig` are new; `main.zig` has `commit` and `log`, taking the author from
`GIT_AUTHOR_NAME` and `GIT_AUTHOR_EMAIL`, as git does:

<<< @/code/projects/zit/steps/03-commits/src/main.zig#commit-all

The project's files:

::: code-group
<<< @/code/projects/zit/steps/03-commits/src/commit.zig [commit.zig]
<<< @/code/projects/zit/steps/03-commits/src/refs.zig [refs.zig]
<<< @/code/projects/zit/steps/03-commits/src/main.zig [main.zig]
<<< @/code/projects/zit/steps/03-commits/build.zig [build.zig]
<<< @/code/projects/zit/steps/03-commits/build.zig.zon [build.zig.zon]
<<< @/code/projects/zit/steps/03-commits/src/object.zig [object.zig]
<<< @/code/projects/zit/steps/03-commits/src/tree.zig [tree.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/projects/zit/diffs/03-commits.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/version-control/03-commits) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
