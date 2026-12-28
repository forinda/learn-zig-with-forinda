---
title: "Rooms and broadcasting"
description: "Rooms as named sets of sockets, broadcasting an event once to many, lifetimes when sockets come and go, lock ordering, and a task per room that stops when its room is empty."
group: "Socket.IO and a web server"
order: 3
step: 62-rooms
---

# Rooms and broadcasting

::: tip Part of a larger subject
These nine steps and five more — DNS, TLS 1.3, congestion control, HTTP/2 and QUIC, each written from its
specification — are laid out together in [Networking, end to end](/projects/protocols/).
:::

In Part 11 each browser that opened `/live` got a race of its own. Ten viewers of seed 7 meant ten copies of the same
race, computed ten times. A race people watch together should be one race sent to all of them. Socket.IO's word for
"all of them" is a **room**: a named group of sockets. An event sent to a room goes to everyone in it.

## Rooms

A room is a name and a set of members. A socket can be in many rooms, and leaving the last one empties it:

```zig
pub const Room = struct {
    id: u64, // a room made again under the same name is a different room
    members: std.ArrayList(*Socket) = .empty,
};
```

The hub keeps them in a map from name to room, with three operations: `join(socket, name)`, `leave(socket, name)`
(or `leaveAll(socket)` when it disconnects), and sending to a room:

```zig
_ = try hub.to("race:7").emit("tick", .{tick});
```

`to` returns a small value naming the room, and its `emit` is generic like `Socket.emit`: any tuple of values. The
browser's side is a single event, `watch`:

```js
const reply = await socket.emitWithAck("watch", 7); // {"room":"race:7","seed":7}
socket.on("tick", (race) => draw(race));
```

## Broadcasting once

Sending one event to a hundred sockets could mean building its JSON a hundred times. It doesn't need to: the packet's
text is the same for everyone, so it's built once and the same bytes are sent to each:

```zig
pub fn emit(b: Broadcast, event: []const u8, args: anytype) !bool {
    const text = try Socket.eventText(b.hub.gpa, event, args);
    defer b.hub.gpa.free(text);
    b.hub.lock.lockUncancelable(b.hub.io);
    defer b.hub.lock.unlock(b.hub.io);
    const room = b.hub.rooms.getPtr(b.name) orelse return false;
    if (b.id) |id| if (room.id != id) return false;
    for (room.members.items) |member| member.conn.send(.message, text) catch {};
    return true;
}
```

A member whose connection has broken fails its `send`, and the error is dropped: that socket's own tasks will notice
and end it. One broken viewer mustn't stop the others getting the race.

## Lifetimes: a socket that leaves mid-broadcast

The hub holds pointers to sockets, and each socket lives in the stack frame of its connection's task. When a
browser closes, that task ends and the socket's memory is gone. If a broadcast were sending to it right then, it
would write through a pointer to memory that now holds something else: the bug from
[Part 4](/guide/memory/17-the-stack-and-the-heap) (a pointer that outlived what it points to), across threads now.

Two rules prevent it, and both are needed:

- **Leave before you go.** The connection's code does `defer shared.hub.leaveAll(&socket)` right after making the
  socket, so the socket is out of every room before its memory goes, however the connection ends.
- **One lock for both.** `leaveAll` and every broadcast take the hub's lock. A broadcast in progress finishes
  before `leaveAll` can start, and once `leaveAll` is done, no broadcast can find the socket.

`leaveAll` uses `lockUncancelable`: even when the server is being stopped, the socket must leave before its memory
goes, so this one wait mustn't be cut short.

### Lock ordering

A broadcast holds the hub's lock, and inside it each socket's write lock. Two locks held together can **deadlock**:
task A holds lock 1 and waits for lock 2, while task B holds lock 2 and waits for lock 1, and both wait forever. The
rule that prevents it: **always take locks in the same order**. Here it's the hub's, then a socket's, everywhere. The
heartbeat takes only a socket's lock, and `leaveAll` only the hub's, so nothing ever takes them the other way round.

The cost of this design: while one broadcast is sending, nobody can join or leave, and a viewer on a slow connection
slows the room's broadcast. For a game's live view that's fine. A server with thousands of viewers would give each
socket a queue of outgoing messages and a task that drains it, so broadcasting only appends to queues.

## A race per room

The first viewer to `watch` seed 7 makes the room `race:7`, and that starts its race, as a task in a `Group` that
lives as long as the server:

```zig
if (try shared.hub.join(socket, room)) |id| { // this viewer made the room: start its race
    const name = try shared.hub.gpa.dupe(u8, room); // the race's own copy: the arena goes when we return
    ...
    try shared.races.concurrent(io, races.run, .{ shared, name, id, seed });
}
```

Later viewers join the room and get the race where it is. The race emits a `tick` each second of race time, and
stops by itself when nobody's left:

```zig
const watched = room.emit("tick", .{Tick{ .clock = race.clock_s, .riders = &positions }}) catch false;
if (!watched) return; // the room has gone: everyone left, so the race stops
```

There's no "stop the race" call to get wrong. The race checks each second whether its room is still there.

### Why rooms have ids

