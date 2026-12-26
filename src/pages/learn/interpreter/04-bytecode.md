---
title: "Bytecode"
description: "Check your understanding of stack machines, compiling with patched jumps, short-circuit and/or, and differential testing."
group: "An interpreter"
order: 4
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 04-bytecode
competency: "I can make an interpreter fast and safe to embed"
---

# Bytecode

**Read first:** [Bytecode](/projects/interpreter/04-bytecode) in Projects. This lesson checks you understood it.

## Recall

::: quiz Why is bytecode faster than walking the tree?
- [ ] Bytecode is compiled to machine code
- [x] Decisions made once at compile time (names to slots and input numbers, the shape of each expression) aren't made again every run
- [ ] The tree-walker is written badly
- [ ] The VM runs on several threads

2.4 times faster on the same script, from not repeating work.
:::

::: quiz Why are jumps patched after the block is compiled?
- [ ] To make them faster
- [x] When the jump is emitted, the compiler doesn't yet know where the block ends
- [ ] Jumps can only go backwards
- [ ] Zig requires it

Emit with no target, remember where, fill it in later.
:::

::: quiz What does differential testing compare?
- [ ] Two versions of the same test
- [x] Two implementations (tree-walker and VM) on the same random scripts and inputs: any disagreement is a bug in one
- [ ] The VM against Python
- [ ] Old and new benchmarks

Each implementation tests the other.
:::

## Predict

```python
return attack
```

::: quiz What does `ride disasm` print?
- [ ] `return attack`
- [x] push attack, return, end
- [ ] load attack, return
- [ ] end only

The constant is pushed; return takes it; `end` follows every script, here never reached.
:::

## Fix it

`disassemble` without its `.@"return", .end => {}` prong:

```text
src/compile.zig:157:9: error: switch must handle all possibilities
src/compile.zig:27:5: note: unhandled enumeration value: 'return'
src/compile.zig:28:5: note: unhandled enumeration value: 'end'
```

::: quiz Why is this an error and not just nothing printed?
- [ ] return and end need operands
- [x] A switch on a tagged union must handle every tag; adding an instruction later forces every switch to decide what to do with it
- [ ] Zig can't print empty operands
- [ ] The disassembler needs an else

The compiler finds every place a new instruction must be handled.
:::

## Build it

### Exercise

Constant folding: when both sides of a binary operator are constants (`2 * 3`), the compiler pushes the answer (6)
instead of emitting three instructions. Tests first: `ride disasm` of `x = 2 * 3 + energy` has a `push 6`; the
differential test still passes.

```sh
zig build test --summary all
```
