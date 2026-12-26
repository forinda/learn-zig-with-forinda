---
title: "Processes"
description: "Check your understanding of processes as saved state, context switching through the trap frame, and round-robin time slices."
group: "An emulator and a kernel"
order: 5
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 05-processes
competency: "I can write code that runs with no operating system beneath it"
---

# Processes

**Read first:** [Processes](/projects/emulator-and-kernel/05-processes) in Projects. This lesson checks you understood it.

## Recall

::: quiz What is a process, to this kernel?
- [ ] A file
- [x] Its saved registers, where it was (pc), whether it has exited, and a stack of its own
- [ ] A thread of the emulator
- [ ] A copy of memory

Put the registers back and it carries on exactly where it was.
:::

::: quiz How does the kernel switch processes without changing the trap code?
- [ ] It copies the registers by hand
- [x] It points mscratch at the other process's frame and mepc at its pc; the trap code restores from wherever mscratch points
- [ ] It restarts the CPU
- [ ] It calls the other process's function

The save and restore were general from the start.
:::

::: quiz Why didn't the processes alternate on QEMU?
- [ ] QEMU has no timer
- [x] A slice is 10 ms of real time there, and QEMU finished each process's whole job in less than that
- [ ] The kernel was different
- [ ] QEMU runs processes in parallel

Slice length is a choice every scheduler makes.
:::

## Predict

On rv, `interval` set to 10 000 000 (far more than a process's whole job).

::: quiz What's printed between "starting" and the exits?
- [ ] ABABABABABAB
- [x] AAAAAA, then BBBBBB: each finishes inside its first slice
- [ ] Nothing
- [ ] ABAB, then AAAA

The same as QEMU did, and for the same reason.
:::

## Fix it

```zig
csrWrite("mscratch", &processes[next].frame);
```

```text
guest/kernel.zig:136:30: error: expected type 'u32', found pointer
guest/kernel.zig:136:30: note: address-of operator always returns a pointer
```

::: quiz What's the fix?
- [ ] Make csrWrite take a pointer
- [x] `@intFromPtr(&processes[next].frame)`: a CSR holds a number; the pointer's address is that number
- [ ] `processes[next].frame` without &
- [ ] `@ptrCast`

Zig keeps pointers and integers apart until you say so.
:::

## Build it

### Exercise

A third process, and a `yield` system call (Linux's 124) that gives up the rest of the slice. Tests first: with A
yielding after each letter, the output changes as predicted.

```sh
zig build test --summary all
```

## Stretch

Virtual memory: RISC-V's Sv32 page tables, supervisor mode, and a kernel that gives each process its own address
space, so one can't read another's memory. The emulator needs `satp` and a page-table walk on every access; the kernel
needs to build the tables. QEMU runs the same kernel, to check.
