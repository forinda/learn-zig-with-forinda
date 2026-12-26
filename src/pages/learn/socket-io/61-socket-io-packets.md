---
title: "Socket.IO packets, and comptime"
description: "Check your understanding of the packet grammar, fuzzing, type functions, @typeInfo, inline for, @field and @call."
group: "Socket.IO and a web server"
order: 2
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 61-socket-io-packets
competency: "I can implement a real protocol from its specification"
---

# Socket.IO packets, and comptime

**Read first:** [Socket.IO packets, and comptime](/guide/socket-io/61-socket-io-packets) in the Guide. This lesson
checks you understood it.

## Recall

::: quiz How does an acknowledgement find the question it answers?
- [ ] By arriving next
- [ ] By repeating the event's name
- [x] The question carries an id (21[...]) and the answer carries the same id back (31[...])
- [ ] By the socket's sid

Ids let several questions be in flight at once, answered in any order.
:::

::: quiz What is Server(Events)?
- [ ] An instance of a struct called Server
- [x] A type: Server is a function called while compiling, which takes a type and returns a new one with Events' handlers built into its dispatch
- [ ] A function pointer to Events
- [ ] A runtime lookup table from names to functions

Types are values in Zig; generics are functions that return types.
:::

::: quiz Why does dispatch use inline for over decl_names rather than a for loop?
- [ ] inline for is faster
- [x] Each name must be known while compiling for @field(Handlers, decl) to name a real function: inline for writes one copy of the body per name
- [ ] decl_names can't be looped over at run time because it's empty then
- [ ] A for loop can't return

The result is a chain of ifs the compiler wrote, one per handler, kept up to date for you.
:::

## Predict

```zig
const packet = try Packet.parse("2/admin,7[\"x\",1]");
std.debug.print("{s} {s} {?d} {s}\n", .{ @tagName(packet.type), packet.nsp, packet.id, packet.data });
```

::: quiz What does it print?
- [ ] event / 7 /admin,["x",1]
- [x] event /admin 7 ["x",1]
- [ ] ack /admin 7 ["x",1]
- [ ] error.BadNamespace

Type 2 (event), the namespace up to the comma, the digits are the ack id, the rest is JSON.
:::

## Fix it

`call`, shortened:

```zig
const params = @typeInfo(@TypeOf(handler)).@"fn".param_types;
var args: std.meta.ArgsTuple(@TypeOf(handler)) = undefined;
args[0] = socket;
inline for (params[1..], 1..) |T, i| {
    args[i] = std.json.parseFromValueLeaky(T.?, arena, json_args[i - 1], .{}) catch return error.BadArguments;
}
```

```text
error: 'sio.socket.test.an unknown event, wrong arguments, or an event before connecting: errors, and nothing sent' terminated with signal ABRT with stderr:
       thread 2083452 panic: index out of bounds: index 1, len 1
```

::: quiz What's missing?
- [ ] A try before parseFromValueLeaky
- [x] The check that the client sent as many arguments as the handler has parameters: `["add",2]` has one, add wants two, and json_args[1] is past the end
- [ ] args[0] should be the event name
- [ ] T.? should be T

`if (json_args.len != params.len - 1) return error.BadArguments;` first. The count comes from a client: check it.
:::

## Build it

### Exercise

An `/admin` namespace with its own handlers: `Server` takes a second struct, `AdminEvents`, used for packets whose
namespace is `/admin` (with `pub fn rooms(socket: *Socket) usize` returning how many rooms there are, for now 0).
Connecting to `/admin` answers `0/admin,{"sid":...}`; other namespaces still get the connect error. Tests first:
connect to `/admin`; an event there reaches `AdminEvents`; the same event on `/` is unknown.

```sh
zig build test --summary all
```
