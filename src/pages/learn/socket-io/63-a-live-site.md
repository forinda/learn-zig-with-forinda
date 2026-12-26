---
title: "A live site"
description: "Check your understanding of the official client, pushing what the server notices, text in the browser, integrity hashes, and what a production server adds."
group: "Socket.IO and a web server"
order: 4
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 63-live-site
competency: "I can build a web server that pushes live updates to browsers"
---

# A live site

**Read first:** [A live site](/guide/socket-io/63-a-live-site) in the Guide. This lesson checks you understood it.

## Recall

::: quiz Why does follow return the leaderboard as its answer, as well as joining the room?
- [ ] The room only sends changes after an hour
- [x] So a new follower has the current state at once, instead of waiting for the next change: state on joining, then changes
- [ ] Rooms can't be joined without an acknowledgement
- [ ] To test the connection

A live view that starts empty until something happens looks broken.
:::

::: quiz Why does the board poll tour.db every two seconds instead of being told about new results?
- [ ] SQLite can't notify anyone
- [x] The game is a separate program that writes the database; nothing tells the board, so it checks cheaply (a count) and pushes on a change
- [ ] Polling is always faster than notifications
- [ ] Socket.IO requires it

If the game and the board were one program, the game would emit when a race ended.
:::

::: quiz What does the integrity attribute on the CDN script tag do?
- [ ] Makes the script load faster
- [ ] Encrypts the script
- [x] Gives the script's SHA-384 hash: the browser refuses to run anything that doesn't match, so a compromised CDN can't swap in its own code
- [ ] Checks the server's certificate

A page should say exactly which script it expects from anywhere it doesn't control.
:::

## Predict

The page builds a row like this, and a rider has registered the name `<img src=x onerror=alert(1)>`:

```js
const row = document.createElement("div");
row.textContent = r.name + " ";
```

::: quiz What does the viewer see?
- [ ] An alert box
- [ ] A broken image
- [x] The name as text: <img src=x onerror=alert(1)>
- [ ] Nothing: the row is empty

`textContent` is always text. Setting `innerHTML` to the same string would run the script.
:::

## Fix it

`web.zig`, with `Board` made private again:

```zig
const Board = struct {
    wins: []const results.Wins,
    courses: []const CourseTop,
```

```text
src/board/events.zig:11:33: error: 'Board' is not marked 'pub'
```

::: quiz Why does events.zig need Board public?
- [ ] It doesn't: the error is wrong
- [x] follow returns a Board and watchResults loads one: they're in another file, and only pub declarations can be used from another file
- [ ] Socket.IO requires public types
- [ ] JSON can only encode public structs

What one file shares with another is exactly what it marks `pub`.
:::

## Build it

### Exercise

A chat box for each race room: a `say` event (`pub fn say(socket: *Socket, seed: u64, text: []const u8) !void`)
that sends `said` with `{"text":...}` to everyone in `race:<seed>`, if the socket is in that room. Refuse text over
200 bytes, and on the page show messages with `textContent`. Tests first: two viewers, one says something, both get
it; a socket not in the room can't say anything there.

```sh
zig build test --summary all
```

## Stretch

HTTP long-polling, Engine.IO's other transport: `GET /socket.io/?EIO=4&transport=polling` returns the open packet,
later GETs (with `&sid=`) wait for queued messages and return them (packets separated by the `\x1e` byte), and POSTs
deliver the client's packets. Then the page can drop `transports: ["websocket"]`. Check it with the official client.
