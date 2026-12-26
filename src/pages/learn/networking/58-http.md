---
title: "HTTP"
description: "Check your understanding of HTTP requests and responses, parsing a head safely, std.http.Server and escaping."
group: "Networking"
order: 4
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 58-http
competency: "I can read and write a binary protocol: byte order, bit fields and framing"
---

# HTTP

**Read first:** [HTTP](/guide/networking/58-http) in the Guide. This lesson checks you understood it.

## Recall

::: quiz How does an HTTP client know where a response's body ends?
- [ ] At the next blank line
- [ ] When the connection closes, always
- [x] The head ends at a blank line; then Content-Length says how many bytes of body follow
- [ ] At a "." line

Blank-line framing for the head, a length for the body: that's what lets one connection carry many requests.
:::

::: quiz Why does readHead wait until the whole head is buffered before slicing it?
- [ ] To count the headers
- [x] A socket reader may move its buffered bytes when it reads more, and slices taken earlier would then point at the wrong bytes
- [ ] Headers must be parsed in reverse
- [ ] std.http.Server requires it

The tests used a fixed reader, which never moves, so they passed either way. A real connection is what would have failed.
:::

## Predict

```zig
_ = try parseRequestLine("GET / HTTP/1.1 extra");
```

::: quiz What happens?
- [ ] It parses: method GET, target /, version "HTTP/1.1 extra"
- [ ] It parses and ignores "extra"
- [x] error.BadRequestLine: a request line is exactly three words
- [ ] A crash: index out of bounds

Strict parsing: input that isn't exactly the shape you expect is refused, not guessed at.
:::

## Fix it

`writeEscaped`, missing a line:

```zig
'<' => try w.writeAll("&lt;"),
'>' => try w.writeAll("&gt;"),
'"' => try w.writeAll("&quot;"),
'\'' => try w.writeAll("&#39;"),
else => try w.writeByte(c),
```

```text
error: 'web.test.text from players is escaped in HTML' failed:
```

::: quiz What's missing, and why does it matter?
- [ ] Spaces must become &nbsp;
- [x] '&' => "&amp;": an unescaped & starts an entity, so "Heap &lt; co" typed as a name would show as "Heap < co", and escaping is no longer reliable
- [ ] Newlines must become <br>
- [ ] Nothing: & is harmless in HTML

`&` is escaped first in any HTML escaper; without it, text can pretend to be an escape.
:::

## Build it

### Exercise

`GET /rider/<name>`: a page with one rider's personal bests (`results.personalBests`), the name escaped; `404` for a
rider with no wins. Names may contain spaces, which a browser sends as `%20`: decode that one case (or look for
`std.Uri`'s percent-decoding). Tests first: a real request for a rider with wins, one with none, and a name with a
space.

```sh
zig build test --summary all
```
