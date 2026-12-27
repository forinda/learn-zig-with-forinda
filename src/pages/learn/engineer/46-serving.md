---
title: "Serving it over HTTP"
description: "Check your understanding of streaming a model's words over HTTP: what streaming changes and what it does not, the two buffers, one cache per reader, and reading a saturation curve."
group: "Engineer"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 35
step: 46-serving
competency: "I can serve a model over HTTP, stream its words, and say how many readers one machine holds"
---

# Serving it over HTTP

Read [the step](/ai/engineer/46-serving) first. These questions are about what streaming changes, the buffering
that defeats it, and what a second reader actually costs.

## Recall

::: quiz Streaming the words instead of sending the finished story changes which of these?
- [x] When the first word arrives — about 2 ms instead of after the whole story — and nothing else: the total time and the story itself are identical
- [ ] The total time, which falls because the words overlap
- [ ] The story, which differs because the model sees its own output sooner
- [ ] The memory one reader needs

A test pins this down by writing the same story both ways from the same seed and comparing the pieces. Streaming
is a different shape, not different arithmetic.
:::

::: quiz The server flushed after every word and still did not stream. Why?
- [x] There are two buffers between a word and the socket; `body.flush()` empties the outer one, and the word was still in the `BodyWriter`'s own buffer waiting for that to fill
- [ ] Nagle's algorithm held the small writes back until an acknowledgement
- [ ] `EventSource` collects events and delivers them together
- [ ] The chunked encoding requires a minimum chunk size

Flushing the outer buffer while the word sits in the inner one does nothing at all. Both have to be emptied.
:::

::: quiz In the program the first word was ready 0.2 ms after the request. Why did that number not find the bug?
- [x] It measured the model, not the server — the bug only existed on the other side of a connection, so only a reader there could see it
- [ ] 0.2 ms is too small to measure reliably
- [ ] The in-process path uses a different writer with no buffering
- [ ] It was measured in a debug build

A true number about the wrong thing. The same shape as the judge's thresholds in step 45: measured carefully, and
describing something other than the question being asked.
:::

::: quiz One reader's cache is 655,360 bytes against a model of 4,079,104. Why is "a reader costs a sixth of a model" the wrong thing to tell someone sizing a machine?
- [x] The cache is only the part that is easy to count; measured with readers mid-story, each costs 1.8 to 2.6 MB — nearer half a model than a sixth
- [ ] It is right, but the weights also have to be copied per reader
- [ ] The cache is shared between readers, so the real cost is lower
- [ ] Sizing should use the idle memory instead

A reader also brings a sampling buffer and a scratch arena for the graph it builds word by word. The cache is the
number you can reach from the code, which is what makes quoting it alone the comfortable mistake: it is about
three times too small, and it is the figure that decides how many people a machine holds.
:::

## Predict

::: quiz Throughput rises to 13,679 words a second at eight readers and falls to 11,554 at sixteen, on six cores. What is happening, and what is the right number to pick?
- [x] Past the machine's capacity everybody waits longer and less gets done in total, so the number to pick is the largest count whose waiting is still acceptable — a decision about readers, not about the model
- [ ] The model becomes less accurate under load
- [ ] The cache starts missing, so each word costs more
- [ ] Sixteen readers exceed the socket backlog and some are dropped

Choosing the peak of the throughput curve gives everyone the slowest acceptable experience. The curve tells you
where the ceiling is; what to do about it is a product decision.
:::

## Fix it

A handler writes each word and flushes:

```zig
var word_buf: [256]u8 = undefined;
for (0..asked.words) |_| {
    const piece = (try stream.word()) orelse break;
    var into: std.Io.Writer = .fixed(&word_buf);
    shared.tokenizer.decode(&into, &.{piece}) catch continue;
    try event(w, into.buffered());
    try w.flush();
    try body.flush();
}
try body.end();
```

::: quiz The cache and scratch arena are created outside this loop, one per request. What breaks if they are shared between requests instead, to save memory?
- [x] The cache holds where one story has got to, so two readers sharing it would write into each other's stories — and the words each receives would depend on what the other asked for
- [ ] Nothing: the cache is read-only, like the weights
- [ ] The second reader would get the first reader's story exactly
- [ ] It would work but be slower, because of contention

The weights can be shared precisely because nothing writes to them. The cache is the opposite: it is written on
every word, and it is the reader's own position in its own story.
:::

::: quiz Each request builds its own arena and frees it with a `defer`. Memory still grew by about 2 MB a request, for ever. Why?
- [x] The request's arena was built on the *process* arena, and freeing to an arena frees nothing — so the memory was returned to something that never gives it back
- [ ] The `defer` ran before the response finished, so the arena was still in use
- [ ] The cache was shared between requests and grew with each one
- [ ] Server-sent events keep the connection open, so its memory cannot be freed

Nothing here is a bug in the usual sense: no wrong branch, no bad arithmetic, no failing test. An allocator that
is right for a program that ends is wrong for one that does not, and the code reads the same either way. Four
hundred requests took the process from 1,989 MB to 2,820 MB; on a real allocator it ended at 1,990 MB.
:::

## Build it

### Exercise

Build the step: the streaming type, the server, and the two measurements.

Write the test that compares streaming against the whole-story path *first*. It is the one that tells you whether
you have changed the shape or the arithmetic, and it is cheap: same seed, same model, compare the pieces.

Then measure from outside the program. A number taken in-process will tell you the model is fast and nothing about
whether the server streams.

```sh
zig build test --summary all
zig build run -Doptimize=ReleaseFast -- waiting 60
zig build run -Doptimize=ReleaseFast -- listen 8123
```

And once it is running, watch it while you use it. A few hundred requests and a look at the process's memory is
the only thing that would have caught the allocator:

```sh
for i in $(seq 1 200); do curl -sN "http://127.0.0.1:8123/write?words=100&seed=$i" > /dev/null; done
grep VmRSS /proc/$(pgrep -f 'ai listen')/status
```

## Stretch

The server handles each connection on its own and the model is the bottleneck. Three things worth trying, in
rising order of how much they change:

- **Queue instead of thrash.** At sixteen readers throughput fell. Accept every connection but let only *n*
  stories run at a time, and make the rest wait their turn. Does total throughput hold up, and what does it do to
  the slowest reader's wait? Pick `n` from the curve before you run it, then check.
- **Stop when the reader leaves.** A reader who closes the tab halfway leaves the server writing words nobody will
  read. Notice the closed connection and stop the stream. Measure what that saves when half the readers leave
  early.
- **Serve the four-bit model.** [Step 44](/ai/assistant/44-quantising) made the weights 12.8 times smaller for
  0.286 nats. Serve those instead and measure both: how many more readers fit, and whether anyone can tell from
  the stories. Say in advance what difference in the text would make you refuse the trade.
