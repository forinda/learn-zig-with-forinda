---
title: "A parser"
description: "Check your understanding of grammars, trees as data, recursive descent and precedence climbing, and readable errors."
group: "An interpreter"
order: 2
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 02-parser
competency: "I can turn text into a program a computer can run"
---

# A parser

**Read first:** [A parser](/projects/interpreter/02-a-parser) in Projects. This lesson checks you understood it.

## Recall

::: quiz Why are an expression's children indexes into one array instead of pointers?
- [ ] Pointers aren't allowed in unions
- [x] All expressions live in one array, built by appending and freed at once, and an index is half a pointer's size
- [ ] Indexes are faster to follow than pointers
- [ ] The parser doesn't know addresses yet

Zig's own compiler stores its tree the same way.
:::

::: quiz In precedence climbing, why is the right side of `+` read at the level above `+`?
- [ ] So `+` is right-associative
- [x] So a tighter operator to the right (`*`) is taken into the right side, and another `+` isn't: `8 - 2 - 1` is `(8 - 2) - 1`
- [ ] To skip brackets
- [ ] Python requires it

One level up: left to right for equal operators, tighter ones swallowed.
:::

::: quiz Why does the parser stop at 200 levels of nesting?
- [x] Each level is a recursive call; 10 000 opening brackets would overflow the stack
- [ ] Scripts longer than 200 lines are refused
- [ ] The AST array holds 200 nodes
- [ ] The VM has 200 registers

A crash from a stack overflow isn't an error message; a limit is.
:::

## Predict

```python
x = 1 + 2 * 3 - 4
```

::: quiz What does `ride tree` print?
- [ ] `(= x (+ 1 (- (* 2 3) 4)))`
- [x] `(= x (- (+ 1 (* 2 3)) 4))`
- [ ] `(= x (* (+ 1 2) (- 3 4)))`
- [ ] `(= x (- (* (+ 1 2) 3) 4))`

`*` first; then `+` and `-` left to right.
:::

## Fix it

```zig
return p.add(t.at, .{ .unary = .{ .op = .not, .operand = p.binary(4) } });
```

```text
src/parser.zig:150:75: error: expected type 'u32', found 'error{BadDedent,OutOfMemory,Syntax,TabIndent,TooDeep,UnexpectedCharacter}!u32'
src/parser.zig:150:75: note: cannot convert error union to payload type
```

::: quiz What's wrong?
- [ ] binary should return u32
- [x] binary can fail (a syntax error in the operand), so it needs `try`: `.operand = try p.binary(4)`
- [ ] .not takes no operand
- [ ] add needs an allocator

The error list is everything parsing can go wrong with, from the lexer up.
:::

## Build it

### Exercise

`x += 1`, `-=`, `*=` and `/=`: the lexer makes the four new tokens, and the parser turns `x += e` into the same tree
as `x = x + e`. Tests first: `ride tree` of `x += 2` is `(= x (+ x 2))`.

```sh
zig build test --summary all
```
