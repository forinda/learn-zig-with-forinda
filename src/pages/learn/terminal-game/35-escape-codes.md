---
title: "Escape codes"
description: "Check your understanding of escape codes, drawing frames without flicker, and terminals or not."
group: "A terminal game"
order: 3
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 15
step: 35-escape-codes
competency: "I can draw a frame of text and redraw it smoothly"
---

# Escape codes

**Read first:** [Escape codes](/guide/terminal-game/35-escape-codes) in the Guide. This lesson checks you understood
it.

## Recall

::: quiz Why does each row of a frame end with ESC[K?
- [ ] To move to the next row
- [x] To clear what's left of the previous frame on that row, in case this row is shorter
- [ ] To reset the colour
- [ ] Terminals need it to show the row

`ESC[K` clears from the cursor to the end of the line. Without it, a row that got shorter keeps the end of the old
one.
:::

::: quiz Why not start every frame with ESC[2J (clear the screen)?
- [ ] It's not supported on Windows
- [ ] It moves the cursor to the bottom
- [x] The screen is blank for a moment before the frame is drawn, every frame: it flickers
- [ ] It clears the scrollback too

Writing over the old frame, row by row, never shows a blank screen. The game clears once, when the race starts.
:::

## Predict

```zig
try out.writeAll("km \x1b[1m5\x1b[0m done\n");
```

run as `./tour | cat -v`:

::: quiz What do you see?
- [ ] km 5 done, with 5 in bold
- [x] km ^[[1m5^[[0m done
- [ ] km \x1b[1m5\x1b[0m done
- [ ] km 5 done, plain

Through a pipe there's no terminal to interpret the codes; `cat -v` shows the ESC byte as `^[` and the rest as it is.
The `\x1b` is how Zig source writes that byte; it isn't in the output.
:::

## Fix it

A program that always draws frames, run with its output sent to a file:

```sh
./tour > race.txt
cat -v race.txt
```

```text
plain ^[[33myellow^[[0m ^[[1;32mbold green^[[0m
^[[2;10Hrow 2, column 10
```

::: quiz What's the fix?
- [x] Check std.Io.File.stdout().isTty(io) and only write escape codes when it's true
- [ ] Call enableAnsiEscapeCodes before writing
- [ ] Flush after every escape code
- [ ] Use std.debug.print for the codes

A file isn't a terminal: it stores the codes as bytes. Ask first and write plain lines when there's no terminal.
`enableAnsiEscapeCodes` switches them on for a Windows console; it can't make a file a terminal.
:::

## Build it

### Exercise

Colour every rider, not just you and the leader: give each letter A to H its own colour (codes `ESC[31m` to
`ESC[36m` and `ESC[91m` to `ESC[96m` are six plus six to choose from), with you and the leader still standing out
(bold, `ESC[1m`). Test first with a 3-letter screen: each letter is wrapped in its own colour code and a reset, and
no code appears around the dots and dashes of the road.

```sh
zig build test --summary all
```
