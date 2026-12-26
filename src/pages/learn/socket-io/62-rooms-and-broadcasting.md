---
title: "Rooms and broadcasting"
description: "Check your understanding of rooms, broadcasting once, lifetimes across tasks, lock ordering and room ids."
group: "Socket.IO and a web server"
order: 3
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 62-rooms
competency: "I can write generic code with comptime"
---

# Rooms and broadcasting

**Read first:** [Rooms and broadcasting](/guide/socket-io/62-rooms-and-broadcasting) in the Guide. This lesson checks
you understood it.

## Recall

::: quiz Why does a broadcast hold the hub's lock while it sends?
- [ ] Sending is faster with a lock
- [x] So no socket can leave, and its memory go, in the middle of being sent to: leaveAll takes the same lock
- [ ] The WebSocket protocol requires it
- [ ] To keep ticks in order

A pointer must not outlive what it points to, across threads too.
:::

::: quiz A broadcast takes the hub's lock, then each socket's write lock. What rule prevents deadlock?
- [ ] Never hold two locks
- [x] Always take them in the same order (hub, then socket) everywhere: nothing ever holds a socket's lock while waiting for the hub's
- [ ] Use lockUncancelable everywhere
- [ ] Release the hub's lock before each send

A deadlock needs two tasks taking two locks in opposite orders.
:::

::: quiz Why do rooms have ids as well as names?
- [ ] Ids are faster to compare
- [x] A room can be removed and made again under the same name; an old race task must stop, not send into the new room
- [ ] Names can't be hash map keys
- [ ] Socket.IO sends room ids to the client

Names can be reused; ids aren't.
:::

## Predict

```zig
_ = try hub.join(&a.socket, "race:7");
_ = try hub.join(&b.socket, "race:7");
_ = try hub.join(&c.socket, "race:8");
_ = try hub.to("race:7").emit("tick", .{.{ .clock = 1 }});
```

::: quiz What do a, b and c receive?
- [ ] All three: 42["tick",{"clock":1}]
- [x] a and b each get 42["tick",{"clock":1}]; c gets nothing
- [ ] a gets it; b and c get nothing
- [ ] a and b get 2["tick",{"clock":1}] without the Engine.IO 4

The text is built once (Socket.IO's `2[...]`) and each socket's Engine.IO send adds its `4`.
:::

## Fix it

`join`, without one line:

```zig
const room = entry.value_ptr;
try room.members.append(hub.gpa, socket);
return if (made) room.id else null;
```

```text
error: 'sio.hub.test.joining twice is joining once' failed:
       expected 1, found 2
```

::: quiz What's wrong, for a real viewer?
- [ ] Nothing: joining twice is rare
- [x] A page that emits watch twice for the same seed is in the room twice and gets every tick twice: a room is a set, so join must skip a socket already in it
- [ ] The room's id changes
- [ ] The second join starts a second race

`for (room.members.items) |member| if (member == socket) return null;` before appending.
:::

## Build it

### Exercise

A room count: `hub.to(name).count()` returns how many are in a room, and every `tick` carries it
(`{"clock":12,"viewers":2,...}`) so the page can show "2 watching". Write `count` as a method on `Broadcast`, and keep
the `Tick` struct the one place the event's shape is defined. Tests first: two viewers see `"viewers":2`; after one
leaves, the other sees `"viewers":1`.

```sh
zig build test --summary all
```
