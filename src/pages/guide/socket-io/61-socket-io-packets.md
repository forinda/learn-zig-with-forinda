---
title: "Socket.IO packets, and comptime"
description: "Socket.IO's packet grammar, a fuzzed parser, and Zig comptime: anytype, type functions, @typeInfo, inline for, @field and @call to dispatch events."
group: "Socket.IO and a web server"
order: 2
step: 61-socket-io-packets
---

# Socket.IO packets, and comptime

::: tip Part of a larger subject
These nine steps and five more — DNS, TLS 1.3, congestion control, HTTP/2 and QUIC, each written from its
specification — are laid out together in [Networking, end to end](/projects/protocols/).
:::

Engine.IO carries messages. Socket.IO gives them meaning: **events** with names, and **acknowledgements**, answers
that come back to the one question that asked. A browser writes `socket.emitWithAck("top", "Compile Pass")` and
gets the fastest five back as the promise's value. This page parses those packets, and then uses a feature Zig is
known for, **comptime**, to turn a plain struct of functions into the server's event handlers.

## The packet grammar

A Socket.IO packet is the text inside an Engine.IO message (after its `4`):

```text
<type>[/<namespace>,][<ack id>][<JSON>]
```

| Type | Name | Example (after the `4`) | Means |
|---|---|---|---|
| `0` | connect | `0`, `0/admin,` | join a namespace; the server answers `0{"sid":...}` |
| `1` | disconnect | `1` | leave it |
| `2` | event | `2["hello",{"riders":8}]` | an event: its name, then its values, as a JSON array |
| `2` + id | event, wanting an answer | `21["start",{"seed":7}]` | the same, with acknowledgement id 1 |
| `3` | acknowledgement | `31[{"ok":true}]` | the answer to id 1 |
| `4` | connect error | `4/admin,{"message":"Invalid namespace"}` | the namespace refused |
| `5`, `6` | binary event / ack | `51-[...]` | with binary attachments: not supported here |

A **namespace** (`/admin`) is a separate channel over the same connection, with its own handlers. The default is
`/`, and it isn't written. The **acknowledgement id** is how answers find their questions: the client numbers each
question, and the server's `3` carries the same number back.

Parsing is a careful walk along the string:

```zig
var rest = text[1..];
if (rest.len > 0 and rest[0] == '/') { // a namespace, ending at a comma
    const comma = std.mem.indexOfScalar(u8, rest, ',') orelse return error.BadNamespace;
    packet.nsp = rest[0..comma];
    rest = rest[comma + 1 ..];
}
const digits = for (rest, 0..) |c, i| {
    if (!std.ascii.isDigit(c)) break i;
} else rest.len;
if (digits > 0) {
    packet.id = std.fmt.parseInt(u64, rest[0..digits], 10) catch return error.BadAckId; // too big
    rest = rest[digits..];
}
```

`for ... else` gives the loop a value: the index where the digits stop, or the whole length if they never do. The
test checks every frame the reference server sent, parsed and written back, byte for byte.

## Fuzzing the parser

The parser reads bytes from anyone on the network. It must never crash, whatever arrives. Tests with a few
hand-picked bad packets can't show that. **Fuzzing** can: throw thousands of generated inputs at it and check that
none crashes. A seed makes it repeatable ([Testing a random game](/guide/chance-and-computer-riders/42-testing-a-random-game)):

```zig
var prng: std.Random.DefaultPrng = .init(0x51_0);
for (0..20_000) |i| {
    if (i % 2 == 0) random.bytes(buf[0..len])  // pure noise
    else ...                                    // a real packet with three bytes changed
    if (Packet.parse(text)) |packet| packet.write(&w) catch {} else |_| {}
}
```

Half of the inputs are noise, and half are real packets with a few bytes changed, which reach much deeper into the
parser than noise does. All 20 000 run in well under a second. A crash would fail the test, with the seed to replay
it. Zig's built-in fuzzer (`zig build test --fuzz`) does the same, steered by which code each input reaches.

## comptime: code that runs while compiling

Now the handlers. The board's events should be easy to write: a function per event, its arguments typed, its
result the answer:

```zig
pub const Events = struct {
    pub fn wins(socket: *Socket) ![]const results.Wins { ... }
    pub fn top(socket: *Socket, course: []const u8) ![]const results.Time { ... }
};
```

and `21["top","Compile Pass"]` should call `top` with `"Compile Pass"` and answer `31[[...]]`. In a dynamic
language you'd look the function up by name while running. Zig can't look up a function by a string at run time: a
function has no name once it's compiled. But it can do the lookup **while compiling**. You've been using comptime
since Part 1 without the word:

