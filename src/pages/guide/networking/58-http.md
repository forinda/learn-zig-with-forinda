---
title: "HTTP"
description: "What HTTP is on the wire, reading a request by hand, then std.http.Server: routes, status codes, headers, JSON, and escaping what you put in a web page."
group: "Networking"
order: 4
step: 58-http
---

# HTTP

::: tip Part of a larger subject
These nine steps and five more — DNS, TLS 1.3, congestion control, HTTP/2 and QUIC, each written from its
specification — are laid out together in [Networking, end to end](/projects/protocols/).
:::

The board speaks its own line protocol, which is fine for `nc` and for programs written to speak it. Everything else
on the network speaks **HTTP**: browsers, `curl`, phone apps, other servers. Speak it too, and a browser can show the
leaderboard with no client to write.

## HTTP on the wire

HTTP is a text protocol over TCP, framed by blank lines. A browser asking for the leaderboard sends:

```text
GET /leaderboard.json HTTP/1.1
Host: 127.0.0.1:8080
Accept: */*

```

and the server answers:

```text
HTTP/1.1 200 OK
content-length: 180
content-type: application/json

{"wins":[{"rider":"Buffer","wins":1},{"rider":"Flush","wins":1}],"courses":[...]}
```

| Part | Request | Response |
|---|---|---|
| first line | **method**, **target** (the path), version | version, **status code**, a reason |
| headers | `Name: value`, one per line | the same |
| a blank line | the head ends here | the same |
| body | for `POST` and friends; `GET` has none | `Content-Length` bytes of it |

Every line ends in `\r\n`. A connection can carry several requests one after another (**keep-alive**), so the body's
length must be known: that's `Content-Length`. That's the framing from [the first page](/guide/networking/56-tcp-sockets),
twice: blank-line-terminated head, length-prefixed body.

The status code says how it went: `200 OK`, `404 Not Found` (no such path), `405 Method Not Allowed`, `400 Bad
Request` (that wasn't HTTP), `500` (the server's fault).

## Reading a request by hand

Reading the head is a parser of the kind you wrote in [Part 8](/guide/file-io/46-a-small-lexer), smaller. The
request line is three words:

```zig
pub fn parseRequestLine(line: []const u8) error{BadRequestLine}!RequestLine {
    var words = std.mem.splitScalar(u8, line, ' ');
    const method = words.next() orelse return error.BadRequestLine;
    const target = words.next() orelse return error.BadRequestLine;
    const version = words.next() orelse return error.BadRequestLine;
    if (words.next() != null or method.len == 0 or target.len == 0) return error.BadRequestLine;
    if (!std.mem.startsWith(u8, version, "HTTP/")) return error.BadRequestLine;
    return .{ .method = method, .target = target, .version = version };
}
```

and a header is a name, a colon, and a value with its spaces trimmed. Header names don't care about case:
`Content-Type` and `content-type` are the same header, so compare with `std.ascii.eqlIgnoreCase`.

### Slices into a buffer that moves

Reading the whole head brought back a rule from [Part 4](/guide/memory/16-talking-to-the-terminal): a slice from `take` is
good until the next read. The parser returns slices into the reader's buffer, with no copies. But a `std.Io.Reader` reading from a socket may **move** what it has
buffered to the front, to make room, each time it reads more. Take a slice of the first line, read the next line,
and the slice can point at the wrong bytes. A fixed reader in a test never moves, so the tests passed; a real
connection would have failed now and then.

The fix: don't slice anything until the whole head, up to the blank line, is in the buffer:

```zig
const end = while (true) {
    if (std.mem.indexOf(u8, r.buffered(), "\r\n\r\n")) |i| break i + 4;
    if (r.bufferedLen() == r.buffer.len) return error.StreamTooLong;
    try r.fillMore();
};
const text = r.buffered()[0..end]; // nothing moves the buffer from here until the next read
r.toss(end);
```

and the buffer's size is the limit: a head that doesn't fit is refused. A browser's head is well under 4 KB; a
"request" of 100 MB of headers is an attack.

## std.http.Server

Writing HTTP by hand is the way to understand it. To serve it, `std.http.Server` does the reading (the same way,
with the same limits), keep-alive, chunked bodies, and writing responses with the right headers:

```zig
var http: std.http.Server = .init(&reader.interface, &writer.interface);
var request = try http.receiveHead();
// request.head.method, request.head.target, request.iterateHeaders()
try request.respond(body, .{ .extra_headers = &.{.{ .name = "content-type", .value = "application/json" }} });
```

`respond` writes the status line, `content-length`, your headers, the blank line and the body, and flushes. The board
routes on the path:

| Request | Response |
|---|---|
| `GET /` | the leaderboard as an HTML page |
| `GET /leaderboard.json` | the same as JSON (`std.json.Stringify`, from [Part 8](/guide/file-io/44-saving-as-json)) |
| `GET /anything-else` | `404 Not Found` |
| `POST /` (any method but GET) | `405 Method Not Allowed` |
| not HTTP at all | `400 Bad Request`, then close |

