# Networking protocols Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add the five networking topics the site is missing — DNS, TLS 1.3, congestion control, HTTP/2 and QUIC stream multiplexing — as a seventh project track, and present all fourteen networking steps as one course.

**Architecture:** One program that accretes across five steps under `code/projects/net/steps/`, in the shape every other project track uses: a resolver, then TLS over a connection to what it resolved, then the congestion behaviour beneath that, then HTTP/2 over it, then QUIC's multiplexing. Each step carries a concept page under `src/pages/projects/protocols/` and a lesson under `src/pages/learn/protocols/`. The nine existing networking steps stay where they are, in the language track's cumulative program, and a hub ties all fourteen together.

**Tech Stack:** Zig 0.17.0, std only (`std.crypto` for TLS primitives, `std.Io.net` for sockets); clarusjs 0.42.0 for the pages.

**Spec:** `docs/superpowers/specs/2026-12-28-networking-protocols-design.md`

## Global Constraints

- Zig 0.17.0. std only; no dependency may be added to any `build.zig.zon`.
- Every step must pass `zig build`, `zig build test` **and** `zig build run`. `scripts/check-steps.ts:55` runs all three; `run` must exit 0 with **non-empty stdout**, taking no input.
- `zig build run` must be short, self-terminating and must not touch the network. Anything slow or listening goes behind its own named build step, as `code/steps/63-live-site/build.zig:28-38` does with `board`.
- CI runs `check-steps` on ubuntu-latest, macos-15 **and** windows-latest. No test may depend on the internet, on UDP, or on wall-clock timing.
- Captured protocol bytes live under the step's `src/` as fixtures, because `scripts/diff-steps.ts:15` only compares `build.zig`, `build.zig.zon`, `src`, `courses`, `tools`, `packages`, `riders`, `guest`, `README.md`, `.github`.
- Each step changes the one before it by its own concept and nothing else (`CONTRIBUTING.md:12-13`).
- Track title: **"Protocols from scratch"**, slug `protocols`, code `net`. It must not collide with the Guide's "Networking" or "Socket.IO and a web server" (`tests/rules.ts:57`).
- The `projects` order in `src/course.ts` and in `src/groups.ts` must match exactly (`tests/pages.test.ts:22-27`); the new track is appended last.
- `buildsOn: ['networking', 'memory', 'structure']` — part slugs only (`tests/pages.test.ts:28`).
- The two competencies, used verbatim in lessons (`tests/rules.ts:124`):
  - `I can implement a network protocol from its specification`
  - `I can explain why a protocol is shaped the way it is, and measure it`
- Page `description` at most 200 characters. Zig blocks in pages at most 15 lines (`tests/rules.ts:62-65`).
- A project page's last `##` is `## In the project`, containing `<<< @/code/projects/net/steps/<step>/` (`rules.ts:86-88`); its last `/learn/` link is its own lesson (`rules.ts:93-97`).
- A lesson's `##` headings are exactly `Recall`, `Predict`, `Fix it`, `Build it`, plus `Stretch` on the last lesson of the group only; at least three `::: quiz`; a quiz in both Predict and Fix it; `zig build test` and `### Exercise` in Build it (`rules.ts:108-115,152-168`).
- Prose: no "simply" or "just" (`CONTRIBUTING.md:52-65`). Claims are checked by numbers the program actually printed.
- After every task: `pnpm check`, `pnpm test`, `pnpm diffs && node scripts/diff-steps.ts --check`, and `zig build && zig build test && zig build run` in the touched step must all pass before the commit.

## Review Focus

Inputs the spec implies but no task's own tests would otherwise exercise, most likely to bite first:

1. **A DNS response whose name compression points in a loop** — a hostile or corrupt packet must not hang the resolver. Pinned in Task 1.
2. **A DNS response whose answer count exceeds the bytes present** — a truncated or lying packet must error, not read past the buffer. Pinned in Task 1.
3. **A TLS record claiming a length longer than the record received** — must be refused, since `max_ciphertext_record_len` exists precisely because this is attacker-controlled. Pinned in Task 2.
4. **An HPACK dynamic-table index that was never inserted** — a stream must fail cleanly rather than read an empty slot. Pinned in Task 4.
5. **A QUIC stream frame whose offset leaves a gap** — data arriving out of order must be held, not delivered early, since not doing so is the bug the step exists to show. Pinned in Task 5.

