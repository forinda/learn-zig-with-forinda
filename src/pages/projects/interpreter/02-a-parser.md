---
title: "A parser"
description: "A grammar, a tree as plain data (expressions in one array, linked by index), statements by recursive descent, expressions by precedence climbing, and errors a person can read: the line, a caret, and what was expected."
group: "An interpreter"
order: 2
step: 02-parser
---

# A parser

Tokens are words. A **parser** finds the sentences: which tokens belong together, and how. `energy < 20 and keen` is
an `and` of two things, the first a `<` of two things. That shape is a **tree**, and everything after this step
works on the tree, never on text again.

## The grammar

What the parser accepts, written in the usual notation (`|` is "or", `*` is "any number of", quotes are tokens):

```text
script      =  statement*
statement   =  "if" expr ":" block ("elif" expr ":" block)* ("else" ":" block)?
            |  "return" expr NEWLINE
            |  name "=" expr NEWLINE
block       =  NEWLINE INDENT statement+ DEDENT
expr        =  operands joined by operators, in Python's order (below)
```

Thanks to the lexer, a block is just tokens: INDENT, statements, DEDENT. The parser never counts spaces.

## The tree as data

<<< @/code/projects/ride/steps/02-parser/src/ast.zig#ast

Two choices here. Expressions and statements are **tagged unions** ([Part 3](/guide/structure/13-tagged-unions)):
each node is one of a few kinds, and a `switch` must handle every kind. And an expression's children are **indexes**
into one array of expressions, not pointers. All of a script's expressions are in one place, built by appending,
freed in one go, and an index is 4 bytes where a pointer is 8. Compilers like Zig's own do the same, for the same
reasons.

`elif` doesn't need its own node: `if a ... elif b ... else ...` is `if a ... else (if b ... else ...)`, which is
how Python's own tree represents it too.

## Statements: recursive descent

Each kind of statement gets a function that reads exactly that statement, calling the others for its parts. An
`if` reads its condition with the expression function and its block with the block function, which reads
statements, which may be `if`s again. The functions call each other as the grammar nests, which is why it's called
**recursive descent**:

<<< @/code/projects/ride/steps/02-parser/src/parser.zig#statements

## Expressions: precedence climbing

`1 + 2 * 3` is 7, not 9: `*` binds more tightly than `+`. Python's order, from loosest to tightest:

| Binds | Operators |
|---|---|
| loosest | `or` |
| | `and` |
| | `not` |
| | `== != < <= > >=` |
| | `+ -` |
| tightest | `* /` |

**Precedence climbing** handles all of them in one loop. Read an operand. While the next token is an operator that
binds at least as tightly as the level you're at, take it, and read its right-hand side at the level just above it.
A tighter operator further right is swallowed by that right-hand side; a looser one ends it:

<<< @/code/projects/ride/steps/02-parser/src/parser.zig#expressions

The operands (a number, a name, `not x`, `-x`, or brackets) come from `prefix`:

<<< @/code/projects/ride/steps/02-parser/src/parser.zig#prefix

`ride tree` prints the tree with brackets, so precedence becomes visible:

```text
$ zig build run -- tree riders/default.ride
(if (< energy 20)
  (return recover)
)
(if (and (== plan recover) (< energy 60))
  (return recover)
)
(if (< to_go 1000)
  (return attack)
)
(if (and (and (== terrain climb) keen) (> energy 50))
  (return attack)
)
(return steady)
```

<<< @/code/projects/ride/steps/02-parser/src/parser.zig#test-precedence

One rule of Python's is left out on purpose: `a < b < c`, which Python reads as `a < b and b < c`. In `ride` it's
an error that says what to write instead. It's a surprise in most languages, and a script for a game is better off
without surprises.

## Errors people can read

A parser meets more broken programs than working ones: every script is broken while it's being written. So each error
says where, what was expected, and what was found instead, and `ride` prints the line with a caret under the place,
as Zig does:

<<< @/code/projects/ride/steps/02-parser/src/main.zig#report

```text
b1.ride:1:15: error: expected ':' after the condition, found the end of the line
    if energy < 20
                  ^
b2.ride:2:1: error: expected an indented block after the statement on line 1
    return attack
    ^
b3.ride:1:21: error: comparisons can't be chained: write `a < b and b < c`
    tired = energy < 20 <
                        ^
```

### Never crash, never overflow

Two tests make sure no input can crash the parser. One takes the game's script and damages it 20 000 ways (deleting
pieces, inserting stray characters, tabs, colons) and requires a tree or a proper error every time. The other is
10 000 opening brackets: each one is a recursive call, and without a limit that many would overflow the stack. The
parser counts how deeply it's nested and stops at 200 with an error:

<<< @/code/projects/ride/steps/02-parser/src/parser.zig#fuzz

::: tip Try it
`ride tree` on `x = not a == b and c`, `x = -energy * 2` and `x = (1 + 2) * 3 - 4 / 2`. Predict each tree first.
:::

## In the project

`src/ast.zig` and `src/parser.zig` are new; `main.zig` has `ride check` and `ride tree`. The project's files:

::: code-group
<<< @/code/projects/ride/steps/02-parser/src/parser.zig [parser.zig]
<<< @/code/projects/ride/steps/02-parser/src/ast.zig [ast.zig]
<<< @/code/projects/ride/steps/02-parser/src/main.zig [main.zig]
<<< @/code/projects/ride/steps/02-parser/build.zig [build.zig]
<<< @/code/projects/ride/steps/02-parser/build.zig.zon [build.zig.zon]
<<< @/code/projects/ride/steps/02-parser/riders/default.ride [riders/default.ride]
<<< @/code/projects/ride/steps/02-parser/src/lexer.zig [lexer.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/projects/ride/diffs/02-parser.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/interpreter/02-a-parser) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
