---
title: "A timer"
description: "A program that never gives the CPU back, a timer device and timer interrupts, when interrupts are taken, and what a deterministic emulator shows that real time doesn't."
group: "An emulator and a kernel"
order: 4
step: 04-timer
---

# A timer

A kernel that only runs when a program traps has a problem: a program that never traps never lets it run. A loop
that counts forever, no system calls, no faults, and the kernel has lost the machine. Every operating system has the
same answer: a **timer** that interrupts the program, whatever it's doing, and hands the CPU to the kernel.

## The CLINT

QEMU's `virt` machine has a timer device, the **CLINT**, with two 64-bit registers: `mtime`, which counts up, and
`mtimecmp`, set by the kernel. When `mtime` reaches `mtimecmp`, a timer interrupt is due:

<<< @/code/projects/rv/steps/04-timer/src/bus.zig#clint

On QEMU, `mtime` counts **real time**, 10 million a second. On `rv` it counts **instructions**, one per step. A
32-bit CPU reads a 64-bit register in two halves.

## Interrupts

An **interrupt** is a trap that comes from outside the instruction stream: nothing the program did caused it. Before
each instruction, the CPU checks whether one is due and allowed:

<<< @/code/projects/rv/steps/04-timer/src/cpu.zig#interrupt

Three switches must all be on: the device says it's time (`mip.MTIP`), the kernel has enabled timer interrupts
(`mie.MTIE`), and interrupts are on at all. In user mode, machine interrupts are always on: a program can't turn
the kernel's timer off. In machine mode they follow `mstatus.MIE`, which every trap clears, so the kernel isn't
interrupted in the middle of handling the last one. An interrupt's cause has its top bit set: `0x8000_0007` is
"machine timer interrupt".

## The kernel takes the CPU back

<<< @/code/projects/rv/steps/04-timer/guest/kernel.zig#clint

The kernel sets the first deadline and enables the interrupt, then starts a program that counts and never stops.
Each time the timer goes off, the kernel has the CPU, whatever the program was in the middle of:

<<< @/code/projects/rv/steps/04-timer/guest/kernel.zig#tick

After the handler, `mret` returns to the exact instruction that was interrupted, with every register as it was: the
program never knows it stopped.

```text
$ zig build kernel
kernel: starting the program in user mode
program: counting, and never stopping
kernel: tick 1
kernel: tick 2
kernel: tick 3
kernel: tick 4
kernel: tick 5
kernel: five ticks; the program's counter is at 0x0001e784
```

On QEMU, twice:

```text
kernel: five ticks; the program's counter is at 0x01882b8c
kernel: five ticks; the program's counter is at 0x01678df8
```

The ticks are the same; the counter isn't. On `rv`, five ticks are 500 000 instructions, and the program counts to
124 804 every time, exactly. On QEMU, five ticks are 50 ms of real time, in which its fast translation of RISC-V into
the host's own instructions counts to about 25 million, and a little differently each run, depending on what else the
computer was doing. That's the trade: `rv` is slow and perfectly repeatable, which makes it good for testing and for
learning; real machines (and QEMU) are fast, and time-dependent code behaves a little differently every run.

::: tip Try it
Change `interval` to 10 000. How does the counter change on `rv`? Would it change the same way on QEMU?
:::

## In the project

`bus.zig` has the CLINT, `cpu.zig` takes interrupts, and the kernel handles the timer. The project's files:

::: code-group
<<< @/code/projects/rv/steps/04-timer/guest/kernel.zig [guest/kernel.zig]
<<< @/code/projects/rv/steps/04-timer/src/cpu.zig [cpu.zig]
<<< @/code/projects/rv/steps/04-timer/src/bus.zig [bus.zig]
<<< @/code/projects/rv/steps/04-timer/src/main.zig [main.zig]
<<< @/code/projects/rv/steps/04-timer/build.zig [build.zig]
<<< @/code/projects/rv/steps/04-timer/build.zig.zon [build.zig.zon]
<<< @/code/projects/rv/steps/04-timer/guest/hello.zig [guest/hello.zig]
<<< @/code/projects/rv/steps/04-timer/guest/link.ld [guest/link.ld]
<<< @/code/projects/rv/steps/04-timer/src/elf.zig [elf.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/projects/rv/diffs/04-timer.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/emulator-and-kernel/04-a-timer) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
