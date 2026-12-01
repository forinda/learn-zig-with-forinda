---
title: "A lexer"
description: "What an interpreter is and the steps from text to a running program, a language for computer riders that looks like Python, tokens with positions, and Python's rule for blocks: indentation turned into INDENT and DEDENT."
group: "An interpreter"
order: 1
step: 01-lexer
---

# A lexer

Tour's computer riders decide what to do with four rules, written in Zig and compiled into the game. To change how
they race, you change the game. This project gives them a language instead: `ride`, small and shaped like Python,
in which a rider's tactics are a script anyone can write, and the game runs it every second of the race. The game's
own rules, as a script:

<<< @/code/projects/ride/steps/01-lexer/riders/default.ride

Building it is building an **interpreter**: a program that runs programs written in another language. Python's own
`python` is one. It's done in steps, each turning one form into the next:

| Step | In | Out |
|---|---|---|
| **lexer** (this page) | text | tokens: `if`, `energy`, `<`, `20`, `:` |
| **parser** | tokens | a tree: an `if` whose condition is `<` of `energy` and `20` |
| **checker** | a tree | the same tree, or an error: is every name known, every type right? |
| **evaluator** | a tree and the race's numbers | a plan: `steady`, `attack` or `recover` |
| **compiler and VM** | a tree | instructions, and a machine that runs them faster |

The last step puts `ride` in Tour, and the game's own rules as that script give exactly the same races.
It builds on [the lexer of Part 8](/guide/file-io/46-a-small-lexer), [tagged unions](/guide/structure/13-tagged-unions)
and [computer riders](/guide/chance-and-computer-riders/41-computer-riders).

<img class="lesson-art" src="/art/agama-ride.svg" alt="Agama, the course's lizard, pointing at a script on a scroll" width="400" height="300" />

## Why a language this small

`ride` has `if`, `elif`, `else`, `return`, names, numbers, comparisons and arithmetic. It has no loops and no
functions, on purpose. The game runs every computer rider's script every second of every race; a script with a loop
could run forever and freeze the race. Without loops, a script runs each line at most once, so it always ends, and
quickly. Choosing what a language leaves out is part of designing it.

## Tokens

A **lexer** (or tokenizer) cuts text into **tokens**: the words, numbers and symbols the language is made of, each
with what kind it is and where it was:

<<< @/code/projects/ride/steps/01-lexer/src/lexer.zig#tokens

Keywords are found after reading a word: read letters, then look the word up in a table, and if it's `if` or `and`
it's that keyword, otherwise it's a name. `std.StaticStringMap` builds that table at compile time.

The reading itself is a state machine, the [labeled switch](/guide/file-io/46-a-small-lexer) from Part 8: `continue
:state .name` jumps to the prong that reads a name:

<<< @/code/projects/ride/steps/01-lexer/src/lexer.zig#next

`ride tokens` shows what the lexer makes of the game's script:

```text
$ zig build run -- tokens riders/default.ride
2:1 kw_if if
2:4 name energy
2:11 less <
2:13 number 20
2:15 colon :
2:16 newline
3:1 indent
3:5 kw_return return
3:12 name recover
3:19 newline
4:1 dedent
4:1 kw_if if
```

Every token keeps its line and column, so every later error can point at the exact place.

## Blocks by indentation

Python, and `ride`, have no `{` and `}`: a block is the lines indented under the line that opens it. The parser
shouldn't have to measure spaces, so the lexer turns indentation into tokens, exactly as Python's own lexer does:

- a line indented **further** than the one before opens a block: an **INDENT** token;
- a line indented **less** closes blocks, one **DEDENT** for each;
- blank lines and comment-only lines don't count at all.

The lexer keeps a **stack** of the indent widths of the blocks open now. At the start of each line it compares:

<<< @/code/projects/ride/steps/01-lexer/src/lexer.zig#indentation

One line can close several blocks at once, and `next` returns one token at a time, so the DEDENTs still owed are
counted (`dedents`) and handed out on the next calls. A width that doesn't match any open block is an error, in
Python's own words, because Python found it first:

```text
$ cat bad-indent.ride
if energy < 20:
    x = 1
  return attack
$ zig build run -- tokens bad-indent.ride
bad-indent.ride:3:3: error: unindent does not match any outer indentation level
```

(Python 3 says the same: `IndentationError: unindent does not match any outer indentation level`.)

<<< @/code/projects/ride/steps/01-lexer/src/lexer.zig#test-indent

Tabs are refused outright ("indent with spaces, not tabs"): Python allows them and then has to decide how wide a tab
is, which is a whole page of its documentation.

::: tip Try it
Change `riders/default.ride`: indent one line by two spaces instead of four, add a blank line in a block, put a
comment at the end of a line. Run `ride tokens` each time.
:::

## In the project

`src/lexer.zig` is the lexer; `src/main.zig` is `ride tokens`:

<<< @/code/projects/ride/steps/01-lexer/src/main.zig#tokens

The project's files:

::: code-group
<<< @/code/projects/ride/steps/01-lexer/src/lexer.zig [lexer.zig]
<<< @/code/projects/ride/steps/01-lexer/src/main.zig [main.zig]
<<< @/code/projects/ride/steps/01-lexer/riders/default.ride [riders/default.ride]
<<< @/code/projects/ride/steps/01-lexer/build.zig [build.zig]
<<< @/code/projects/ride/steps/01-lexer/build.zig.zon [build.zig.zon]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/interpreter/01-a-lexer) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
