---
title: "A small lexer"
description: "Reading a richer text format in two stages: a lexer that cuts text into tokens as a state machine with labeled switch, then a reader; errors with line and column; and UTF-8, bytes against characters."
group: "File I/O"
order: 4
step: 46-lexer
---

# A small lexer

Course files are plain: `climb 2000 6` means 2000 metres at 6%. That's fine for a program, and unfriendly to a person
writing one by hand. They'd rather write this:

```text
# Heap Hill: one long drag
name "Heap Hill"
flat 1 km
climb 3 km 8%
descent 500 m -6%
```

Comments, a name with a space in it, units. Splitting on spaces doesn't cope with that: `"Heap Hill"` is two
pieces, `8%` is a number stuck to a symbol, `#` starts a comment anywhere on a line. This page is about reading text
like this properly. The same technique reads configuration files, programming languages (it's how the Zig compiler
starts), and, in the Socket.IO part, the text of a protocol.

## Two stages

The trick is to not do it all at once. First, a **lexer** cuts the text into **tokens**, the words of the format:

```text
climb 3 km 8%   # the steep one
```

```text
word "climb"  number "3"  word "km"  number "8"  percent  newline
```

Spaces and comments are gone. `8%` became two tokens. A string's quotes are gone, its spaces kept. Each token knows
where it started, for error messages.

Second, a **reader** (a parser) goes through the tokens and decides what they mean: a terrain word, then a
distance, then a gradient. It never thinks about spaces, comments or quotes; the lexer dealt with those.

Each stage is small and testable on its own, and each kind of mistake is caught by the stage that understands it: an
unclosed quote by the lexer, `clmb` by the reader.

## Tokens

A token is a kind, its text (a slice of the file: nothing copied), and where it is:

```zig
pub const Token = struct {
    kind: Kind,
    text: []const u8,
    at: Position,

    pub const Kind = enum { word, number, string, percent, newline, end };
};
```

`end` is a token too: "the file is over" is something the reader has to handle, and a token for it makes that a
normal case instead of a special one.

## The lexer is a state machine

Reading a token goes through **states**. At the start of a token, look at one character to decide what it is; inside
a word, keep going while there are letters; inside a string, keep going until the closing quote. Each state reads a
character and decides the next state.

Zig writes that directly, with a **labeled switch**: a `switch` with a label, where `continue :label value` jumps back
to the top of the switch with a new value.

```zig
state: switch (State.start) {
    .start => switch (lexer.text[lexer.pos]) {
        ' ', '\t', '\r' => {
            lexer.advance();
            continue :state .start;      // skip it, look again
        },
        '#' => continue :state .comment,
        'a'...'z', 'A'...'Z' => continue :state .word,
        else => return error.UnexpectedCharacter,
    },
    .comment => { ... continue :state .start; },
    .word => { ... return lexer.token(.word, start, start_at); },
}
```

It's a loop, but one where each pass says which case comes next, so the code reads like the diagram you'd draw of
the states. The compiler turns each `continue :state .x` into a jump straight to that prong, which is also why
lexers and interpreters in Zig are written this way: it's fast.

Note `'\r'` with the spaces: a file with Windows line endings ([Files and folders](/guide/file-io/43-files-and-folders))
just works.

## Looking ahead: a copy is a bookmark

The reader sometimes needs to look at the next token without taking it. After `3`, there may be a unit (`km`) or
not. The lexer is a small struct (the text, a position, a line and column), so a copy of it is a bookmark:

```zig
fn optional(reader: *Reader, kind: Token.Kind) ?Token {
    const bookmark = reader.lexer;               // a copy: where we are
    const token = reader.lexer.next() catch null;
    if (token != null and token.?.kind == kind) return token;
    reader.lexer = bookmark;                     // not what we wanted: put it back
    return null;
}
```

That's only this simple because the lexer owns no memory and changes nothing outside itself. A lexer reading from a
stream couldn't go back like this: it would keep one token of **lookahead** instead.

## Errors that say where

`readCourseFile` returns an error, and an error is only a name. The rest (where, what was found, a suggestion) goes
in a `Problem` the caller passes in:

```zig
var problem: course_format.Problem = undefined;
const file = course_format.readCourseFile(arena, text, &problem) catch |e| {
    try notes.print("note: courses/{s}:{d}:{d}: {s} \"{s}\"", .{ name, problem.at.line, problem.at.column, @errorName(e), problem.found });
    ...
};
```

```text
note: courses/heap-hill.txt:3:3: UnknownTerrain "clmb" (did you mean "climb"?); skipped
```

