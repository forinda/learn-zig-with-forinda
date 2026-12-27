---
title: "Serving it over HTTP"
description: "Put the model behind a server and send each word as it is written. Server-sent events, one cache per reader, and the two buffers that have to be flushed or the streaming is for nothing."
group: "Engineer"
order: 1
step: 46-serving
---

# Serving it over HTTP

Everything so far has written to a terminal. This puts the model behind an HTTP server, so something else can ask
it for a story — and sends each word the moment it exists, which is what every assistant you have used does.

It builds on [the networking part](/guide/networking/58-http) of the course: the same `std.http.Server`, the same
`std.Io.Group` for handling more than one connection.

## Why send a word at a time

A story takes about as long as its words take. A reply that waits for all of them shows nothing for that whole
time and then everything at once.

Sent one at a time, the first word arrives after one word's work:

```text
  the first word                0.2 ms
  the whole story              14.5 ms
```

The total is the same. The waiting is not. The arithmetic is identical either way — `tell.fast` and the new
`Stream` write the same story, and a test asserts exactly that by running both from the same seed and comparing
the pieces. Streaming is a different *shape*, not a different model.

Server-sent events carry it: a response that stays open, one `data:` line per word, which is what a browser's
`EventSource` reads and what real assistant APIs send.

```text
GET /write?words=12&seed=5&start=Once+upon+a+time

data:  there

data:  were

data:  a

data:  h

data: ive
```

`h` and `ive` arriving separately is the tokenizer showing through: the model writes pieces, not words, and
"hive" is two of them.

## The two buffers

The first version flushed after every word and still did not stream. Measured from another program, by when each
`data:` line actually arrived:

<play-firstword />

At 127 words the first word arrived at **45.6 ms** — by which time most of the story was written.

There are two buffers between a word and the socket. `body.flush()` pushes the connection's writer out to the
socket, but the word was not in the connection's writer yet: it was still in the `BodyWriter`'s own buffer,
waiting for that to fill. Flushing the outer one while the word sits in the inner one does nothing at all.

```zig
try event(w, into.buffered());
try w.flush();     // the word, through the chunked framing, into the connection's writer
try body.flush();  // the connection's writer, out to the socket
```

With both, the first word lands in about **2 ms whatever the story's length** — 1.8 ms for 127 words, 2.4 ms for
20. That flat line is the whole point: one word's work is one word's work, and the reader should never wait for
more than that.

::: tip This is why the measurement was taken over a socket
In the program the first word was ready in 0.2 ms from the start, and that number was true and useless — it was
measuring the model, not the server. The bug only existed on the other side of a connection, so only a reader on
the other side of a connection could find it.
:::

## One model, many readers

The weights are read and never written, so every request uses the same ones. What a request cannot share is its
cache and its scratch arena, because those hold where *it* has got to.

```text
  one model   509,888 weights   4,079,104 bytes
  one reader's cache               655,360 bytes
```

It is tempting to stop there and say a reader costs a sixth of a model. That number is the easy one to count, and
it is wrong — it is the cache alone. A reader also brings a sampling buffer and a scratch arena for the graph it
builds word by word. The honest way to get the real figure is to hold several readers mid-story and watch the
server:

| readers at once | memory above idle | each |
|---|---|---|
| 1 | 2.6 MB | 2.6 MB |
| 4 | 10.1 MB | 2.5 MB |
| 8 | 15.9 MB | 2.0 MB |
| 16 | 29.0 MB | 1.8 MB |

About **1.8 to 2.6 MB a reader**, against a model of 3.9 MB. So a reader is nearer *half* a model than a sixth of
one — roughly three times what counting the cache suggested. The per-reader figure falls as readers are added
because some of it is the first request warming allocation that the rest reuse.

That is the number for deciding how many people a machine holds, and it was only available by measuring. The
cache is the part that is easy to reason about from the code, which is exactly why quoting it alone would have
been the comfortable mistake.

So what happens when several ask at once?

<play-atonce />

| at once | words a second | one story takes |
|---|---|---|
| 1 | 2,489 | 23.0 ms |
| 2 | 6,833 | 16.8 ms |
| 4 | 8,848 | 22.5 ms |
| 8 | **13,679** | 32.0 ms |
| 16 | 11,554 | 50.2 ms |

Up to eight, each extra reader buys throughput — the cores were not all busy. At sixteen, on six cores and twelve
threads, the throughput *falls* and the waiting keeps climbing. Past the machine everybody waits longer and less
gets done.

The useful number is not the largest throughput. It is the point where the waiting is still acceptable, and that
is a decision about readers rather than about the model.

## A server is not a program that ends

Every other mode in this project runs once and exits, so they all allocate from one arena and let the process
clean up. A server never exits, and that makes the same choice a leak.

The first version handed each request an arena built on the process arena. The request's own arena was freed at
the end — correctly, with a `defer` — but freeing to an arena frees nothing, so every story stayed in memory for
as long as the server ran. Four hundred requests, watching the process:

```text
  on the process arena      1,989 MB  →  2,406 MB  →  2,820 MB
  on a real allocator       1,989 MB  →  1,990 MB  →  1,990 MB
```

About 2 MB a request, for ever. The code looked right: the arena was the right shape, the `defer` was there, the
comment said "freed together when it ends". What was wrong was underneath it.

```zig
clients.concurrent(io, serve.handle, .{ io, std.heap.smp_allocator, &shared, stream, idle });
```

The weights still live on the process arena, allocated once and never freed, which is exactly right for them.
What changes is where a *request's* memory comes from.

::: tip The shape of this mistake
Nothing here was a bug in the usual sense: no wrong branch, no bad arithmetic, no failing test. An allocator that
is right for a program that ends is wrong for one that does not, and the code reads the same either way. It
showed up only by watching a running server's memory over hundreds of requests.
:::

## What the server refuses to do

A few decisions worth naming, because they are the ones that bite later:

- **A request that asks for too much is cut down, not refused.** `words=100000` gives a story of the longest the
  model can hold. Someone asking for ten thousand words did not read the limits; that is not an attack.
- **A connection that opens and says nothing gets thirty seconds.** Without that it holds a slot for ever.
- **A seed makes a story repeatable.** Without one, two people asking the same thing get different stories, from a
  counter rather than a clock — so the server's stories differ from each other and a whole run can still be
  replayed from its first seed.

## In the project

```sh
zig build run -Doptimize=ReleaseFast -- listen 8123   # the server, and a page to try it from
zig build run -Doptimize=ReleaseFast -- waiting 60    # the first word against the whole story
```

Then open `http://127.0.0.1:8123/` and watch the words arrive.

::: code-group
<<< @/code/projects/ai/steps/46-serving/src/serve.zig [serve.zig]
<<< @/code/projects/ai/steps/46-serving/src/stream.zig [stream.zig]
<<< @/code/projects/ai/steps/46-serving/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/engineer/46-serving) Quizzes on what you just read, a snippet to predict,
a bug to fix, and this step to build yourself.
:::
