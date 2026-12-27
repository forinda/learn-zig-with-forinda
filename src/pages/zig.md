---
title: "What you can build in Zig"
description: "Working Zig 0.17 for the things people actually need: allocators, hash maps, JSON, TCP and HTTP servers, WebSocket, SQLite and C interop, build.zig, cross-compiling — each one a complete program you can run."
sidebar: "false"
jsonLd:
  "@context": "https://schema.org"
  "@type": "CollectionPage"
  name: "What you can build in Zig"
  description: "A map of working Zig 0.17 programs: networking, memory, C interop, the build system, and six full projects built from scratch."
  url: "https://tutme.forinda.org/zig"
  about:
    "@type": "ComputerLanguage"
    name: "Zig"
  isPartOf:
    "@type": "WebSite"
    name: "Tutme"
    url: "https://tutme.forinda.org/"
---

# What you can build in Zig

Every page linked here is **working Zig 0.17**, not a sketch. Each one belongs to a complete project in
[`code/`](https://github.com/forinda/tutme/tree/main/code) that builds and passes its tests, and CI runs all of
them on Linux, macOS and Windows. The output and timings quoted on those pages came out of running the code.

If you arrived looking for one specific thing, the lists below go straight to it.

## How do I … in Zig?

### Memory and allocators

- [The stack and the heap](/guide/memory/17-the-stack-and-the-heap) — what an allocator is, and which one to pass
- [`defer` and `errdefer`](/guide/memory/18-defer-and-errdefer) — cleaning up on both the happy and the failing path
- [Lists that grow](/guide/memory/19-lists-that-grow) — `ArrayList`, and when it reallocates
- [Hash maps](/guide/memory/20-hash-maps) — `HashMap` and `StringHashMap`, keys that own their text
- [Finding leaks](/guide/memory/21-finding-leaks) — `GeneralPurposeAllocator` reporting what you forgot

### The language itself

- [Optionals](/guide/structure/14-optionals) — `?T`, `orelse`, and why there is no null
- [Errors](/guide/structure/15-errors) — error sets, `try`, `catch`, and error unions
- [Tagged unions](/guide/structure/13-tagged-unions) — one value, several shapes, checked by `switch`
- [Enums and switch](/guide/structure/12-enums-and-switch) — exhaustive matching the compiler enforces
- [Arrays and slices](/guide/basics/08-arrays-and-slices) — the difference, and when each is which
- [Pointers](/guide/terminal-game/34-pointers) — `*T`, `[]T`, and what Zig does not let you do
- [comptime](/guide/socket-io/61-socket-io-packets) — generating code at compile time, used on a real packet format
- [Reading compiler errors](/guide/start/03-reading-compiler-errors) — the ones everybody hits first

### Files and data

- [Files and folders](/guide/file-io/43-files-and-folders) — opening, reading, writing, and writing safely
- [Saving as JSON](/guide/file-io/44-saving-as-json) — `std.json`, both directions, with versions and migrations
- [Binary files](/guide/file-io/45-binary-files) — fixed records, endianness, and a file format of your own
- [A small lexer](/guide/file-io/46-a-small-lexer) — turning text into tokens

### Networking and servers

- [TCP sockets](/guide/networking/56-tcp-sockets) — listening, accepting, reading and writing
- [Many clients at once](/guide/networking/57-many-clients) — `std.Io` handling concurrent connections
- [HTTP](/guide/networking/58-http) — by hand first, then with `std.http`
- [WebSocket](/guide/networking/59-websocket) — the handshake and the frames, bit by bit
- [Socket.IO and Engine.IO](/guide/socket-io/60-engine-io) — the protocol implemented in Zig
- [A live site](/guide/socket-io/63-a-live-site) — a web server of your own, serving a page that updates

### Calling C

- [Calling C](/guide/c-libraries/51-calling-c) — `@cImport`, types across the boundary, and linking libc
- [A C library: SQLite](/guide/c-libraries/52-a-c-library-sqlite) — fetching it by URL and hash, compiling a library with no `build.zig`
- [Wrapping a C API](/guide/c-libraries/53-wrapping-a-c-api) — turning open/prepare/bind/step/finalize into something Zig-shaped

### The build system

- [How `zig build` works](/guide/build-system/47-how-zig-build-works) — steps, dependencies and the graph
- [Modules and programs](/guide/build-system/48-modules-and-programs) — several executables, shared modules
- [Embedding and generating](/guide/build-system/49-embedding-and-generating) — `@embedFile` and files made at build time
- [Dependencies and cross-compiling](/guide/build-system/50-dependencies-and-cross-compiling) — `build.zig.zon`, and one machine building for all of them

### Terminal programs

- [Talking to the terminal](/guide/memory/16-talking-to-the-terminal) — readers, writers and buffering
- [Escape codes](/guide/terminal-game/35-escape-codes) — colour, cursor movement, clearing
- [Reading keys as they are pressed](/guide/terminal-game/36-reading-keys) — raw mode, without waiting for Enter
- [The game loop](/guide/terminal-game/37-the-game-loop) — a fixed timestep that does not drift

### Data structures and algorithms

- [Ring buffers](/guide/data-structures/22-ring-buffers) · [Queues and priority queues](/guide/data-structures/23-queues-and-priority-queues)
- [Sorting](/guide/data-structures/24-sorting) · [Binary search](/guide/data-structures/25-binary-search)
- [Bit sets](/guide/data-structures/27-bit-sets) · [Prefix sums and sliding windows](/guide/data-structures/26-prefix-sums-and-sliding-windows)
- [Searching text](/guide/data-structures/28-searching-text) · [Edit distance](/guide/data-structures/29-edit-distance)
- [Tries](/guide/data-structures/30-tries) · [Graphs](/guide/data-structures/31-graphs) · [Topological sort](/guide/data-structures/32-topological-sort)

### Making it fast, and shipping it

- [Measuring](/guide/shipping/64-measuring) — profiling before guessing
- [Making it faster](/guide/shipping/65-making-it-faster) — the changes that paid, with the numbers
- [Data-oriented design](/guide/shipping/66-data-oriented-design) — laying out memory for the cache
- [Shipping it](/guide/shipping/67-shipping-it) — release modes and builds for every system
- [Testing a program that uses randomness](/guide/chance-and-computer-riders/42-testing-a-random-game) — seeds, and tests that still mean something

## Programs you can build

Each of these is a full project, built step by step from nothing.

| Program | What it is |
|---|---|
| [A key-value database](/projects/kv-database/01-a-log) | An append-only log, an index, crash recovery and compaction |
| [A Redis-compatible server](/projects/redis-server/01-resp) | Speaks RESP, and real `redis-cli` and `redis-benchmark` talk to it |
| [An interpreter](/projects/interpreter/01-a-lexer) | `ride`: lexer, parser, tree-walking interpreter, for a small language |
| [Version control](/projects/version-control/01-objects) | `zit`: objects, trees, commits and refs in a `.git` folder git itself can read |
| [An emulator and a kernel](/projects/emulator-and-kernel/01-a-cpu) | A RISC-V CPU, and the kernel that boots on it |
| [A neural network](/projects/neural-network/01-a-neuron) | From one neuron to a network that tags words, no library |
| [A terminal game](/guide/start/01-install-and-hello) | **Tour**: the course itself, from `zig init` to a release |

## A language model, from a formula to a trained model

[AI from scratch](/ai/maths-for-ai/01-functions-and-graphs) is nine stages and 45 steps of Zig with no library at
any point: no BLAS, no PyTorch, no tokenizer package.

- [Automatic differentiation](/ai/deeper-networks/18-autograd) — a tape, and gradients that match the finite difference
- [A tokenizer](/ai/words/27-a-tokenizer) — byte-pair encoding, trained on the corpus
- [One attention head](/ai/attention/30-one-attention-head) → [many heads](/ai/attention/31-many-heads) → [a transformer block](/ai/attention/33-a-transformer-block) → [a tiny GPT](/ai/attention/34-a-tiny-gpt)
- [The training run](/ai/stories/38-the-training-run) — 60,000 steps and 10.2 hours on one desktop
- [Fine-tuning](/ai/assistant/41-fine-tuning), [LoRA](/ai/assistant/42-lora), [preferences](/ai/assistant/43-preferences), [four-bit weights](/ai/assistant/44-quantising), [judging answers](/ai/assistant/45-judging)
- [What the training taught](/ai/assistant/notes) — the findings together, including the ones that did not work

And beside it, [maths for graphics](/maths/angles/01-distance): vectors, matrices, colour, 3D and image
processing, each with a figure to play with and a Zig program that draws it.

## Why the code here can be trusted

- Every snippet, error message and timing was produced by running the code with **Zig 0.17.0**.
- Every step is a complete project: copy the folder, `zig build test`, and it passes.
- CI builds and tests every step on Linux, macOS and Windows on each change.
- Where something did not work, the page says so and gives the measurement — see
  [what the training taught](/ai/assistant/notes).

Start at [install Zig and say hello](/guide/start/01-install-and-hello), or pick anything above.