`file:line:column:` is the shape every compiler uses (Zig's own errors look like it), and editors understand it:
many will jump straight to that place. The suggestion is the edit distance from
[Part 5](/guide/data-structures/29-edit-distance): the terrain word within 2 edits of what was typed.

## Bytes are not characters

The column has to count something, and "characters" is less simple than it sounds. Zig strings are **bytes**,
and text is stored as **UTF-8**: an English letter is one byte, but `ô` is two, `€` is three,
and `😀` is four.

```zig
const name = "Côte";
name.len                                  // 5: bytes
try std.unicode.utf8CountCodepoints(name) // 4: characters
```

```text
43 c3 b4 74 65
C  ô     t  e
```

UTF-8 is built so you can tell: the first byte of a character is `0xxxxxxx` (plain ASCII) or `11xxxxxx`, and every
byte after the first in a character is `10xxxxxx`. So counting characters means counting the bytes that aren't
`10xxxxxx`, which is what the lexer's `advance` does for the column:

```zig
fn advance(lexer: *Lexer) void {
    const c = lexer.text[lexer.pos];
    lexer.pos += 1;
    if (c == '\n') {
        lexer.at = .{ .line = lexer.at.line + 1 };
    } else if (c & 0b1100_0000 != 0b1000_0000) lexer.at.column += 1;
}
```

Where it matters which you mean:

| Count in | For |
|---|---|
| bytes (`.len`) | memory, files, network messages, slicing |
| characters | what a person sees: columns, "a name of at most 24 characters" |

The course format limits a name to 24 characters, so `"Côte de Reñé à Été ôôôôô"` (24 characters, 35 bytes) is
fine. Limiting `.len` instead would refuse it while allowing 24 English letters, which isn't the rule anyone meant.

And bytes from a file might not be valid UTF-8 at all: `utf8CountCodepoints` then returns an error
(`error.Utf8InvalidStartByte` for a stray `\xff`), which the reader reports like any other problem. To go through a
string a character at a time, `std.unicode.Utf8View` gives each character as a slice of its bytes.

(Even "character" isn't the end of it: `é` can be one code point or two, `e` and an accent. Text editors deal with
that. For a column in an error message, code points are plenty.)

::: tip Try it
Write a course file with a name in your own language (Swahili, French, anything with characters outside English),
and one with a mistake on purpose. Check the column in the note is where your editor says.
:::

## In the game

`course_format.zig` is new. The tokens and the lexer:

<<< @/code/steps/46-lexer/src/course_format.zig#lexer

and the reader, which turns a course file into the plain lines `parseCourse` already reads, so nothing after it
changed:

<<< @/code/steps/46-lexer/src/course_format.zig#read

`loadCourses` uses it, and a file it can't read is skipped with a note. The step's two course files are in the new
format now:

<<< @/code/steps/46-lexer/courses/compile-pass.txt

Old course files still read: a plain number is metres, and a gradient doesn't need its `%`.

The game's files (`course_format.zig` is new; `course_files.zig` and the courses changed):

::: code-group
<<< @/code/steps/46-lexer/src/main.zig [main.zig]
<<< @/code/steps/46-lexer/src/course_format.zig [course_format.zig]
<<< @/code/steps/46-lexer/src/course_files.zig [course_files.zig]
<<< @/code/steps/46-lexer/courses/compile-pass.txt [courses/compile-pass.txt]
<<< @/code/steps/46-lexer/courses/linker-loop.txt [courses/linker-loop.txt]
<<< @/code/steps/46-lexer/src/best.zig [best.zig]
<<< @/code/steps/46-lexer/src/save.zig [save.zig]
<<< @/code/steps/46-lexer/src/course.zig [course.zig]
<<< @/code/steps/46-lexer/src/season.zig [season.zig]
<<< @/code/steps/46-lexer/src/sim.zig [sim.zig]
<<< @/code/steps/46-lexer/src/race.zig [race.zig]
<<< @/code/steps/46-lexer/src/loop.zig [loop.zig]
<<< @/code/steps/46-lexer/src/keys.zig [keys.zig]
<<< @/code/steps/46-lexer/src/terminal.zig [terminal.zig]
<<< @/code/steps/46-lexer/src/screen.zig [screen.zig]
<<< @/code/steps/46-lexer/src/road.zig [road.zig]
<<< @/code/steps/46-lexer/src/field.zig [field.zig]
<<< @/code/steps/46-lexer/src/text.zig [text.zig]
<<< @/code/steps/46-lexer/src/input.zig [input.zig]
<<< @/code/steps/46-lexer/src/map.zig [map.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/diffs/46-lexer.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/file-io/46-a-small-lexer) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