---

### Task 1: The resolver, the track, and its first pages

**Files:**
- Create: `code/projects/net/steps/01-dns/build.zig`, `build.zig.zon`, `src/main.zig`, `src/dns.zig`, `src/fixtures.zig`
- Create: `src/pages/projects/protocols/01-dns.md`, `src/pages/learn/protocols/01-dns.md`
- Create: `public/art/agama-protocols.svg`
- Modify: `src/course.ts` (append to `projects`), `src/groups.ts` (append to `projects`), `src/layouts/home-layout.tscl` (counts)
- Test: the `test` blocks in `src/dns.zig`

**Interfaces:**
- Consumes: nothing.
- Produces: `dns.Question{ name: []const u8, kind: Kind }`; `dns.Kind = enum { a, aaaa, cname, mx }`; `dns.Record{ name, kind, ttl: u32, data: Data }`; `dns.Message{ answers: []Record, truncated: bool }`; `dns.build(allocator, Question, id: u16) ![]u8`; `dns.parse(allocator, bytes: []const u8) !Message`; `dns.Cache` with `get(name, Kind) ?Record` and `put(Record, now_s: i64)`.

- [ ] **Step 1: Write the failing tests in `src/dns.zig`**

```zig
test "a question is built with one entry and the name in labels"      // build() emits 12-byte header, qdcount 1, "www.example.com" as 3www7example3com0
test "an answer is read back with its address and ttl"                // parse(fixtures.a_response) gives one Record, kind .a, ttl 3600, data 93.184.216.34
test "a compressed name is followed to where it points"               // fixtures.compressed_response resolves the pointer to the full name
test "a name that points to itself is an error, not a hang"           // parse(fixtures.looping_pointer) returns error.BadName  [Review Focus 1]
test "an answer count larger than the packet is an error"             // parse(fixtures.lying_count) returns error.Truncated  [Review Focus 2]
test "the truncation bit is reported so the caller can use TCP"       // parse(fixtures.truncated_response).truncated == true
test "a cached record is gone once its ttl has passed"                // put(ttl 60, now 0); get at now 61 is null
```

`src/fixtures.zig` holds each packet as a `pub const [_]u8` byte array, with a comment naming what it is. Build the looping and lying ones by hand from the real one.

- [ ] **Step 2: Run the tests to verify they fail**

Run: `cd code/projects/net/steps/01-dns && zig build test`
Expected: FAIL — `dns.zig` does not exist yet.

- [ ] **Step 3: Implement `src/dns.zig`**

