---
title: "A live site"
description: "The browser side with the official Socket.IO client, pushing data the server notices rather than is told, text in the browser kept as text, and what a production Socket.IO server adds."
group: "Socket.IO and a web server"
order: 4
step: 63-live-site
---

# A live site

::: tip Part of a larger subject
These nine steps and five more — DNS, TLS 1.3, congestion control, HTTP/2 and QUIC, each written from its
specification — are laid out together in [Networking, end to end](/projects/protocols/).
:::

Everything is in place on the server: Engine.IO, Socket.IO, rooms. This step finishes the job from the browser's
side. The board's page uses the official Socket.IO client to watch any race by its seed, with everyone else watching
it, and shows a leaderboard that updates itself when someone wins a race in the game.

<img src="/shots/63-live-site.png" alt="The board's page: a race being watched by seed, the riders' bars, and the leaderboard below, updated live" width="720" height="560" />

## The client

The page loads the official client from its CDN and connects:

```html
<script src="https://cdn.socket.io/4.8.1/socket.io.min.js"
  integrity="sha384-mkQ3/7FUtcGyoppY6bz/PORYoGqOl7/aSUMn2ymDOJcapfS6PHqxhRTMh1RR0Q6+" crossorigin="anonymous"></script>
<script>
const socket = io({ transports: ["websocket"] });
</script>
```

The `integrity` attribute is the file's SHA-384 hash. The browser checks the download against it and refuses to run
anything else, so a compromised CDN can't put its own code on your page. Whenever a page loads a script from
somewhere it doesn't control, it should say exactly which script it expects.

`io()` with no address connects back to the server that sent the page. `transports: ["websocket"]` skips
long-polling, which this server doesn't speak. Everything else is the client's ordinary API, the one a JavaScript
developer would use against a Node.js server:

```js
const reply = await socket.emitWithAck("watch", seed); // 21["watch",7]   ->   31[{"room":"race:7","seed":7}]
socket.on("tick", (race) => draw(race));               // 42["tick",{"clock":12,"riders":[...]}]
socket.on("leaderboard", show);                        // pushed: no question asked
```

That's the test of a protocol implementation: a client written by someone else, who never saw your code, works
against it unchanged.

## Pushing what the server notices

The leaderboard changes when the **game**, a different program, finishes a race and writes to `tour.db`. Nothing
tells the board. So the board looks: a task checks the number of results every two seconds, and when it has changed,
sends the new leaderboard to everyone following it:

```zig
const now = results.count(shared.db) catch continue;
if (now == last) continue; // nothing new
last = now;
break :blk Board.load(arena_state.allocator(), shared.db) catch continue;
...
_ = shared.hub.to("leaderboard").emit("leaderboard", .{board}) catch {};
```

"Following" is a room. The `follow` event joins `leaderboard` and returns the board as it is now. The rule for
live data: **send the current state on joining, then changes**, so nobody waits two seconds for their first view.

