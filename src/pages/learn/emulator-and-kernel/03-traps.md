---
title: "Traps"
description: "Check your understanding of privilege modes, CSRs, traps and mret, saving registers, and system calls."
group: "An emulator and a kernel"
order: 3
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 03-traps
competency: "I can write code that runs with no operating system beneath it"
---

# Traps

**Read first:** [Traps](/projects/emulator-and-kernel/03-traps) in Projects. This lesson checks you understood it.

## Recall

::: quiz What does a trap save, and where does it go?
- [ ] All registers, to the stack
- [x] Where it happened (mepc), why (mcause, mtval) and the previous mode (mstatus), then it jumps to mtvec in machine mode
- [ ] Nothing: it just jumps
- [ ] The program's memory

Saving the registers is the kernel's job, in its trap entry.
:::

::: quiz Why swap t6 with mscratch first thing in the trap entry?
- [ ] mscratch is faster
- [x] Saving registers needs one register to hold the frame's address; the swap frees t6 while keeping the program's t6 safe in mscratch
- [ ] t6 is always zero
- [ ] It turns interrupts off

One instruction, and every register can then be saved.
:::

::: quiz Why do the system calls use Linux's numbers?
- [ ] RISC-V requires them
- [x] A real convention: write is 64, exit is 93, arguments in a0-a2, number in a7, so the program's side looks as it would on Linux
- [ ] QEMU needs them
- [ ] They're the smallest numbers

Following a convention costs nothing and teaches the real one.
:::

## Predict

The kernel itself, in machine mode, runs `ecall`.

::: quiz What's mcause?
- [ ] 8
- [x] 11
- [ ] 2
- [ ] 0

8 is an ecall from user mode, 11 from machine mode.
:::

## Fix it

`csrRead` with its name parameter no longer comptime:

```text
guest/kernel.zig:119:43: error: unable to resolve comptime value
guest/kernel.zig:119:43: note: slice being concatenated must be comptime-known
```

::: quiz Why must the name be comptime?
- [ ] For speed
- [x] The register's name is part of the instruction's text ("csrr %[v], mcause"), and an asm template must be known at compile time
- [ ] CSR names are keywords
- [ ] asm can't take parameters

Which register is fixed in the instruction itself: there's no "csrr from a variable".
:::

## Build it

### Exercise

A `getpid` system call (Linux's number is 172) returning 1, and a program that prints its own id. Then a bad pointer:
make `write` refuse a buffer outside RAM with -14 (EFAULT) instead of reading it. Tests first.

```sh
zig build test --summary all
```
