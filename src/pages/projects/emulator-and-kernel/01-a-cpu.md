---
title: "A CPU"
description: "What a CPU does, RISC-V and why it suits learning, registers and memory, fetching and decoding 32-bit instructions with shifts and masks, scattered immediates, and executing the base integer instruction set."
group: "An emulator and a kernel"
order: 1
step: 01-cpu
---

# A CPU

Everything in this course ran on top of something: the operating system, the CPU, the machine. This project builds
those, in software. First a **CPU**: a program that does what a real processor does, one instruction at a time.
Then programs for it, compiled by Zig. Then a **kernel**: the code that runs with nothing beneath it, takes the CPU
back from programs on a timer, and lets two of them take turns. Each step runs the same files on **QEMU**, a widely
used machine emulator, so `rv`'s behaviour is checked against an independent one.

It builds on [structs](/guide/structure/10-structs), [binary files](/guide/file-io/45-binary-files),
[cross-compiling](/guide/build-system/50-dependencies-and-cross-compiling) and
[comptime](/guide/socket-io/61-socket-io-packets).

<img class="lesson-art" src="/art/agama-rv.svg" alt="Agama, the course's lizard, beside a chip whose pins carry the words fetch, decode and execute" width="400" height="300" />

## RISC-V

The CPU is **RISC-V** (said "risk five"): an instruction set designed at Berkeley in 2010, open for anyone to build,
and now in microcontrollers, phones' helper chips and servers. It's ideal for this because it's small and regular.
The base, **RV32I**, is 40 instructions, every one 32 bits long, with its fields in the same places. Everything else
(multiplication, floating point, compressed instructions) is an optional extension, and `rv` builds the base only.

## Registers, memory, a program counter

<<< @/code/projects/rv/steps/01-cpu/src/cpu.zig#cpu

Thirty-two **registers**, the CPU's own fast storage, each 32 bits. `x0` is special: it always reads as zero, and
writes to it are dropped (useful: `add x5, x0, x0` sets `x5` to 0). The **program counter**, `pc`, says where the
next instruction is. And memory, here RAM starting at `0x8000_0000`, which is where QEMU's `virt` machine puts
its RAM, so programs built for one run on the other:

<<< @/code/projects/rv/steps/01-cpu/src/cpu.zig#memory

RISC-V is little-endian, like the key-value log: the smallest byte first.

## Fetch, decode, execute

<<< @/code/projects/rv/steps/01-cpu/src/cpu.zig#step

That's the whole machine: load the 32-bit instruction at `pc`, look at its **opcode** (the low 7 bits) to see which
kind it is, do it, and move `pc` to the next one (4 bytes on), unless it was a jump or a branch.

### Decoding: fields in fixed places

Every instruction's fields sit at the same bit positions: the destination register `rd` in bits 7-11, the sources
`rs1` and `rs2` in 15-19 and 20-24. Decoding them is a shift and a truncation to the right width:

<<< @/code/projects/rv/steps/01-cpu/src/cpu.zig#decode

The **immediates** (constants inside the instruction) are the odd part: their bits are scattered, differently for each
format, so that the sign bit is always bit 31 and the register fields never move. Putting them back together is
shifts and masks, then **sign extension**: a 12-bit -1 must become a 32-bit -1. An arithmetic shift right (`>>` on a
signed integer) copies the sign bit down, which is exactly that.

### Executing

The arithmetic is one switch on `funct3`, with `funct7` choosing between pairs like add and sub:

<<< @/code/projects/rv/steps/01-cpu/src/cpu.zig#alu

The CPU has no types: a register is 32 bits, and **the instruction** decides what they mean. `slt` compares them as
signed numbers, `sltu` as unsigned; `sra` shifts copying the sign bit, `srl` shifts in zeros. Zig's `@bitCast`
between `u32` and `i32` is the same bits, read the other way, which is exactly what the hardware does.

## A program, by hand

There's no assembler yet, so the tests build instructions with a small encoder (the decoder, run backwards), and run
them:

<<< @/code/projects/rv/steps/01-cpu/src/cpu.zig#test-sum

```text
$ zig build run -- demo
109 instructions; in memory from 0x80000400: 0 1 1 2 3 5 8 13 21 34 55 89 144 233 377 610 987
```

The Fibonacci numbers below 1000, computed by an emulated RISC-V CPU and stored to its memory, in 109 instructions.

::: tip Try it
Change the demo to count down from 10 to 1 and store each number. Which branch instruction do you need?
:::

## In the project

`src/cpu.zig` is the CPU; `src/main.zig` the demo:

<<< @/code/projects/rv/steps/01-cpu/src/main.zig#demo

The project's files:

::: code-group
<<< @/code/projects/rv/steps/01-cpu/src/cpu.zig [cpu.zig]
<<< @/code/projects/rv/steps/01-cpu/src/main.zig [main.zig]
<<< @/code/projects/rv/steps/01-cpu/build.zig [build.zig]
<<< @/code/projects/rv/steps/01-cpu/build.zig.zon [build.zig.zon]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/emulator-and-kernel/01-a-cpu) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