Name decompression must bound its pointer hops (std's own `expand` detects loops; this is the behaviour to match). Use `std.mem.readInt` with `.big` for the header fields.

- [ ] **Step 4: Implement `src/main.zig` so `zig build run` prints without the network**

It resolves nothing live: it parses the bundled fixture and prints the question, the answers with their TTLs, and the cache hit that follows. Must exit 0 with output.

- [ ] **Step 5: Run all three gates**

Run: `zig build && zig build test && zig build run`
Expected: all pass; `run` prints the parsed answer.

- [ ] **Step 6: Declare the track**

In `src/course.ts`, append to `projects`: `slug: 'protocols'`, `code: 'net'`, `title: 'Protocols from scratch'`, a summary under 200 characters, `art: '/art/agama-protocols.svg'`, the `buildsOn` and `competencies` from Global Constraints. In `src/groups.ts`, append `{ title: 'Protocols from scratch', icon: 'message' }` to its `projects` array — same position in both.

- [ ] **Step 7: Draw `public/art/agama-protocols.svg`**

Hand-drawn SVG in the style of the existing ones, with Agama the lizard. `agama-network.svg` is taken by part 11, so this is a new drawing.

- [ ] **Step 8: Write the two pages**

`src/pages/projects/protocols/01-dns.md` with `group: "Protocols from scratch"`, `order: 1`, `step: 01-dns`, ending in `## In the project` with `<<< @/code/projects/net/steps/01-dns/`. It must say why the step does not call `std.Io.net.HostName.lookup`: std's `DnsRecord` covers only `A`, `CNAME` and `AAAA`, with no MX, no TTL and no truncation fallback. The lesson `src/pages/learn/protocols/01-dns.md` carries `competency: "I can implement a network protocol from its specification"` and the four required headings.

- [ ] **Step 9: Update the home page counts**

In `src/layouts/home-layout.tscl`: `6 projects, 35 steps` → `7 projects, 36 steps`; `199 lessons` → `200 lessons`; the "199 of them, across the language, the projects and the AI" sentence → `200`; and "six projects" → "seven projects" there, in `README.md:80` and in `src/pages/learn/index.md:3`.

- [ ] **Step 10: Run the full suite**

Run: `pnpm check && pnpm test && pnpm diffs && node scripts/diff-steps.ts --check`
Expected: no errors; 35+ tests pass; diffs clean.

- [ ] **Step 11: Commit**

```bash
git add code/projects/net src/pages/projects/protocols src/pages/learn/protocols public/art/agama-protocols.svg src/course.ts src/groups.ts src/layouts/home-layout.tscl README.md src/pages/learn/index.md
git commit -m "feat(net): a resolver, and the track it starts"
```

---

### Task 2: TLS 1.3

**Files:**
- Create: `code/projects/net/steps/02-tls/` (copy of `01-dns`, plus `src/tls.zig`)
- Create: `src/pages/projects/protocols/02-tls.md`, `src/pages/learn/protocols/02-tls.md`
- Modify: `src/layouts/home-layout.tscl` (37 steps, 201 lessons)
- Test: the `test` blocks in `src/tls.zig`

**Interfaces:**
- Consumes: Task 1's `dns` module, unchanged.
- Produces: `tls.Keys{ client_key, server_key, client_iv, server_iv }`; `tls.schedule(shared_secret, transcript_hash) Keys`; `tls.Record{ kind: ContentType, body: []const u8 }`; `tls.readRecord(bytes) !Record`; `tls.seal(Keys, seq: u64, plain) ![]u8`; `tls.open(Keys, seq: u64, sealed) ![]u8`.

- [ ] **Step 1: Write the failing tests in `src/tls.zig`**

```zig
test "the key schedule matches the vector in RFC 8448"        // schedule() over the RFC's shared secret gives its client_key and server_key
test "a sealed record opens to what went in"                  // open(seal(m)) == m, for a 100-byte m
test "a record claiming more bytes than arrived is refused"   // readRecord(short) returns error.Incomplete  [Review Focus 3]
test "a record longer than the maximum is refused"            // readRecord(len = max_ciphertext_record_len + 1) returns error.RecordTooBig
test "a sealed record opened with the wrong sequence fails"   // open(seal(m, seq 0), seq 1) returns error.AuthenticationFailed
```

Use `std.crypto.dh.X25519`, `std.crypto.aead.aes_gcm.Aes128Gcm`, `std.crypto.kdf.hkdf`, `std.crypto.hash.sha2.Sha256`, and `std.crypto.Certificate` for the chain. RFC 8448's published vectors are the source for the first test.

- [ ] **Step 2: Run the tests to verify they fail**

Run: `cd code/projects/net/steps/02-tls && zig build test`
Expected: FAIL — `tls.zig` does not exist yet.

- [ ] **Step 3: Implement `src/tls.zig`**

The handshake state machine and record layer are ours; the cryptography is std's. No key material is generated from anything but `std.crypto.random`.

- [ ] **Step 4: Extend `src/main.zig`**

Adds a mode that runs the handshake against the bundled transcript and prints the derived keys' fingerprints and a round-tripped record. Still no network, still exits.

- [ ] **Step 5: Run all three gates**

Run: `zig build && zig build test && zig build run`
Expected: all pass.

- [ ] **Step 6: Write the two pages**

The concept page must state plainly, not in a footnote, that this must never terminate real traffic, and why: `std.crypto.tls` ships a `Client` and no server, so the state machine here is unaudited. `order: 2`, `step: 02-tls`.

- [ ] **Step 7: Update counts, run the full suite, commit**

Run: `pnpm check && pnpm test && pnpm diffs && node scripts/diff-steps.ts --check`

```bash
git add code/projects/net/steps/02-tls src/pages/projects/protocols/02-tls.md src/pages/learn/protocols/02-tls.md src/layouts/home-layout.tscl
git commit -m "feat(net): a TLS 1.3 handshake on std's primitives"
```

---

### Task 3: Congestion control and retransmission

**Files:**
- Create: `code/projects/net/steps/03-congestion/` (copy of `02-tls`, plus `src/link.zig`, `src/congestion.zig`)
- Create: `src/pages/projects/protocols/03-congestion.md`, `src/pages/learn/protocols/03-congestion.md`
- Modify: `src/layouts/home-layout.tscl` (38 steps, 202 lessons)
- Test: the `test` blocks in `src/congestion.zig`

**Interfaces:**
- Consumes: nothing from earlier steps; this one sits beneath them.
- Produces: `link.Link` — an in-process link with `loss: f64`, `delay_ms: u32` and a seeded `std.Random`, with `send(bytes) void` and `poll(now_ms) ?[]u8`; `congestion.Sender{ window: f64, threshold: f64, rto_ms: u32 }` with `onAck(now_ms)`, `onLoss()`, and `run(link, bytes_to_send) Stats`; `congestion.Stats{ delivered: usize, retransmits: usize, ms: u32 }`.

- [ ] **Step 1: Write the failing tests in `src/congestion.zig`**

```zig
test "the window doubles each round trip while nothing is lost"   // onAck ten times from window 1 gives 2, 4, 8… (slow start)
test "a loss halves the window and leaves slow start"             // onLoss from window 16 gives threshold 8, and growth after it is additive, not doubling
test "every byte arrives over a link that drops one in ten"       // run() with loss 0.1 delivers all of it, with retransmits > 0
test "a lossless link needs no retransmission"                    // run() with loss 0 gives retransmits == 0
test "the same seed gives the same run"                           // two runs with seed 7 give identical Stats
```

The link is simulated in process, with its loss and delay controlled and its randomness seeded, so the run is identical on all three CI systems. Nothing here opens a socket.

- [ ] **Step 2: Run the tests to verify they fail**

Run: `cd code/projects/net/steps/03-congestion && zig build test`
Expected: FAIL.

- [ ] **Step 3: Implement `src/link.zig` and `src/congestion.zig`**

Time is a parameter, never `std.time.milliTimestamp()`: the simulation advances its own clock, which is what makes the printed table reproducible.

- [ ] **Step 4: Extend `src/main.zig` to print the measured table**

A row per loss rate — 0, 0.01, 0.05, 0.1, 0.2 — with delivered bytes, retransmissions and simulated milliseconds. This table is what the page quotes, so the page must be written from this output and not from memory.

- [ ] **Step 5: Run all three gates, then capture the table**

Run: `zig build && zig build test && zig build run > congestion.txt`
Expected: all pass; the file holds the five rows.

- [ ] **Step 6: Write the two pages**

The page states that the loss and delay are simulated and the measured behaviour is the algorithm's own — the anti-goal in the spec is a page that implies packets crossed a wire. Every number in it comes from the captured output. `order: 3`, `step: 03-congestion`.

- [ ] **Step 7: Update counts, run the full suite, commit**

```bash
git add code/projects/net/steps/03-congestion src/pages/projects/protocols/03-congestion.md src/pages/learn/protocols/03-congestion.md src/layouts/home-layout.tscl
git commit -m "feat(net): why TCP has the shape it does, measured"
```

---

### Task 4: HTTP/2

**Files:**
- Create: `code/projects/net/steps/04-http2/` (copy of `03-congestion`, plus `src/h2.zig`, `src/hpack.zig`)
- Create: `src/pages/projects/protocols/04-http2.md`, `src/pages/learn/protocols/04-http2.md`
- Modify: `src/layouts/home-layout.tscl` (39 steps, 203 lessons)
- Test: the `test` blocks in `src/h2.zig` and `src/hpack.zig`

**Interfaces:**
- Consumes: Task 3's `link.Link`, to run streams over something lossy.
- Produces: `h2.Frame{ kind: Kind, flags: u8, stream: u31, payload: []const u8 }`; `h2.readFrame(bytes) !Frame`; `h2.writeFrame(writer, Frame) !void`; `h2.Connection` with `open(stream_id) !void`, `send(stream_id, bytes) !void`, `windowAvailable(stream_id) u31`; `hpack.Table` with `get(index) !HeaderField` and `insert(HeaderField) !void`; `hpack.decode(allocator, Table, bytes) ![]HeaderField`.

- [ ] **Step 1: Write the failing tests**

```zig
test "a frame round-trips through its nine-byte header"            // writeFrame then readFrame gives the same kind, flags, stream and payload
test "a static table index gives the header the RFC assigns it"    // hpack.Table.get(2) is :method GET
test "an index never inserted is an error"                         // get(62) on an empty dynamic table returns error.BadIndex  [Review Focus 4]
test "a dynamic insert is found at the bottom of the table"        // insert(x) then get(62) is x
test "a stream cannot send past its flow-control window"           // send() beyond windowAvailable returns error.WouldBlock
test "one slow stream holds up the others on a single connection"  // the measurement the next step removes: two streams, one stalled, both delayed
```

The last test is the one step 5 exists to undo; it must assert the delay, not merely describe it.

- [ ] **Step 2: Run the tests to verify they fail**

Run: `cd code/projects/net/steps/04-http2 && zig build test`
Expected: FAIL.

- [ ] **Step 3: Implement `src/hpack.zig`, then `src/h2.zig`**

The static table is the RFC's 61 entries. The dynamic table evicts from the far end by size, not by count.

- [ ] **Step 4: Extend `src/main.zig`**

Prints the frames of a small exchange and the head-of-line measurement from the last test.

- [ ] **Step 5: Run all three gates**

Run: `zig build && zig build test && zig build run`

- [ ] **Step 6: Write the two pages, update counts, run the full suite, commit**

`order: 4`, `step: 04-http2`.

```bash
git add code/projects/net/steps/04-http2 src/pages/projects/protocols/04-http2.md src/pages/learn/protocols/04-http2.md src/layouts/home-layout.tscl
git commit -m "feat(net): HTTP/2 framing, streams and HPACK"
```

---

### Task 5: QUIC stream multiplexing

**Files:**
- Create: `code/projects/net/steps/05-quic/` (copy of `04-http2`, plus `src/quic.zig`)
- Create: `src/pages/projects/protocols/05-quic.md`, `src/pages/learn/protocols/05-quic.md`
- Modify: `src/layouts/home-layout.tscl` (40 steps, 204 lessons)
- Test: the `test` blocks in `src/quic.zig`

**Interfaces:**
- Consumes: Task 3's `link.Link` and Task 4's head-of-line measurement, to compare against.
- Produces: `quic.StreamFrame{ stream: u62, offset: u62, fin: bool, data: []const u8 }`; `quic.Stream` with `receive(StreamFrame) !void` and `readable() []const u8`; `quic.Connection` with `receive(datagram) !void` and `stream(id) *Stream`.

- [ ] **Step 1: Write the failing tests in `src/quic.zig`**

```zig
test "a variable-length integer round-trips at each of its four sizes"  // 37, 15293, 494878333, 151288809941952652
test "frames arriving in order are readable immediately"                // offsets 0 then 8 give all sixteen bytes
test "a frame that leaves a gap is held until the gap is filled"        // offset 8 before offset 0: readable() is empty, then both  [Review Focus 5]
test "a stalled stream does not hold up another"                        // the same two streams as step 4, with the second delivered while the first stalls
test "a duplicate frame is not delivered twice"                         // the same offset twice gives the bytes once
```

The fourth test is the step's whole point: it must compare against step 4's figure, so the page can quote both.

- [ ] **Step 2: Run the tests to verify they fail**

Run: `cd code/projects/net/steps/05-quic && zig build test`
Expected: FAIL.

- [ ] **Step 3: Implement `src/quic.zig`**

Per-stream reassembly buffers, each delivering only a contiguous prefix. The handshake is **not** implemented.

- [ ] **Step 4: Extend `src/main.zig`**

Prints both numbers side by side: the delay with one connection's shared ordering, and without it.

- [ ] **Step 5: Run all three gates, capture the comparison**

Run: `zig build && zig build test && zig build run`

- [ ] **Step 6: Write the two pages**

The page explains how the handshake folds into the transport and says explicitly that this step does not implement it, and why: a faithful handshake would largely redo step 2. `order: 5`, `step: 05-quic`. This lesson is the group's last, so it is the one that carries `## Stretch`.

- [ ] **Step 7: Update counts, run the full suite, commit**

```bash
git add code/projects/net/steps/05-quic src/pages/projects/protocols/05-quic.md src/pages/learn/protocols/05-quic.md src/layouts/home-layout.tscl
git commit -m "feat(net): QUIC streams that do not block one another"
```

---

### Task 6: The hub, and the nine steps it gathers

**Files:**
- Create: `src/pages/projects/protocols/index.md`
- Modify: `src/schemas.ts` (a glob for a nested project index), `src/pages/projects/index.md` (six → seven, and protocols in the blurb)
- Modify: the nine pages under `src/pages/guide/networking/` and `src/pages/guide/socket-io/` (a link back to the hub)
- Test: `pnpm check`, `pnpm test`

**Interfaces:**
- Consumes: the track from Task 1 and the pages from Tasks 1–5.
- Produces: nothing other tasks use.

- [ ] **Step 1: Add the schema entry**

In `src/schemas.ts`, add `'projects/**/index.md': schema(coursePick)` **before** `'projects/**/*.md': schema(projectPage)` on line 122. The first match wins, as the comment above line 116 says. Without this a nested `index.md` is checked as a project page and is required to carry `group`, `order` and `step`.

- [ ] **Step 2: Run the check to see it accepted**

Run: `pnpm check`
Expected: no errors, with `src/pages/projects/protocols/index.md` present but still empty of frontmatter beyond `title` and `description`.

- [ ] **Step 3: Write the hub**

It presents networking as one course of fourteen steps: the nine in the language track as the applied path, which assume the game's program, and these five as the protocol path, which stand alone. It says which to read first. It must **not** carry a `group`, or `src/components/track-index.tscl` lists it as a phantom step and the count in `tests/home.test.ts` disagrees.

- [ ] **Step 4: Link the nine back to it**

One sentence in each of the nine pages' existing prose. It cannot go at the end: `## In the game` must stay the last heading (`rules.ts:86-88`).

- [ ] **Step 5: Update the Projects section blurb**

`src/pages/projects/index.md` currently says "Six programs most people treat as black boxes" and names six. A resolver, a TLS handshake and an HTTP/2 client belong in exactly that sentence.

- [ ] **Step 6: Run the full suite**

Run: `pnpm check && pnpm test && pnpm build`
Expected: no errors; tests pass; 423 pages built — 412 now, plus five concept pages, five lessons and the hub.

- [ ] **Step 7: Commit**

```bash
git add src/pages/projects/protocols/index.md src/schemas.ts src/pages/guide src/pages/projects/index.md
git commit -m "feat(site): one networking home, fourteen steps"
```

---

### Task 7: The whole-repo sweep

**Files:** none created; this task only verifies.

- [ ] **Step 1: Every step builds, tests and runs**

Run: `node scripts/check-steps.ts` — it walks every step root and runs all three gates on each.
Expected: `ok` for all 204 steps (199 now, plus five), exit 0.

- [ ] **Step 2: Diffs, checks, tests, build**

Run: `pnpm diffs && node scripts/diff-steps.ts --check && pnpm check && pnpm test && pnpm build`
Expected: diffs clean; no errors; tests pass; the build completes.

- [ ] **Step 3: Read the five pages in a browser**

Serve `dist/client` and load all five concept pages and the hub. Grep each rendered page for the numbers the pages quote and confirm they match the captured program output — a stale figure in a `figcaption` has escaped grep in this repo before.

- [ ] **Step 4: Commit any fixes, then open the pull request**

```bash
git push -u origin net/protocols
gh pr create --base main --head net/protocols
```
