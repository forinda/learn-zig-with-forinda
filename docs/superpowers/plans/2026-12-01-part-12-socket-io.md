# Part 12: Socket.IO and a Web Server Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (Felix: in-session, no subagents). Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The capstone. The board grows a Socket.IO server, written from the protocol's specification: Engine.IO v4
(open, heartbeat, messages) over the WebSocket of Part 11, Socket.IO v5 packets (connect, events, acknowledgements,
namespaces), rooms that many browsers share, and a page using the **official** Socket.IO JavaScript client to watch
races live and see the leaderboard change. Comptime and generics are taught here, where they earn their place: a
generic `emit` and event handlers dispatched by name.

**Architecture:** As before: guide pages `src/pages/guide/socket-io/60-..63-*.md`, lessons
`src/pages/learn/socket-io/60-..63-*.md` (Stretch in 63), code steps `code/steps/60-..63-`. New files in
`src/board/sio/`: `engine.zig` (Engine.IO), `packet.zig` (Socket.IO packets), `socket.zig` (a connected socket, emit,
handlers), `hub.zig` (rooms and broadcasting). The WebSocket code from step 59 is reused unchanged.

**Spec:** docs/superpowers/specs/2026-11-28-course-design.md ("12 Socket.IO and a web server (capstone)": Engine.IO v4
packets and transports, Socket.IO v5 packets (events, acknowledgements, namespaces, rooms), JSON with std.json, a
generic encoder with comptime (`inline for`, `inline else`, `@typeInfo`), a web server serving a page that watches the
race live, protocol tests (round trips, seeded fuzzing)).

## Global Constraints

- Zig 0.17.0; `check-steps` on three systems; every snippet and output run for real.
- Compatibility is checked against the real thing: socket.io-client 4.8.4 (and the reference server, socket.io 4, for
  capturing wire examples), in Node, locally. Zig tests use a hand-written client so CI needs no Node packages.
- WebSocket transport only (the client is created with `transports: ["websocket"]`); HTTP long-polling is explained,
  not implemented (the Stretch).
- Zig blocks ≤ 15 lines; no AI attribution.

## Verified facts (planning probe, reference server socket.io 4, websocket transport)

```text
server: 0{"sid":"a0oLaiyAC3k4iv5VAAAA","upgrades":[],"pingInterval":300,"pingTimeout":200,"maxPayload":1000000}
client: 40
server: 40{"sid":"lsu5i_hgOU0PnGMwAAAA"}
client: 421["start",{"seed":7}]
client: 40/admin,
server: 42["hello",{"riders":8}]
server: 431[{"ok":true,"seed":7}]
server: 40/admin,{"sid":"LYaj1GCPOAmOIsTnAAAB"}
server: 42/admin,["hi","admin"]
server: 2
client: 3
```

- The handshake is `GET /socket.io/?EIO=4&transport=websocket`; Engine.IO packet types are one digit (0 open,
  1 close, 2 ping, 3 pong, 4 message); a Socket.IO packet rides inside a message (`4` + `0`/`1`/`2`/`3`/`4` + optional
  `/namespace,` + optional ack id + JSON).
- The server pings every `pingInterval`; a client that hasn't ponged within `pingTimeout` after is gone.

## Review Focus

1. A client that stops answering pings is dropped, and its rooms forget it (no broadcasts into a dead socket).
2. Two tasks writing to one connection (a broadcast and an ack) never interleave frames: one writer lock per socket.
3. Malformed packets (bad type digit, unterminated namespace, an ack id of 40 digits, JSON that isn't an array):
   an error for that packet, never a crash: seeded fuzzing over the decoder.
4. An event the server doesn't handle, or handler arguments of the wrong JSON shape: ignored with a note, the
   connection stays.
5. A room whose last viewer leaves stops its race.

---

### Task 1: Code steps 60–63

- **60-engine-io** — `/socket.io/?EIO=4&transport=websocket` upgrades (the step-59 handshake), then Engine.IO: the open
  packet (a random sid, the intervals), a heartbeat task (`2` every interval, close if no `3` in time), message
  packets handed to a callback; one write mutex per connection. Tests: open packet shape; ping/pong keeps it open; no
  pong closes it (short intervals); the real client connects (manual check, recorded on the page).
- **61-socket-io-packets** — `packet.zig`: parse and encode every Socket.IO packet type with namespaces and ack ids;
  binary packets refused; `socket.zig`: connect to `/` (and refuse unknown namespaces with CONNECT_ERROR), a generic
  `emit(name, value: anytype)` (std.json), and handlers in a struct dispatched by event name at comptime (`inline for`
  over the struct's functions, arguments parsed into their parameter types), acks answered. Tests: the captured
  frames above round-trip; dispatch reaches the right handler; wrong-shaped arguments are refused; fuzzing (seeded
  random and mutated packets) never crashes.
- **62-rooms** — `hub.zig`: rooms (`join`, `leave`, `to(room).emit`), a race per room run by a task while the room has
  viewers; the client emits `watch` with `{seed}` and an ack, joins `race:<seed>`, gets `tick` and `finish` events.
  Tests: two sockets in a room both get a broadcast; leaving stops delivery; the last leaver stops the race.
- **63-live-site** — the page at `/` uses socket.io-client from a CDN: a seed box, Watch, the riders moving, and a
  leaderboard pushed as `leaderboard` events when results change (the board checks the database's row count each few
  seconds). Tests: the leaderboard event on a change; the page is served. Real-client check with socket.io-client.

### Task 2: Guide pages 60–63

`60-engine-io.md` (what Socket.IO is and why two layers, reading a spec, Engine.IO packets, sids, heartbeats, one
writer per connection, transports: polling vs WebSocket), `61-socket-io-packets.md` (packet grammar, namespaces, ack
ids, comptime and generics: `anytype`, `@typeInfo`, `inline for` over declarations, `@field`, type functions, a
dispatcher built at compile time), `62-rooms-and-broadcasting.md` (rooms as sets, broadcasting with per-socket locks,
the lifetime of a room's race), `63-a-live-site.md` (the browser side with the official client, pushing data, fuzz
testing a protocol, what a production server adds).

### Task 3: Lessons 60–63

Competencies (course.ts): 60, 61 "I can implement a real protocol from its specification"; 61 also teaches comptime but
the lesson's competency is the protocol one, and 62 "I can write generic code with comptime" (the hub's generic
`to(room).emit`), 63 "I can build a web server that pushes live updates to browsers". Exercises: 60 a configurable
heartbeat; 61 a `/admin` namespace; 62 `leave` and a room count; 63 a chat box per race room. Stretch (63): HTTP
long-polling as a second transport.

### Task 4: Art

public/art/agama-live.svg: Agama with a browser window showing the race.

### Task 5: Check and PR

All checks; a real-client run with socket.io-client recorded; self-review against the Review Focus; PR with rulings.