```text
$ curl -s -o /dev/null -w "%{http_code} " http://127.0.0.1:8080/nope
404
$ curl -s -o /dev/null -w "%{http_code}" -X POST http://127.0.0.1:8080/
405
```

The same idle timeout as the line protocol wraps `receiveHead`, and the same mutex wraps the database. A browser is
just another client.

## Two ports

The line protocol greets a client first; an HTTP client speaks first. Both on one port would mean guessing which
protocol a new connection is about to speak. Easier and clearer: two ports, 7171 for lines and 8080 for HTTP, each
with its own accept loop, both in the one program:

```zig
var serving_web = try io.concurrent(serve, .{ io, init.gpa, &http, &shared, .fromSeconds(30), .http });
defer serving_web.cancel(io) catch {};
try serve(io, init.gpa, &lines, &shared, .fromSeconds(30), .lines);
```

## Escaping: text is not HTML

The page shows riders' names, and names come from players. A player named `<script>...</script>` would put a
script on everyone's leaderboard page: **cross-site scripting** (XSS), the web's version of the SQL injection in
[Part 10](/guide/c-libraries/53-wrapping-a-c-api). Same mistake (data pasted into code), same answer: text that goes into HTML is
**escaped**, the characters that mean something in HTML written as entities:

```zig
for (text) |c| switch (c) {
    '<' => try w.writeAll("&lt;"),
    '>' => try w.writeAll("&gt;"),
    '&' => try w.writeAll("&amp;"),
    '"' => try w.writeAll("&quot;"),
    '\'' => try w.writeAll("&#39;"),
    else => try w.writeByte(c),
};
```

`<script>alert('Heap & co')</script>` comes out as text on the page, harmless:
`&lt;script&gt;alert(&#39;Heap &amp; co&#39;)&lt;/script&gt;`.

::: tip Try it
Run `zig build board` and open `http://127.0.0.1:8080/` in a browser. Then `curl -i` it, to see the head the browser
got. Play a race in the game and reload.
:::

## In the game

The board now listens twice:

<<< @/code/steps/58-http/src/board/main.zig#two-ports

`src/board/web.zig` serves HTTP:

<<< @/code/steps/58-http/src/board/web.zig#serve

<<< @/code/steps/58-http/src/board/web.zig#routes

and `src/board/http.zig` is the parser by hand, with its tests:

<<< @/code/steps/58-http/src/board/http.zig#parse

The game's files (`board/web.zig` and `board/http.zig` are new):

::: code-group
<<< @/code/steps/58-http/src/board/main.zig [board/main.zig]
<<< @/code/steps/58-http/src/board/web.zig [board/web.zig]
<<< @/code/steps/58-http/src/board/http.zig [board/http.zig]
<<< @/code/steps/58-http/src/board/protocol.zig [board/protocol.zig]
<<< @/code/steps/58-http/build.zig [build.zig]
<<< @/code/steps/58-http/src/main.zig [main.zig]
<<< @/code/steps/58-http/src/sim/root.zig [sim/root.zig]
<<< @/code/steps/58-http/src/sim/results.zig [sim/results.zig]
<<< @/code/steps/58-http/src/sim/db.zig [sim/db.zig]
<<< @/code/steps/58-http/src/sim/race.zig [sim/race.zig]
<<< @/code/steps/58-http/src/sim/sim.zig [sim/sim.zig]
<<< @/code/steps/58-http/src/sim/course.zig [sim/course.zig]
<<< @/code/steps/58-http/src/sim/course_format.zig [sim/course_format.zig]
<<< @/code/steps/58-http/src/sim/course_files.zig [sim/course_files.zig]
<<< @/code/steps/58-http/src/sim/pace.zig [sim/pace.zig]
<<< @/code/steps/58-http/src/sim/best.zig [sim/best.zig]
<<< @/code/steps/58-http/src/sim/save.zig [sim/save.zig]
<<< @/code/steps/58-http/src/sim/season.zig [sim/season.zig]
<<< @/code/steps/58-http/src/sim/field.zig [sim/field.zig]
<<< @/code/steps/58-http/src/sim/text.zig [sim/text.zig]
<<< @/code/steps/58-http/src/sim/map.zig [sim/map.zig]
<<< @/code/steps/58-http/src/stats.zig [stats.zig]
<<< @/code/steps/58-http/src/loop.zig [loop.zig]
<<< @/code/steps/58-http/src/keys.zig [keys.zig]
<<< @/code/steps/58-http/src/terminal.zig [terminal.zig]
<<< @/code/steps/58-http/src/screen.zig [screen.zig]
<<< @/code/steps/58-http/src/road.zig [road.zig]
<<< @/code/steps/58-http/src/input.zig [input.zig]
<<< @/code/steps/58-http/src/c/c.h [c/c.h]
<<< @/code/steps/58-http/src/c/pace.h [c/pace.h]
<<< @/code/steps/58-http/src/c/pace.c [c/pace.c]
<<< @/code/steps/58-http/tools/gen_courses.zig [tools/gen_courses.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/diffs/58-http.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/networking/58-http) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
