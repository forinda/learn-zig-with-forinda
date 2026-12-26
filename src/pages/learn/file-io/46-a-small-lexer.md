---
title: "A small lexer"
description: "Check your understanding of tokens, a lexer as a labeled-switch state machine, errors with positions, and UTF-8."
group: "File I/O"
order: 4
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 46-lexer
competency: "I can save data in a file format of my own, text or binary"
---

# A small lexer

**Read first:** [A small lexer](/guide/file-io/46-a-small-lexer) in the Guide. This lesson checks you understood it.

## Recall

::: quiz What does continue :state .word do inside a labeled switch?
- [ ] Skips to the next character and stays in the same prong
- [x] Jumps back to the top of the switch labeled state, with .word as the new value, so the .word prong runs next
- [ ] Ends the switch and returns .word
- [ ] Continues the enclosing while loop

A labeled switch is a loop where each pass names the case that comes next: a state machine.
:::

::: quiz "Côte" is 5 bytes. Why count characters for the column, not bytes?
- [ ] Bytes can't be counted in Zig
- [x] The column is for a person, who sees 4 characters: ô is two bytes in UTF-8
- [ ] Characters are always one byte in a file
- [ ] To make the lexer faster

Count the bytes that aren't `10xxxxxx`: every byte after a character's first one looks like that.
:::

## Predict

```zig
var lexer: Lexer = .init("descent 500 m -6% # down");
while (true) {
    const t = try lexer.next();
    std.debug.print("{s} ", .{@tagName(t.kind)});
    if (t.kind == .end) break;
}
```

::: quiz What does it print?
- [ ] word number word number word end
- [x] word number word number percent end
- [ ] word number unit number percent comment end
- [ ] word number word word percent end

`-6` is a number (a `-` starts one), `%` is its own token, and the comment is skipped.
:::

## Fix it

The lexer's `advance`, simplified:

```zig
if (c == '\n') {
    lexer.at = .{ .line = lexer.at.line + 1 };
} else lexer.at.column += 1;
```

```text
error: 'course_format.test.columns count characters, not bytes' failed:
       expected 13, found 14
```

::: quiz What's wrong?
- [ ] Lines should start at column 0
- [ ] The '\n' check should come second
- [x] Every byte moves the column, so ô (two bytes) counts twice: only bytes that start a character should
- [ ] The test's string has a typo

`else if (c & 0b1100_0000 != 0b1000_0000) lexer.at.column += 1;` skips the bytes that continue a character.
:::

## Build it

### Exercise

A `repeat` block in the course format, so a course of laps is short to write:

```text
repeat 3 {
    flat 2 km
    climb 500 m 5%
}
```

The lexer needs `{` and `}` tokens; the reader writes the lines inside the block that many times. Tests first: the
example gives six plain lines; a `repeat` without its `}` is an error at the `repeat`; `repeat 0` gives nothing.

```sh
zig build test --summary all
```

## Stretch

Design a feature of your own for the course file format (a `rest` segment with no riding, a `wind` line, named
sections), write down what it means in a comment at the top of `course_format.zig`, and build it, tests first.
Errors in it get a line, a column and, where it helps, a suggestion.
