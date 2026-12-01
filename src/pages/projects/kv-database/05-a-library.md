---
title: "A library"
description: "Turning a program into a library: a small public API, who owns returned memory, a package other projects depend on, a file lock between programs and a mutex between tasks, and what a database like SQLite adds on top."
group: "A key-value database"
order: 5
step: 05-library
---

# A library

`kv` works as a command. To be the storage under something else (the next project's Redis-compatible server), it
has to be a **library**: code another program imports and calls. That means deciding what's public, who owns what,
and what happens when two users arrive at once.

## A small public API

Everything another program can use is in one file, `src/kv.zig`:

<<< @/code/projects/kv/steps/05-library/src/kv.zig#api

Three names. `log.zig`'s record format, the index, `Location`: none of it is public, so all of it can change
without breaking anyone. That's the reason to keep an API small: everything public is a promise.

`Change` is a public name for the log's `Record`, because that's what it is to a caller: one change for
`putMany`. The same type, with a name that makes sense from outside.

### Who owns what

`get` returns a value the caller owns and must free. The alternative, a slice pointing into the database's own
memory, would be faster, but it would go stale the moment another `put` or a compaction moved things: the bug from
[the stack and the heap](/guide/memory/17-the-stack-and-the-heap). Returning a copy costs an allocation and is
always safe. Taking the allocator as a parameter (`db.get(gpa, key)`) lets the caller choose where it goes, an
arena for a request, say.

## A package

`build.zig` offers `src/kv.zig` as a module named `kv`:

<<< @/code/projects/kv/steps/05-library/build.zig#module

`b.addModule` (not `createModule`) makes it visible to packages that depend on this one, as the `bars` package was
in [Part 9](/guide/build-system/50-dependencies-and-cross-compiling). Another project adds it to its
`build.zig.zon`:

```zig
.dependencies = .{
    .kv = .{ .path = "packages/kv" },
},
```

and imports it in its `build.zig` with `b.dependency("kv", .{ .target = target, .optimize = optimize }).module("kv")`.
`kv`'s own command-line program now uses the library the same way, through `@import("kv")` and nothing else, and a
test makes sure that's enough:

<<< @/code/projects/kv/steps/05-library/src/main.zig#outside

## Two programs: a file lock

Two programs appending to one log at once would interleave their records, and each would keep an index that doesn't
know about the other's. So `open` takes an **exclusive lock** on the file: a second program that tries gets
`error.Locked` straight away, instead of a damaged database later.

<<< @/code/projects/kv/steps/05-library/src/db.zig#lock

```sh
kv load 100000 &      # writing, for a while
kv get key0
```

```text
kv: data.kv is open in another program
```

and once the load has stopped, `kv get key0` prints `some value`. The lock is **advisory**: a program that doesn't
ask for it can still write the file. It protects `kv` from other copies of `kv`, which is what's needed.
Compaction closes and reopens the file, so it takes the lock again; between the two, another program could take it.
A lock on a separate file, held the whole time, would close that gap, and the code says so.

## Two tasks: a mutex

Inside one program, tasks can share one `Db` (the Redis server will, one task per client). Every public method
takes the `Db`'s mutex for as long as it uses the file and the index:

```zig
pub fn get(db: *Db, gpa: Allocator, key: []const u8) !?[]u8 {
    try db.mutex.lock(db.io);
    defer db.mutex.unlock(db.io);
    return db.read(gpa, key);
}
```

`compact` holds it too, and calls the private `read` rather than `get`, because taking a mutex you already hold
waits forever.

Is the mutex really needed? The test that runs two writing tasks at once says so. With the lock taken out of
`append`, it failed on each of three runs:

```text
error: 'db.test.two tasks writing to one Db at once: every record whole, every key there' terminated with signal ABRT with stderr:
       thread 362470 panic: reached unreachable code
           if (!ok) unreachable; // assertion failure
```

Two tasks changed the hash map at the same moment, and its own safety check caught it. (In ReleaseFast the
check is compiled out, and nothing would have stopped it.) One mutex for the whole database is the simplest thing
that's correct; it lets one change through at a time. Databases that need more let reads run together, or split the
data into parts with a lock each.

## What a real database adds

`kv` does what a storage engine must: it keeps data through crashes, finds it fast, cleans up after itself and
stops two writers colliding. Here's what SQLite (and databases like it) add on top, and why:

| Feature | Why |
|---|---|
| a **B-tree** instead of a hash index | keys in order, so ranges (`all scores between 100 and 200`) are fast; and the index lives on disk, so it doesn't have to fit in memory |
| **pages**: the file in fixed-size blocks | the disk reads and writes in blocks; a page cache of its own decides which stay in memory |
| **transactions** | several changes all happen or none do, even through a crash (a commit record in the write-ahead log) |
| **LSM trees** (LevelDB, RocksDB) | Bitcask's appending, but with sorted files merged in the background: ranges, and keys that don't fit in memory |
| SQL and a query planner | asking questions without saying how to find the answer |

Each is a project of its own. `kv` is the core they all share: an append-only log with checksums, recovery on
open, and an index.

::: tip Try it
Open the database in one terminal with a long `kv load`, then try `kv set` from another. Then try the same while
a `kv compact` runs on a large log.
:::

## In the project

`src/kv.zig` is new: the public API. `db.zig` takes the file lock and the mutex; `build.zig` offers the module;
`main.zig` uses only `@import("kv")`.

The project's files:

::: code-group
<<< @/code/projects/kv/steps/05-library/src/kv.zig [kv.zig]
<<< @/code/projects/kv/steps/05-library/src/db.zig [db.zig]
<<< @/code/projects/kv/steps/05-library/build.zig [build.zig]
<<< @/code/projects/kv/steps/05-library/src/main.zig [main.zig]
<<< @/code/projects/kv/steps/05-library/build.zig.zon [build.zig.zon]
<<< @/code/projects/kv/steps/05-library/src/bench.zig [bench.zig]
<<< @/code/projects/kv/steps/05-library/src/log.zig [log.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/projects/kv/diffs/05-library.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/kv-database/05-a-library) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
