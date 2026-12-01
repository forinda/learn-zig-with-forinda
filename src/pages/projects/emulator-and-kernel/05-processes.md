---
title: "Processes"
description: "A process as saved registers, a program counter and a stack, context switching through the trap frame, round-robin scheduling on the timer, processes exiting, time slices on a slow and a fast machine, and what a real kernel adds."
group: "An emulator and a kernel"
order: 5
step: 05-processes
---

# Processes

One program at a time isn't an operating system yet. With a timer that takes the CPU back, the kernel can give it to
someone else: two programs, taking turns, each believing it has the machine. That's **multitasking**, and it's built
from two things this project already has: a trap that saves every register, and a timer that forces one.

## A process is its registers

What makes a program "running" is entirely in the CPU: its registers, and where it is (`pc`). Saved somewhere, the
program is paused; put back, it carries on exactly where it was. So a **process** is that saved state, plus a stack of
its own:

<<< @/code/projects/rv/steps/05-processes/guest/kernel.zig#processes

## Switching

The trap code from step 03 already saves the registers into the frame `mscratch` points at, and on the way out
restores them from the frame `mscratch` points at **then**. So switching processes is: point `mscratch` at the other
process's frame, and `mepc` at its `pc`. When the handler returns, the trap code restores the other process's
registers, `mret` jumps to its `pc`, and it's running. Not one line of the save and restore changed:

<<< @/code/projects/rv/steps/05-processes/guest/kernel.zig#schedule

This is **round robin**: each process in turn, one **time slice** (one timer interval) each. A process that exits is
skipped, and when none is left the kernel switches the machine off.

<<< @/code/projects/rv/steps/05-processes/guest/kernel.zig#handle

## Two processes

Each prints its letter six times, with about a tick's worth of busy work between, then exits. Neither ever gives the
CPU away: the timer decides who runs.

```text
$ zig build kernel
kernel: starting two processes
ABABABABABAB
kernel: process A exited with 0x00000000
kernel: process B exited with 0x00000000
kernel: every process has exited, after 0x00000011 switches
```

They alternate, 17 switches in all, the same every run. On QEMU:

```text
kernel: starting two processes
AAAAAA
kernel: process A exited with 0x00000000
BBBBBB
kernel: process B exited with 0x00000000
kernel: every process has exited, after 0x00000001 switches
```

The same kernel, and no interleaving at all. A time slice on QEMU is 10 ms of real time, and QEMU runs A's entire job
(about half a million instructions) in less than that, so A finishes before its first slice ends. On `rv`, a slice
is 100 000 instructions, less than one process's work, so they take turns. Real operating systems face this choice
constantly: a short slice means more switching (each switch costs time), a long one means a waiting process waits
longer. Linux's scheduler aims at a few milliseconds.

<<< @/code/projects/rv/steps/05-processes/src/main.zig#test-kernel

## What a real kernel adds

| Feature | What it's for |
|---|---|
| **virtual memory** (page tables, supervisor mode) | each process its own address space: one can't read or break another's memory |
| memory protection actually enforced | the same, more coarsely (PMP, which `rv` keeps but doesn't check) |
| loading programs from files | processes that aren't compiled into the kernel |
| blocking and waking | a process waiting for input uses no CPU until it arrives |
| device drivers, a file system | disks, networks, files |
| many CPUs | real parallelism, and locks inside the kernel |

Every one sits on what you've built: a CPU's fetch-decode-execute loop, devices at addresses, traps into a kernel,
a timer that takes the CPU back, and a process that is nothing more than saved registers.

::: tip Try it
Add a third process, C. Then add a `yield` system call (Linux's number is 124): a process that calls it gives up the
rest of its slice. How does the output change if A yields after each letter?
:::

## In the project

The kernel now has a process table and a scheduler; the emulator is unchanged. The project's files:

::: code-group
<<< @/code/projects/rv/steps/05-processes/guest/kernel.zig [guest/kernel.zig]
<<< @/code/projects/rv/steps/05-processes/src/main.zig [main.zig]
<<< @/code/projects/rv/steps/05-processes/build.zig [build.zig]
<<< @/code/projects/rv/steps/05-processes/build.zig.zon [build.zig.zon]
<<< @/code/projects/rv/steps/05-processes/guest/hello.zig [guest/hello.zig]
<<< @/code/projects/rv/steps/05-processes/guest/link.ld [guest/link.ld]
<<< @/code/projects/rv/steps/05-processes/src/bus.zig [bus.zig]
<<< @/code/projects/rv/steps/05-processes/src/cpu.zig [cpu.zig]
<<< @/code/projects/rv/steps/05-processes/src/elf.zig [elf.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/projects/rv/diffs/05-processes.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/emulator-and-kernel/05-processes) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
