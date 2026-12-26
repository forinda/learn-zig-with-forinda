---
title: "A timer"
description: "Check your understanding of the CLINT, interrupts and when they're taken, and deterministic emulation."
group: "An emulator and a kernel"
order: 4
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 04-timer
competency: "I can write code that runs with no operating system beneath it"
---

# A timer

**Read first:** [A timer](/projects/emulator-and-kernel/04-a-timer) in Projects. This lesson checks you understood it.

## Recall

::: quiz Why does a kernel need a timer?
- [ ] To show the time
- [x] A program that never traps would otherwise keep the CPU forever; the timer interrupts it, whatever it's doing
- [ ] To make programs faster
- [ ] RISC-V requires one

Without it, the kernel only runs when programs let it.
:::

::: quiz When is a timer interrupt taken in machine mode?
- [ ] Always
- [ ] Never
- [x] Only with mstatus.MIE set, which every trap clears: so a handler isn't interrupted by the next tick
- [ ] Only every other tick

In user mode, machine interrupts are always on.
:::

::: quiz Why did rv's counter come out the same every run, and QEMU's not?
- [x] rv's timer counts instructions; QEMU's counts real time, and how much runs in 50 ms depends on the computer
- [ ] QEMU has a bug
- [ ] rv runs faster
- [ ] The kernel is different

Deterministic is good for testing; real time is how real machines work.
:::

## Predict

The kernel forgets `csrWrite("mie", 0x80)`.

::: quiz What happens?
- [ ] The same five ticks
- [x] "program: counting, and never stopping", then nothing: no interrupt is ever taken, and the program runs until rv's instruction limit
- [ ] An illegal instruction trap
- [ ] The program stops at once

The device sets mip.MTIP; nothing lets it through.
:::

## Fix it

```zig
if (addr == mtime_addr) return bus.mtime;
```

```text
src/bus.zig:39:47: error: expected type '@typeInfo(@typeInfo(@TypeOf(bus.Bus.load__func_961)).@"fn".return_type.?).error_union.error_set!u32', found 'u64'
src/bus.zig:39:47: note: unsigned 32-bit int cannot represent all possible unsigned 64-bit values
```

::: quiz What's the fix?
- [ ] Make load return u64
- [x] `@truncate(bus.mtime)`: a 32-bit CPU reads the 64-bit register in two halves, this address the low one
- [ ] `@intCast(bus.mtime)`
- [ ] Read mtimecmp instead

The high half is at mtime_addr + 4.
:::

## Build it

### Exercise

A `sleep(ms)` system call: the kernel notes when the program wants to wake, and until then the timer handler returns to
nothing but a `wfi` loop. Tests first: a program that sleeps between prints takes the right number of ticks.

```sh
zig build test --summary all
```