| You wrote | Comptime is |
|---|---|
| `std.ArrayList(u8)` | a function called while compiling, returning a type |
| `print("{d}", .{x})` | the format string checked against the values, while compiling |
| `inline for` over a struct's fields ([Part 8](/guide/file-io/45-binary-files)) | the loop unrolled: one copy per field |

Code marked `comptime`, or that only uses things known while compiling, runs inside the compiler. Its results
(values, types, unrolled code) become part of the program.

### Types are values

In Zig a type is a value of type `type`, and a function can take one and return one. `Server` takes the struct of
handlers and returns a new type built around them:

```zig
pub fn Server(comptime Handlers: type) type {
    return struct {
        pub fn handle(socket: *Socket, text: []const u8) !void { ... }
        fn dispatch(socket: *Socket, packet: Packet) !void { ... }
    };
}
```

`Server(Events)` and `Server(TestEvents)` are two different types, each with its handlers compiled in. That's what
**generics** are in Zig: a type function, called while compiling. No special syntax, no templates: the same language.

### Looking at a type: @typeInfo

`@typeInfo(T)` describes a type as data: a struct's field and declaration names, a function's parameter and return
types. Inside `dispatch`, one `if` per public function of `Handlers`:

```zig
inline for (@typeInfo(Handlers).@"struct".decl_names) |decl| {
    const handler = @field(Handlers, decl);
    if (@typeInfo(@TypeOf(handler)) == .@"fn" and std.mem.eql(u8, decl, name)) {
        socket.arena = arena;
        return call(socket, handler, value.array.items[1..], packet.id, arena);
    }
}
return error.UnknownEvent;
```

- **`decl_names`** lists the struct's public declarations: `"wins"`, `"top"`.
- **`inline for`** repeats the body once per name, while compiling. In each copy `decl` is a known string, so
  `@field(Handlers, decl)` names a real function.
- The comparison with `name` (from the packet) happens at run time, as a chain of `if`s the compiler wrote out.

The result is as if you had written `if (eql(name, "wins")) ... else if (eql(name, "top")) ...` by hand, and kept it
up to date by hand. Add a function to `Events` and it's an event: nothing to register.

### A function's parameters, and calling it

`call` reads the handler's parameter types and parses each JSON argument into its type:

```zig
const params = @typeInfo(@TypeOf(handler)).@"fn".param_types;
if (json_args.len != params.len - 1) return error.BadArguments;
var args: std.meta.ArgsTuple(@TypeOf(handler)) = undefined;
args[0] = socket;
inline for (params[1..], 1..) |T, i| {
    args[i] = std.json.parseFromValueLeaky(T.?, arena, json_args[i - 1], .{}) catch return error.BadArguments;
}
const returned = @call(.auto, handler, args);
```

- **`param_types`** gives each parameter's type. (In 0.17; older Zig called it `params`. `T.?` because an
  `anytype` parameter has no type to give.)
- **`std.meta.ArgsTuple`** is a tuple type with one field per parameter, built from the function's type.
- **`@call`** calls a function with a tuple of arguments.

For `top`, the compiler writes: check there's one argument, parse it as `[]const u8`, call `top`. A client that
sends `["top", 7]` gets `error.BadArguments`, not a crash: the types were checked, at run time, against types
known while compiling.

### anytype, and emit

`emit` takes any number of values of any types:

```zig
pub fn emit(socket: *Socket, event: []const u8, args: anytype) !void

try socket.emit("greeting", .{ "hello", name });
```

`anytype` means "whatever the caller passes": Zig compiles a version of `emit` for each different type it's called
with (here, a tuple of two strings), and `inline for (args)` writes each value as JSON. A wrong type is a compile
error in that copy, with the line that called it. Generic code in Zig is checked as thoroughly as any other, just
later: when it's used.

### When to reach for comptime

| Use it for | Not for |
|---|---|
| generic containers and functions (`ArrayList(T)`, `emit`) | ordinary logic that could just run |
| code driven by a type's shape (JSON, binary formats, dispatch) | cleverness: if a plain function works, write that |
| checks that should fail the build, not the program | anything that depends on input |

## Checked against the real client

`socket.io-client` 4.8.4, against the board, asking questions and trying a namespace that doesn't exist:

```text
connected, id Ujwa-a8srGCzWw-JS9iz
/admin connect_error: Invalid namespace
wins: [{"rider":"Buffer","wins":1},{"rider":"Flush","wins":1}]
top: [{"rider":"Flush","time_s":1270},{"rider":"Buffer","time_s":1275}]
fly (no such event): operation has timed out
still connected: true
```

An event the server doesn't know (`fly`) is dropped, so the client's acknowledgement times out, and the connection
stays: a bad event is that event's problem, not the connection's.

::: tip Try it
Add an event to `Events`: `pub fn riders(socket: *Socket) []const u8` returning `"ABCDEFGH"`. Rebuild, and from a
browser console with the Socket.IO client loaded, `await socket.emitWithAck("riders")`. Nothing else to change.
:::

