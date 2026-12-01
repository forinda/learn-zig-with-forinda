---
title: "Bytecode"
description: "Why walking a tree is slow, a stack machine and its instructions, compiling a tree (names resolved once, jumps patched later), a VM loop, disassembly as Python's dis shows it, and three ways measured."
group: "An interpreter"
order: 4
step: 04-bytecode
---

# Bytecode

The tree-walker works, and it's slow for a reason that has nothing to do with the script. To run `energy < 20` it
visits three nodes, switches on each kind, and looks up the name `energy` by comparing strings, every time, every
second, for every rider. The script never changes, so all that deciding could be done once. That's what a
**compiler** does: it turns the tree into **instructions** for a simple machine, deciding everything it can in
advance. CPython, Lua and the JVM all work this way.

## A stack machine

The machine has a **stack**: instructions push values onto it, and take their operands off it. `energy < 20` is
three instructions: push `energy`, push `20`, compare the top two and push the answer. No tree, no recursion, and
no names: `energy` became "input number 0" when the script was compiled.

<<< @/code/projects/ride/steps/04-bytecode/src/compile.zig#instr

## Compiling

The compiler walks the tree once, as the evaluator did, but instead of computing values it **emits** the
instructions that will:

<<< @/code/projects/ride/steps/04-bytecode/src/compile.zig#expressions

### Jumps, and patching them

An `if` becomes a conditional jump: if the condition is `False`, skip the block. But when the compiler emits that
jump it hasn't compiled the block yet, so it doesn't know where to jump to. It emits the jump with no target,
remembers where it is, compiles the block, and then **patches** the jump with the address it now knows:

<<< @/code/projects/ride/steps/04-bytecode/src/compile.zig#statements

<<< @/code/projects/ride/steps/04-bytecode/src/compile.zig#patch

`and` and `or` are jumps too, because they don't always look at their right side. `a and b` becomes: work out
`a`; if it's `False`, that's the answer, so leave it on the stack and jump past `b`; otherwise drop it and work out
`b`. Python had exactly this instruction for well over a decade, named `JUMP_IF_FALSE_OR_POP` (Python 3.12 replaced it
with smaller pieces).

### Reading the instructions

`ride disasm` prints the instructions with the source line each came from, the way Python's `dis` module does:

```text
$ zig build run -- disasm and.ride        # if energy < 20 and keen: return recover
  1    0  load_input            energy
       1  push                  20
       2  binary                <
       3  jump_if_false_or_pop  to 5
       4  load_input            keen
       5  jump_if_false         to 8
  2    6  push                  recover
       7  return
       8  end
```

Python 3.14's own `dis` on the same line, for comparison:

```text
  1           LOAD_NAME                0 (energy)
              LOAD_SMALL_INT          20
              COMPARE_OP              18 (bool(<))
              POP_JUMP_IF_FALSE       15 (to L2)
              NOT_TAKEN
              LOAD_NAME                1 (keen)
              TO_BOOL
              POP_JUMP_IF_FALSE        5 (to L1)
```

The same shape: load, load, compare, jump.

## The machine

The VM is one loop: fetch the instruction at `pc` (the **program counter**), do what it says, move on. A jump just
sets `pc`:

<<< @/code/projects/ride/steps/04-bytecode/src/vm.zig#run

<<< @/code/projects/ride/steps/04-bytecode/src/vm.zig#binary

The stack is a fixed array of 256 values: the parser's nesting limit of 200 means an expression can't need more. Like
the tree-walker, the VM has no errors: the checker already proved every `.boolean` and `.number` it reads.

## Two interpreters, one answer

There are now two ways to run a script, and they must always agree. A test **generates** random scripts that the
checker accepts (nested `if`s, `elif`s and `else`s, locals, every operator) and runs 2 000 of them on 50 random
inputs each, both ways:

<<< @/code/projects/ride/steps/04-bytecode/src/vm.zig#test-agree

This is **differential testing**: when you have two implementations of the same thing, each one tests the other. A
bug in the compiler (a jump patched one instruction off, an `or` compiled as an `and`) shows up as a disagreement on
some random script.

## Measured

`zig build bench -Doptimize=ReleaseFast`: a million decisions on random inputs, three ways:

<<< @/code/projects/ride/steps/04-bytecode/src/bench.zig#measure

```text
same answers all three ways: true
Zig (choosePlan)     6.8 ns a decision
tree-walker        140.3 ns a decision
bytecode VM         59.4 ns a decision
```

Bytecode is **2.4 times faster** than walking the tree, from deciding things once instead of every time. Zig is still
**9 times faster** than the VM: `choosePlan` compiles to a handful of machine instructions, while the VM works through
up to 37 instructions of its own, moving values on and off a stack in memory. Going further means a **JIT** (compiling scripts to
machine code while the program runs), which is what LuaJIT and V8 do, and many times the code.

::: tip Try it
Disassemble `riders/default.ride`: 37 instructions. Find the two `jump_if_false_or_pop`s from the last `if`, and
where each one lands.
:::

## In the project

`src/compile.zig`, `src/vm.zig` and `src/bench.zig` are new; `ride run` now uses the VM, and `ride disasm` is
new. The project's files:

::: code-group
<<< @/code/projects/ride/steps/04-bytecode/src/compile.zig [compile.zig]
<<< @/code/projects/ride/steps/04-bytecode/src/vm.zig [vm.zig]
<<< @/code/projects/ride/steps/04-bytecode/src/bench.zig [bench.zig]
<<< @/code/projects/ride/steps/04-bytecode/src/main.zig [main.zig]
<<< @/code/projects/ride/steps/04-bytecode/build.zig [build.zig]
<<< @/code/projects/ride/steps/04-bytecode/build.zig.zon [build.zig.zon]
<<< @/code/projects/ride/steps/04-bytecode/riders/default.ride [riders/default.ride]
<<< @/code/projects/ride/steps/04-bytecode/src/ast.zig [ast.zig]
<<< @/code/projects/ride/steps/04-bytecode/src/check.zig [check.zig]
<<< @/code/projects/ride/steps/04-bytecode/src/eval.zig [eval.zig]
<<< @/code/projects/ride/steps/04-bytecode/src/lexer.zig [lexer.zig]
<<< @/code/projects/ride/steps/04-bytecode/src/parser.zig [parser.zig]
<<< @/code/projects/ride/steps/04-bytecode/src/value.zig [value.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/projects/ride/diffs/04-bytecode.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/interpreter/04-bytecode) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
