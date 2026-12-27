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
  one reader   81,920 numbers     655,360 bytes of cache
```

A second reader costs **16.1% of the model**, not another model. That is the number that decides how many people a
box can serve, and it is worth knowing it is not negligible: ten readers is another two models' worth of memory.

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