## In the game

`src/board/sio/packet.zig`:

<<< @/code/steps/61-socket-io-packets/src/board/sio/packet.zig#packet

`src/board/sio/socket.zig`, the socket and its generic `emit`:

<<< @/code/steps/61-socket-io-packets/src/board/sio/socket.zig#socket

and the dispatch built while compiling:

<<< @/code/steps/61-socket-io-packets/src/board/sio/socket.zig#server

The board's events, `src/board/events.zig`:

<<< @/code/steps/61-socket-io-packets/src/board/events.zig#events

and where a connection gets both layers, in `web.zig`:

<<< @/code/steps/61-socket-io-packets/src/board/web.zig#connect

The game's files (`sio/packet.zig`, `sio/socket.zig` and `events.zig` are new):

::: code-group
<<< @/code/steps/61-socket-io-packets/src/board/sio/packet.zig [board/sio/packet.zig]
<<< @/code/steps/61-socket-io-packets/src/board/sio/socket.zig [board/sio/socket.zig]
<<< @/code/steps/61-socket-io-packets/src/board/events.zig [board/events.zig]
<<< @/code/steps/61-socket-io-packets/src/board/sio/engine.zig [board/sio/engine.zig]
<<< @/code/steps/61-socket-io-packets/src/board/web.zig [board/web.zig]
<<< @/code/steps/61-socket-io-packets/src/board/ws.zig [board/ws.zig]
<<< @/code/steps/61-socket-io-packets/src/board/main.zig [board/main.zig]
<<< @/code/steps/61-socket-io-packets/src/board/http.zig [board/http.zig]
<<< @/code/steps/61-socket-io-packets/src/board/protocol.zig [board/protocol.zig]
<<< @/code/steps/61-socket-io-packets/build.zig [build.zig]
<<< @/code/steps/61-socket-io-packets/src/net/ip.zig [net/ip.zig]
<<< @/code/steps/61-socket-io-packets/src/netinfo.zig [netinfo.zig]
<<< @/code/steps/61-socket-io-packets/src/main.zig [main.zig]
<<< @/code/steps/61-socket-io-packets/src/sim/root.zig [sim/root.zig]
<<< @/code/steps/61-socket-io-packets/src/sim/results.zig [sim/results.zig]
<<< @/code/steps/61-socket-io-packets/src/sim/db.zig [sim/db.zig]
<<< @/code/steps/61-socket-io-packets/src/sim/race.zig [sim/race.zig]
<<< @/code/steps/61-socket-io-packets/src/sim/sim.zig [sim/sim.zig]
<<< @/code/steps/61-socket-io-packets/src/sim/course.zig [sim/course.zig]
<<< @/code/steps/61-socket-io-packets/src/sim/course_format.zig [sim/course_format.zig]
<<< @/code/steps/61-socket-io-packets/src/sim/course_files.zig [sim/course_files.zig]
<<< @/code/steps/61-socket-io-packets/src/sim/pace.zig [sim/pace.zig]
<<< @/code/steps/61-socket-io-packets/src/sim/best.zig [sim/best.zig]
<<< @/code/steps/61-socket-io-packets/src/sim/save.zig [sim/save.zig]
<<< @/code/steps/61-socket-io-packets/src/sim/season.zig [sim/season.zig]
<<< @/code/steps/61-socket-io-packets/src/sim/field.zig [sim/field.zig]
<<< @/code/steps/61-socket-io-packets/src/sim/text.zig [sim/text.zig]
<<< @/code/steps/61-socket-io-packets/src/sim/map.zig [sim/map.zig]
<<< @/code/steps/61-socket-io-packets/src/stats.zig [stats.zig]
<<< @/code/steps/61-socket-io-packets/src/loop.zig [loop.zig]
<<< @/code/steps/61-socket-io-packets/src/keys.zig [keys.zig]
<<< @/code/steps/61-socket-io-packets/src/terminal.zig [terminal.zig]
<<< @/code/steps/61-socket-io-packets/src/screen.zig [screen.zig]
<<< @/code/steps/61-socket-io-packets/src/road.zig [road.zig]
<<< @/code/steps/61-socket-io-packets/src/input.zig [input.zig]
<<< @/code/steps/61-socket-io-packets/src/c/c.h [c/c.h]
<<< @/code/steps/61-socket-io-packets/src/c/pace.h [c/pace.h]
<<< @/code/steps/61-socket-io-packets/src/c/pace.c [c/pace.c]
<<< @/code/steps/61-socket-io-packets/tools/gen_courses.zig [tools/gen_courses.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/diffs/61-socket-io-packets.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/socket-io/61-socket-io-packets) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