Everyone leaves `race:7`, so the room is removed; a second later someone watches seed 7 again, and a new `race:7` is
made, with a new race. If the old race task hadn't noticed yet, it would see a room called `race:7` and carry on
sending into it: two races, interleaved, on one screen. So each room gets an **id** when it's made, the race
remembers the id of the room it started in, and `toRoom(name, id)` only sends while the room is still *that* room.
Names can be reused; ids aren't.

## Checked with the real client

Two `socket.io-client`s watching seed 7 for three seconds:

```text
watch ack: {"room":"race:7","seed":7}
a got 30 ticks, b got 29; every tick b got, a got too: true
one tick: 7:67,73,69,71,68,69,71,70
```

One race, two viewers. The second joined a moment later, missing the first tick, and from then on both got exactly
the same frames. The test does the same with two hand-written clients, then disconnects both and waits for the room
to disappear.

::: tip Try it
Run `zig build board` and open `http://127.0.0.1:8080/` in two browser windows side by side. Watch seed 7 in one,
then the other: the second joins the race where it is. Close both and open a third: the race starts from the line.
:::

## In the game

`src/board/sio/hub.zig`:

<<< @/code/steps/62-rooms/src/board/sio/hub.zig#hub

`src/board/races.zig`, the race a room runs:

<<< @/code/steps/62-rooms/src/board/races.zig#run

and the `watch` event, in `events.zig`:

<<< @/code/steps/62-rooms/src/board/events.zig#events

The game's files (`sio/hub.zig` and `races.zig` are new):

::: code-group
<<< @/code/steps/62-rooms/src/board/sio/hub.zig [board/sio/hub.zig]
<<< @/code/steps/62-rooms/src/board/races.zig [board/races.zig]
<<< @/code/steps/62-rooms/src/board/events.zig [board/events.zig]
<<< @/code/steps/62-rooms/src/board/sio/socket.zig [board/sio/socket.zig]
<<< @/code/steps/62-rooms/src/board/sio/packet.zig [board/sio/packet.zig]
<<< @/code/steps/62-rooms/src/board/sio/engine.zig [board/sio/engine.zig]
<<< @/code/steps/62-rooms/src/board/web.zig [board/web.zig]
<<< @/code/steps/62-rooms/src/board/ws.zig [board/ws.zig]
<<< @/code/steps/62-rooms/src/board/main.zig [board/main.zig]
<<< @/code/steps/62-rooms/src/board/http.zig [board/http.zig]
<<< @/code/steps/62-rooms/src/board/protocol.zig [board/protocol.zig]
<<< @/code/steps/62-rooms/build.zig [build.zig]
<<< @/code/steps/62-rooms/src/net/ip.zig [net/ip.zig]
<<< @/code/steps/62-rooms/src/netinfo.zig [netinfo.zig]
<<< @/code/steps/62-rooms/src/main.zig [main.zig]
<<< @/code/steps/62-rooms/src/sim/root.zig [sim/root.zig]
<<< @/code/steps/62-rooms/src/sim/results.zig [sim/results.zig]
<<< @/code/steps/62-rooms/src/sim/db.zig [sim/db.zig]
<<< @/code/steps/62-rooms/src/sim/race.zig [sim/race.zig]
<<< @/code/steps/62-rooms/src/sim/sim.zig [sim/sim.zig]
<<< @/code/steps/62-rooms/src/sim/course.zig [sim/course.zig]
<<< @/code/steps/62-rooms/src/sim/course_format.zig [sim/course_format.zig]
<<< @/code/steps/62-rooms/src/sim/course_files.zig [sim/course_files.zig]
<<< @/code/steps/62-rooms/src/sim/pace.zig [sim/pace.zig]
<<< @/code/steps/62-rooms/src/sim/best.zig [sim/best.zig]
<<< @/code/steps/62-rooms/src/sim/save.zig [sim/save.zig]
<<< @/code/steps/62-rooms/src/sim/season.zig [sim/season.zig]
<<< @/code/steps/62-rooms/src/sim/field.zig [sim/field.zig]
<<< @/code/steps/62-rooms/src/sim/text.zig [sim/text.zig]
<<< @/code/steps/62-rooms/src/sim/map.zig [sim/map.zig]
<<< @/code/steps/62-rooms/src/stats.zig [stats.zig]
<<< @/code/steps/62-rooms/src/loop.zig [loop.zig]
<<< @/code/steps/62-rooms/src/keys.zig [keys.zig]
<<< @/code/steps/62-rooms/src/terminal.zig [terminal.zig]
<<< @/code/steps/62-rooms/src/screen.zig [screen.zig]
<<< @/code/steps/62-rooms/src/road.zig [road.zig]
<<< @/code/steps/62-rooms/src/input.zig [input.zig]
<<< @/code/steps/62-rooms/src/c/c.h [c/c.h]
<<< @/code/steps/62-rooms/src/c/pace.h [c/pace.h]
<<< @/code/steps/62-rooms/src/c/pace.c [c/pace.c]
<<< @/code/steps/62-rooms/tools/gen_courses.zig [tools/gen_courses.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/diffs/62-rooms.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/socket-io/62-rooms-and-broadcasting) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
