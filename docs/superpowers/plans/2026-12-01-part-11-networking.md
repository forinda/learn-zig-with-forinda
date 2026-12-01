# Part 11: Networking Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (Felix: in-session, no subagents). Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A third program, `board`, a results server: first a line protocol over TCP, then many clients at once with
timeouts, then HTTP (by hand, then `std.http.Server`) serving the leaderboard as a web page, then WebSocket frames by
hand, so a browser can watch a race live. Light: one server, a handful of routes, one live view.

**Architecture:** As Parts 6–10: guide pages `src/pages/guide/networking/55-..58-*.md`, lessons
`src/pages/learn/networking/55-..58-*.md` (Stretch in 58), code steps `code/steps/55-..58-`. `src/board/` holds the
server's files; it imports `sim` like `stats` does. `zig build board` runs it; `zig build run` stays the game.

**Spec:** docs/superpowers/specs/2026-11-28-course-design.md ("11 Networking": TCP with std.Io.net, many clients,
Group, Select for timeouts, cancellation, HTTP/1.1 by hand then std.http.Server, WebSocket by hand: SHA-1, base64,
frames with bitwise operators, masks, byte order, packed struct). Sets up Part 12 (Socket.IO).

## Global Constraints

- Zig 0.17.0; `check-steps` on three systems; every snippet and output run for real.
- Tests never use fixed ports: they listen on port 0 (the system picks) on 127.0.0.1, and connect to what they got.
- The server binds 127.0.0.1 by default (`-- --port 7171`); nothing listens on all interfaces unless asked.
- Zig blocks ≤ 15 lines; no AI attribution.

## Verified 0.17 facts (planning probe)

- `std.Io.net.IpAddress.parse("127.0.0.1", 0)`, `addr.listen(io, .{ .reuse_address = true })`,
  `server.socket.address.getPort()`, `server.accept(io)` → `Stream`; `addr.connect(io, .{ .mode = .stream })`;
  `stream.reader(io, &buf).interface`, `.writer(...)`, `stream.close(io)`.
- `var group: std.Io.Group = .init; group.concurrent(io, f, .{...})`, `defer group.cancel(io)`;
  `io.concurrent(f, .{...})` → a future with `.cancel(io)`; cancelled accept loops end cleanly.
- `std.Io.Select(U)`: `.init(io, &buf)`, `.async(.field, f, args)`, `await()` → the first result; `cancel()` returns
  `?U` (drain with `while (sel.cancel()) |_| {}`). A read raced against `io.sleep` is a timeout.
- `std.Io.Mutex`: `lock(io)` (cancelable), `unlock(io)`. Io.Threaded runs concurrent tasks on threads: the shared
  SQLite handle (built THREADSAFE=0) needs one.
- `std.http.Server.init(&reader.interface, &writer.interface)`, `receiveHead()` (`HttpHeadersInvalid` on garbage),
  `req.head.method/target`, `req.iterateHeaders()`, `req.respond(body, .{ .extra_headers = ... })`; std also has
  `respondWebSocket` (mentioned after doing it by hand).
- `Sha1` of key ++ GUID, base64 → `s3pPLMBiTxaQ9kYGzzhZRbK+xOo=` for the RFC 6455 example key.
- `packed struct(u8) { opcode: u4, rsv: u3, fin: bool }` from `0x81` → fin true, opcode 1.

## Review Focus

1. A client that connects and says nothing is dropped after the timeout; it can't hold the server.
2. A request line or frame longer than the buffer, or a frame claiming a huge length: refused, never allocated.
3. A client that disconnects mid-line or mid-frame: that connection ends, the server keeps serving others.
4. Two clients at once using the database: the mutex serialises them (a test with concurrent clients).
5. Unmasked frames from a client and unknown opcodes are refused (the protocol requires masking).

---

### Task 1: Code steps 55–58

- **55-tcp** — `src/board/main.zig` + `protocol.zig`: a line protocol (`top <course>`, `wins`, `quit`, `help`) over
  TCP, one client at a time; replies from the results database. Tests: `handleLine` on a `:memory:` database; a real
  loopback round trip on port 0.
- **56-many-clients** — `Group.concurrent` per client; an idle timeout (`Select`: the next line or 30 s); a `Mutex`
  around the database; clean shutdown on cancel. Tests: two clients at once; a silent client is dropped (short timeout
  in the test); the server's task cancels cleanly.
- **57-http** — the same port speaks HTTP: `GET /` (the leaderboard as an HTML page), `GET /leaderboard.json`; a
  request line and headers parsed by hand (`http.zig`, tested), then served with `std.http.Server`; 404 and 400.
  Tests: the parser on good and bad input; a real request on port 0.
- **58-websocket** — `GET /live` upgrades to WebSocket: the handshake by hand (SHA-1, base64), frames by hand
  (`ws.zig`: a `packed struct` header, 7/16/64-bit lengths, masking); the server runs a seeded race at 10x speed and
  sends each second's positions as a text frame; the page at `/` draws them. Tests: accept key (RFC example);
  encode/decode frames of each length form; unmasked client frame refused; a full upgrade on port 0.

### Task 2: Guide pages 55–58

`55-tcp-sockets.md` (addresses and ports, listen/accept/connect, streams are readers and writers, framing: lines,
partial reads, a protocol), `56-many-clients.md` (Io tasks, Group, futures, Select and timeouts, cancellation, shared
state and a Mutex), `57-http.md` (what HTTP is, request/response, parsing by hand, std.http.Server, status codes),
`58-websocket.md` (upgrade, the handshake, frames bit by bit, masking, byte order; std's respondWebSocket).

### Task 3: Lessons 55–58

Competencies: 55–56 "I can serve many clients at once over TCP"; 57–58 "I can read and write a binary protocol: byte
order, bit fields and framing". Exercises: 55 a `best <rider>` command; 56 a limit of 8 clients (the 9th gets
"busy"); 57 `GET /rider/<name>`; 58 ping/pong frames. Stretch (58): the browser picks the seed.

### Task 4: Art

public/art/agama-network.svg: Agama with a laptop and connection lines.

### Task 5: Check and PR

All checks; self-review against the Review Focus; PR with rulings.

## Decided (Felix, 2026-12-01): networks underneath first

Felix: "add osi in the course, networking and ips and subnets ... basics of networks and packet flows, with supporting
concepts and how knowing how to program at these levels can be important". A new first page, **55 How networks work**
(OSI and TCP/IP layers, encapsulation, IPv4 addresses as 32-bit numbers, subnets and CIDR, routing and ARP, private
ranges and NAT, ports, TCP vs UDP and the handshake, refused vs timeout, an IPv4 header and its checksum decoded by
hand, why program at these levels). Its step adds `src/net/ip.zig` (a `net` module) and a `netinfo` program, carried
into the later steps. The TCP, many-clients, HTTP and WebSocket steps above become 56-59.
