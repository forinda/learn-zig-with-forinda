---
title: "A lexer"
description: "Check your understanding of an interpreter's steps, tokens with positions, keywords, and indentation turned into INDENT and DEDENT."
group: "An interpreter"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 01-lexer
competency: "I can turn text into a program a computer can run"
---

# A lexer

**Read first:** [A lexer](/projects/interpreter/01-a-lexer) in Projects. This lesson checks you understood it.

## Recall

::: quiz Why does ride have no loops?
- [ ] Loops are hard to parse
- [x] The game runs every script every second; without loops a script always ends, so it can never freeze a race
- [ ] Python doesn't have loops
- [ ] The VM can't jump backwards

What a language leaves out is a design decision too.
:::

::: quiz Why does the lexer turn indentation into INDENT and DEDENT tokens?
- [ ] To save memory
- [x] So the parser sees blocks as tokens, like braces, and never has to count spaces
- [ ] Because tabs are refused
- [ ] Python requires it

Python's own lexer does exactly this.
:::

::: quiz How does the lexer tell the keyword `if` from a name like `iffy`?
- [ ] Keywords are written in capitals
- [ ] It checks the next character
- [x] It reads the whole word, then looks it up in a table of keywords; anything not in the table is a name
- [ ] Names must start with an underscore

`std.StaticStringMap` builds the table at compile time.
:::

## Predict

```python
if a:
    if b:
        x = 1
y = 2
```

::: quiz How many DEDENT tokens come just before `y`?
- [ ] 0
- [ ] 1
- [x] 2
- [ ] 4

`y` is back at the top level: it closes both blocks, one DEDENT each, both at 4:1.
:::

## Fix it

```zig
return l.token(keywords.get(l.text[start..l.pos]), start, start_at);
```

```text
src/lexer.zig:132:44: error: expected type 'lexer.Token.Kind', found '?lexer.Token.Kind'
src/lexer.zig:132:44: note: cannot convert optional to payload type
```

::: quiz What's missing?
- [ ] `.?`: every word is a keyword
- [x] `orelse .name`: get returns null for a word that isn't a keyword, and then it's a name
- [ ] A try
- [ ] keywords must be a var

A word not in the table is the common case, not an error.
:::

## Build it

### Exercise

String literals: `"text"` in double quotes, a token of kind `string` whose text is without the quotes, for messages
later. A string that reaches the end of its line is an error at its opening quote. Tests first.

```sh
zig build test --summary all
```
