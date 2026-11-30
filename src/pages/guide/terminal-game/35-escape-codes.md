---
title: "Escape codes"
description: "How a terminal reads ESC [ as instructions: moving the cursor, clearing, colours, hiding the cursor; building a whole frame and writing it once; terminals or not; Windows."
group: "A terminal game"
order: 3
step: 35-escape-codes
---

# Escape codes

The race scrolls past as lines of text: by the finish, the first kilometre is far off the top of the screen. A game
draws a **frame**: the whole picture, in the same place, redrawn as things change. A terminal can do that. Text
written to it isn't only printed: certain byte sequences are read as instructions to move the cursor, clear the
screen or change colour. They're called **escape codes**, because they start with the escape character.

## ESC [ and an instruction

Every code here starts with ESC (byte 27, written `"\x1b"` in Zig) and `[`, then a few characters saying what to
do:

| Code | Does |
|---|---|
| `ESC[H` | cursor to the top-left |
| `ESC[{row};{column}H` | cursor to a row and column (from 1) |
| `ESC[2J` | clear the whole screen |
| `ESC[K` | clear from the cursor to the end of the line |
| `ESC[?25l`, `ESC[?25h` | hide, show the cursor |
| `ESC[33m`, `ESC[32m`, `ESC[1m` | yellow text, green text, bold |
| `ESC[0m` | back to plain text |

```zig
try out.writeAll("plain \x1b[33myellow\x1b[0m \x1b[1;32mbold green\x1b[0m\n");
try out.writeAll("\x1b[2;10Hrow 2, column 10\n");
```

On a terminal you see colours and text jump to row 2. The bytes themselves, piped through `cat -v` (which shows ESC
as `^[`):

```text
plain ^[[33myellow^[[0m ^[[1;32mbold green^[[0m
^[[2;10Hrow 2, column 10
```

Codes can be combined with `;`: `ESC[1;32m` is bold and green.

## Drawing a frame

Redrawing a frame is: go to the top-left, write every row, and on each row clear whatever's left of the last frame
(a row that got shorter would otherwise keep the end of the old one):

```zig
try w.writeAll(home);
for (0..screen.height) |y| {
    try w.writeAll(screen.row(y));
    try w.writeAll(clear_line ++ "\n");
}
```

Not `ESC[2J` every frame: clearing the whole screen and then drawing shows a blank screen for an instant, every frame:
**flicker**. Writing over the old frame, line by line, never shows a blank one.

### Build it, then write it once

Draw the frame into memory first (the `Screen` from [Pointers](/guide/terminal-game/34-pointers)), then send it in
one write, and flush. A frame written piece by piece, with work in between, can be caught half-drawn.

## A terminal, or not?

Escape codes are for terminals. Redirected to a file (`./tour > race.txt`), piped (`./tour | less`), or run by CI,
they're just strange bytes in the output. Ask first:

```zig
const live = try std.Io.File.stdout().isTty(io);
```

```text
stdout is a terminal: false     (./e > out.txt)
stdout is a terminal: true      (in a terminal)
```

and only draw frames when it's `true`. The game keeps its plain output for everything else, so the course's checks
(which run the game with no terminal) see the same race as before.

### Windows

Windows terminals understand these codes, but the older console needs them switched on first:
`std.Io.File.stdout().enableAnsiEscapeCodes(io)` does that (and fails if it can't, so fall back to plain output).

::: tip Try it
Write a program that counts from 1 to 10 on the same spot: for each number, `ESC[H`, the number, `ESC[K`, a flush,
and a `io.sleep(.fromMilliseconds(200), .awake)`. Then run it with its output sent to a file, and look at the file
with `cat -v`.
:::

## Which output when

| Output goes to | Write | Because |
|---|---|---|
| a terminal, and things change in place | frames: `ESC[H`, rows with `ESC[K` | a picture that updates without scrolling |
| a terminal, a stream of events | lines | scrollback is the history |
| a file or a pipe | lines, no escape codes | the reader is a program, or a person reading later |
| colour that carries meaning | colour plus something else (a letter, a mark) | not everyone sees colour, and some terminals have none |

## In the game

On a terminal, the race is now a live frame: the course, the time, the road, the ruler and the feed, redrawn in
place at each kilometre, you in yellow and the leader in bold green. A new file, `terminal.zig`, with the codes and
the frame writer:

<<< @/code/steps/35-escape-codes/src/terminal.zig#codes

<<< @/code/steps/35-escape-codes/src/terminal.zig#write-frame

`Screen` gains a view: rows of one screen as a screen of their own, sharing its cells, so the road's three rows can
be drawn into the middle of a taller frame:

<<< @/code/steps/35-escape-codes/src/screen.zig#view

In `main`, the game goes live only on a real terminal:

<<< @/code/steps/35-escape-codes/src/main.zig#live

In `playRace`, live, the screen is cleared and the cursor hidden (and brought back however the race ends):

<<< @/code/steps/35-escape-codes/src/main.zig#live-start

and at each kilometre, a frame instead of lines (with a pause long enough to watch; the [game
loop](/guide/terminal-game/37-the-game-loop) does this properly):

<<< @/code/steps/35-escape-codes/src/main.zig#live-mark

<<< @/code/steps/35-escape-codes/src/main.zig#draw-live

The tests check the frame's bytes:

<<< @/code/steps/35-escape-codes/src/terminal.zig#tests

Run it in a terminal (or copy `code/steps/35-escape-codes`): the race plays out as frames. One of them, as text:

```text
Compile Pass  km 6  11:51

----------------------FE--------------------------
|..|...|...|...|...|...|...|...|...|...|...|...|..
                       ^ you

  km 4: Buffer leads
  foot of the climb: Buffer leads
  ...
```

With its output in a file (`zig build run > race.txt`), you get the lines of the last step, unchanged.

The game's files (`terminal.zig` is new; `screen.zig` and `main.zig` changed):

::: code-group
<<< @/code/steps/35-escape-codes/src/main.zig [main.zig]
<<< @/code/steps/35-escape-codes/src/terminal.zig [terminal.zig]
<<< @/code/steps/35-escape-codes/src/screen.zig [screen.zig]
<<< @/code/steps/35-escape-codes/src/road.zig [road.zig]
<<< @/code/steps/35-escape-codes/src/race.zig [race.zig]
<<< @/code/steps/35-escape-codes/src/course.zig [course.zig]
<<< @/code/steps/35-escape-codes/src/field.zig [field.zig]
<<< @/code/steps/35-escape-codes/src/text.zig [text.zig]
<<< @/code/steps/35-escape-codes/src/input.zig [input.zig]
<<< @/code/steps/35-escape-codes/src/map.zig [map.zig]
<<< @/code/steps/35-escape-codes/src/season.zig [season.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/diffs/35-escape-codes.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/terminal-game/35-escape-codes) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
