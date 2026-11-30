---
title: "Reading keys"
description: "Cooked and raw mode, termios, reading without waiting, keys as byte sequences and decoding them across reads, always restoring the terminal, and Windows."
group: "A terminal game"
order: 4
step: 36-raw-keys
---

# Reading keys

Every answer so far has been a line: type, press Enter, the program gets the line. A game can't wait for Enter.
Pause, quit, ride harder: each has to work the moment the key goes down, and the race can't stop to wait when no
key is pressed. Both are the terminal's decisions, not your program's, and the terminal can be told to decide
differently.

## Cooked and raw

By default a terminal is in **cooked** mode: it collects what you type, lets you fix it with backspace, shows it
(echo), and hands the program the whole line when you press Enter. That's what `askLine` relies on.

In **raw** mode the terminal does none of that: each key goes to the program as it's pressed, nothing is shown,
and backspace is just another key. On Linux and macOS the setting lives in a `termios` structure:

```zig
const original = try std.posix.tcgetattr(stdin.handle);
var raw = original;
raw.lflag.ICANON = false; // keys one at a time, not a line at a time
raw.lflag.ECHO = false;   // and not printed
try std.posix.tcsetattr(stdin.handle, .NOW, raw);
```

Keep the `original`: the terminal must get it back.

## Reading without waiting

A read normally waits until there's something to read. Two more settings make it return at once, with 0 bytes when
no key has been pressed:

```zig
raw.cc[@intFromEnum(std.posix.V.MIN)] = 0;  // return with 0 bytes rather than wait for 1
raw.cc[@intFromEnum(std.posix.V.TIME)] = 0; // and don't wait any time for them either
const n = try std.posix.read(stdin.handle, &buf);
```

Now a game loop can ask "any keys?" every frame and carry on either way.

## Keys are bytes

Pressing `w`, then the up arrow, gives four bytes:

```text
read 4 bytes: { 119, 27, 91, 65 }
```

`w` is 119. The up arrow is three bytes: ESC (27), `[` (91), `A` (65): the same kind of escape sequence the program
writes to colour text, now coming the other way. Down, right and left end in `B`, `C`, `D`; other keys (function
keys, shift-tab) send longer sequences.

### Decoding, across reads

A read returns whatever bytes have arrived, and an arrow's three bytes can arrive in two reads: `ESC [` now, `A`
next frame. So the decoder can't look at one read at a time; it has to remember where it got to:

```mermaid
flowchart TB
    plain["plain: a byte is a key"] -- "ESC" --> esc["after ESC"]
    esc -- "[" --> seq["in a sequence"]
    esc -- "anything else" --> plain
    seq -- "A B C D: an arrow" --> plain
    seq -- "0-9 ;" --> seq
```

An ESC with nothing after it is the Escape key itself, which the decoder can only know when no more bytes come
(`flush`). A sequence it doesn't know (shift-tab is `ESC [ Z`) is skipped whole, instead of turning into the letters
`[` and `Z`.

## Always give the terminal back

A program that ends in raw mode leaves the terminal raw: nothing you type shows, Enter doesn't work as you expect.
So restoring it is part of entering it:

```zig
const raw = try RawMode.enter(stdin);
defer raw.leave(stdin); // every way out: the end, an early return, an error
```

`defer` covers returns and errors. It doesn't cover a **panic** (the program stops at once) or being killed: if a
terminal is ever left raw, type `reset` (or `stty sane`) and Enter, even though you can't see it.

Only be raw while you need it. The game enters raw mode when a live race starts and leaves when it ends, so the
questions before and after still read whole lines.

## Windows

Windows consoles have the same idea with different calls: `GetConsoleMode`/`SetConsoleMode` to switch off line input
and echo (and switch on "virtual terminal input", so arrows arrive as the same `ESC [ A` sequences), and
`WaitForSingleObject` with a timeout of 0 to ask whether a key is waiting. Zig 0.17's standard library doesn't wrap
them, so the game declares them itself, as functions in `kernel32.dll`:

```zig
extern "kernel32" fn GetConsoleMode(console: HANDLE, mode: *u32) callconv(.winapi) c_int;
```

`builtin.os.tag == .windows` picks which code is compiled, so each system only compiles its own. (Calling
functions from outside Zig is Part 11's subject; this is a first taste.)

::: tip Try it
In raw mode, print the bytes of every key you press, until you press `q`. Try the arrows, Backspace, Tab, Escape
and a function key. Which keys send more than one byte?
:::

## Which input when

| You need | Use | Because |
|---|---|---|
| an answer, a name, a number | cooked mode, read a line | editing and echo for free |
| keys that act at once (a game, a menu) | raw mode | each key as it's pressed |
| to keep running when no key is pressed | raw mode with `MIN` 0 and `TIME` 0 (or poll) | the read returns at once |
| arrows and special keys | a decoder that keeps its state between reads | sequences arrive split |
| no terminal (a pipe, a file, CI) | no raw mode at all | there's no terminal to set |

## In the game

In a live race, `q` leaves it and space pauses. A new file, `keys.zig`: the decoder,

<<< @/code/steps/36-raw-keys/src/keys.zig#decode

and raw mode, for both kinds of system, with a read that never waits:

<<< @/code/steps/36-raw-keys/src/keys.zig#raw

In `playRace`, raw mode for the length of a live race only:

<<< @/code/steps/36-raw-keys/src/main.zig#raw-use

Between frames, instead of a plain sleep, a wait that reads keys:

<<< @/code/steps/36-raw-keys/src/main.zig#wait

<<< @/code/steps/36-raw-keys/src/main.zig#wait-keys

(`main` also only goes live when both stdout and stdin are terminals.) The tests feed the decoder bytes:

<<< @/code/steps/36-raw-keys/src/keys.zig#tests

Run it in a terminal (or copy `code/steps/36-raw-keys`), and during the race press space twice, then `q`:

```text
Race again? (y/n)
```

follows straight after `you left the race`, and what you type there shows as you type it: the terminal is back in
cooked mode.

The game's files (`keys.zig` is new; `main.zig` changed):

::: code-group
<<< @/code/steps/36-raw-keys/src/main.zig [main.zig]
<<< @/code/steps/36-raw-keys/src/keys.zig [keys.zig]
<<< @/code/steps/36-raw-keys/src/terminal.zig [terminal.zig]
<<< @/code/steps/36-raw-keys/src/screen.zig [screen.zig]
<<< @/code/steps/36-raw-keys/src/road.zig [road.zig]
<<< @/code/steps/36-raw-keys/src/race.zig [race.zig]
<<< @/code/steps/36-raw-keys/src/course.zig [course.zig]
<<< @/code/steps/36-raw-keys/src/field.zig [field.zig]
<<< @/code/steps/36-raw-keys/src/text.zig [text.zig]
<<< @/code/steps/36-raw-keys/src/input.zig [input.zig]
<<< @/code/steps/36-raw-keys/src/map.zig [map.zig]
<<< @/code/steps/36-raw-keys/src/season.zig [season.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/diffs/36-raw-keys.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/terminal-game/36-reading-keys) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