Checking now and then is called **polling**, and it's the honest choice when you can't be told. If the game and the
board were one program, the game would emit when a race ended. Two programs could share a notification (a socket
between them, or SQLite's update hooks); polling one cheap `count(*)` every two seconds is simpler, and enough.

In a real browser, with the game finishing a race on Linker Loop while the page watched seed 7:

```text
status: watching race:7
board before: Flush: 1Compile Pass: Flush 1270s
board after: Buffer: 1Flush: 1Compile Pass: Flush 1270sLinker Loop: Buffer 1204s
```

## Text stays text, in the browser too

The server escapes names when it writes HTML ([HTTP](/guide/networking/58-http)). Over Socket.IO the names arrive as
JSON, and the page builds the HTML itself, so the same care moves to the browser. The page never puts a name into
`innerHTML`, only `textContent`, which is always text:

```js
const row = document.createElement("div");
row.textContent = r.name + " "; // a name, never markup
```

Wherever data meets markup, on the server or in the browser, it's escaped or set as text.

## What a production server adds

The board is a complete Socket.IO server for what it does, and small enough to read in an evening. Here's what the
Node.js reference server has that it doesn't, and why you might need each:

| Feature | Why |
|---|---|
| **long-polling** transport, and upgrading to WebSocket | some networks block WebSockets; the first connection works anywhere (this part's Stretch) |
| binary events (`5`, `6`) | sending files or bytes without base64 |
| namespaces with their own handlers | separate apps over one connection (`/admin`) |
| **adapters** (Redis and others) | rooms across several server processes: a broadcast reaches sockets on every machine |
| per-socket send queues, **backpressure** | a slow client buffers its own messages instead of slowing a room |
| authentication on connect | who is this socket? (the connect packet can carry a token) |
| TLS | usually a reverse proxy in front (nginx, Caddy) speaks HTTPS and passes WebSocket through |

Each is a protocol detail or a design you've now seen the shape of. The hard parts are the ones you've done: framing,
heartbeats, lifetimes across tasks, locks taken in one order, untrusted input parsed without crashing.

## What you built

Over twelve parts, a terminal game became this:

- a race simulation with riders, courses, chance and computer opponents (Parts 1–7);
- files, a JSON save, a binary format and a lexer (Part 8);
- a build with modules, generated code and releases for three systems (Part 9);
- SQLite, compiled from C and wrapped in Zig (Part 10);
- TCP, HTTP and WebSocket servers, written from the bytes up (Part 11);
- and a Socket.IO server that the official client talks to, broadcasting races to browsers (Part 12).

All of it in Zig, with no runtime, no garbage collector and no framework: every byte that crosses the network was
written by code you can read.

::: tip Try it
Run `zig build board`, open `http://127.0.0.1:8080/` in two windows, and watch the same seed in both. Then play a
race in the game (`zig build run`, in another terminal) and watch both windows' leaderboards change.
:::

## In the game

The page, with the client:

<<< @/code/steps/63-live-site/src/board/web.zig#page

the events, `follow` and `unwatch` new:

<<< @/code/steps/63-live-site/src/board/events.zig#events

and the task that pushes the leaderboard:

<<< @/code/steps/63-live-site/src/board/events.zig#push

The game's files (`events.zig`, `web.zig`, `hub.zig` and `main.zig` changed):

::: code-group
<<< @/code/steps/63-live-site/src/board/events.zig [board/events.zig]
<<< @/code/steps/63-live-site/src/board/web.zig [board/web.zig]
<<< @/code/steps/63-live-site/src/board/sio/hub.zig [board/sio/hub.zig]
<<< @/code/steps/63-live-site/src/board/main.zig [board/main.zig]
<<< @/code/steps/63-live-site/src/board/races.zig [board/races.zig]
<<< @/code/steps/63-live-site/src/board/sio/socket.zig [board/sio/socket.zig]
<<< @/code/steps/63-live-site/src/board/sio/packet.zig [board/sio/packet.zig]
<<< @/code/steps/63-live-site/src/board/sio/engine.zig [board/sio/engine.zig]
<<< @/code/steps/63-live-site/src/board/ws.zig [board/ws.zig]
<<< @/code/steps/63-live-site/src/board/http.zig [board/http.zig]
<<< @/code/steps/63-live-site/src/board/protocol.zig [board/protocol.zig]
<<< @/code/steps/63-live-site/build.zig [build.zig]
<<< @/code/steps/63-live-site/src/net/ip.zig [net/ip.zig]
<<< @/code/steps/63-live-site/src/netinfo.zig [netinfo.zig]
<<< @/code/steps/63-live-site/src/main.zig [main.zig]
<<< @/code/steps/63-live-site/src/sim/root.zig [sim/root.zig]
<<< @/code/steps/63-live-site/src/sim/results.zig [sim/results.zig]
<<< @/code/steps/63-live-site/src/sim/db.zig [sim/db.zig]
<<< @/code/steps/63-live-site/src/sim/race.zig [sim/race.zig]
<<< @/code/steps/63-live-site/src/sim/sim.zig [sim/sim.zig]
<<< @/code/steps/63-live-site/src/sim/course.zig [sim/course.zig]
<<< @/code/steps/63-live-site/src/sim/course_format.zig [sim/course_format.zig]
<<< @/code/steps/63-live-site/src/sim/course_files.zig [sim/course_files.zig]
<<< @/code/steps/63-live-site/src/sim/pace.zig [sim/pace.zig]
<<< @/code/steps/63-live-site/src/sim/best.zig [sim/best.zig]
<<< @/code/steps/63-live-site/src/sim/save.zig [sim/save.zig]
<<< @/code/steps/63-live-site/src/sim/season.zig [sim/season.zig]
<<< @/code/steps/63-live-site/src/sim/field.zig [sim/field.zig]
<<< @/code/steps/63-live-site/src/sim/text.zig [sim/text.zig]
<<< @/code/steps/63-live-site/src/sim/map.zig [sim/map.zig]
<<< @/code/steps/63-live-site/src/stats.zig [stats.zig]
<<< @/code/steps/63-live-site/src/loop.zig [loop.zig]
<<< @/code/steps/63-live-site/src/keys.zig [keys.zig]
<<< @/code/steps/63-live-site/src/terminal.zig [terminal.zig]
<<< @/code/steps/63-live-site/src/screen.zig [screen.zig]
<<< @/code/steps/63-live-site/src/road.zig [road.zig]
<<< @/code/steps/63-live-site/src/input.zig [input.zig]
<<< @/code/steps/63-live-site/src/c/c.h [c/c.h]
<<< @/code/steps/63-live-site/src/c/pace.h [c/pace.h]
<<< @/code/steps/63-live-site/src/c/pace.c [c/pace.c]
<<< @/code/steps/63-live-site/tools/gen_courses.zig [tools/gen_courses.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/diffs/63-live-site.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/socket-io/63-a-live-site) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
