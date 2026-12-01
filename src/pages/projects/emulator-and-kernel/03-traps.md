---
title: "Traps"
description: "Privilege levels, control and status registers, traps (system calls, faults) and returning from them, saving a program's registers with code generated at compile time, system calls with Linux's numbers, and a kernel stopping a program that oversteps."
group: "An emulator and a kernel"
order: 3
step: 03-traps
---

# Traps

So far there's one program, and it can do anything: read any address, change anything. An operating system's whole
job rests on that not being true. A **kernel** runs with every privilege; programs run with fewer; and the CPU itself
enforces the difference. When a program needs something only the kernel may do, or does something it may not, the CPU
**traps**: it stops the program and jumps into the kernel.

## Two modes

RISC-V has privilege **modes**. This machine has two: **machine** mode, where the kernel runs and everything is
allowed, and **user** mode, where programs run. A program in user mode can't touch the **control and status
registers** (CSRs), the switches that say where traps go and what's allowed:

<<< @/code/projects/rv/steps/03-traps/src/cpu.zig#csrs

They're read and written by their own instructions, which in user mode are illegal:

<<< @/code/projects/rv/steps/03-traps/src/cpu.zig#csr-instruction

## Trapping

Each way an instruction can fail is now a reason to trap, with its own number (the **cause**):

<<< @/code/projects/rv/steps/03-traps/src/cpu.zig#step

A trap does what an interrupt does on any processor: remember where it was (`mepc`), why (`mcause`, and `mtval`
for detail: the bad address, or the instruction itself), and which mode it came from (in `mstatus`); switch to
machine mode; jump to the handler the kernel registered (`mtvec`). `mret` goes back:

<<< @/code/projects/rv/steps/03-traps/src/cpu.zig#trap

`ecall` is the one trap a program asks for: it's how a **system call** is made. The program puts a number in a
register for what it wants, arguments in others, and traps on purpose.

## The kernel's side

The kernel registers its handler, `trapEntry`. When a trap arrives, the program's registers still hold the program's
values, and the kernel needs registers to do anything. So the very first thing is to save all 31 of them into a
**frame**, then call the kernel's Zig code, then put all 31 back and `mret`:

<<< @/code/projects/rv/steps/03-traps/guest/kernel.zig#save

There's a catch: storing registers needs one register to hold the frame's address. `csrrw t6, mscratch, t6` swaps
`t6` with `mscratch` (which the kernel set to the frame's address) in one instruction, so the program's `t6` is kept
in `mscratch` while `t6` points at the frame. Sixty-two `sw` and `lw` lines would be tedious and error-prone to
type; `eachRegister` writes them **at compile time** with `comptimePrint`, and the assembler never knows the
difference. (Formatting 30 lines at compile time ran into the compiler's limit on compile-time loops, 18 000 steps by
default: `@setEvalBranchQuota` raises it, for that function only.)

The handler reads the cause and acts:

<<< @/code/projects/rv/steps/03-traps/guest/kernel.zig#handle

### System calls

<<< @/code/projects/rv/steps/03-traps/guest/kernel.zig#syscalls

The numbers are **Linux's** on RISC-V: `write` is 64, `exit` is 93, and arguments go in `a0` to `a2` with the
number in `a7`. A real convention, so the program's side would look the same on Linux.

### Into user mode

To start a program in user mode, the kernel does what a trap's return does: set `mepc` to where the program starts,
set the previous mode to user, and `mret`:

<<< @/code/projects/rv/steps/03-traps/guest/kernel.zig#kmain

The program asks for everything through `ecall`, and then tries to read a machine-mode register:

<<< @/code/projects/rv/steps/03-traps/guest/kernel.zig#user

```text
$ zig build kernel
kernel: starting the program in user mode
program: hello from user mode
program: now reading a machine-mode register...
kernel: the program was stopped: cause 0x00000002 at 0x80000114, mtval 0x30002573
```

Cause 2 is an illegal instruction, at the address of the `csrr`, and `mtval` is the instruction itself:
`0x30002573` is `csrr a0, mstatus` encoded. The program never prints its last line. And on QEMU, the **same four
lines**, the same address and `mtval`, and then the machine switches itself off through QEMU's "test finisher"
device (`0x5555` written to `0x100000`), which `rv` now has too.

QEMU also checks **memory protection** for user mode (the PMP registers): with none set, a user-mode program can't
touch memory at all. So the kernel sets one region covering everything. `rv` keeps those registers but doesn't
enforce them, a difference the kernel never notices.

::: tip Try it
Make the program read address 0 instead (`@as(*volatile u32, @ptrFromInt(0)).*`). What cause, and what `mtval`?
:::

## In the project

`cpu.zig` has modes, CSRs, traps and `mret`; `bus.zig` the finisher; `guest/kernel.zig` is new. The project's
files:

::: code-group
<<< @/code/projects/rv/steps/03-traps/guest/kernel.zig [guest/kernel.zig]
<<< @/code/projects/rv/steps/03-traps/src/cpu.zig [cpu.zig]
<<< @/code/projects/rv/steps/03-traps/src/main.zig [main.zig]
<<< @/code/projects/rv/steps/03-traps/build.zig [build.zig]
<<< @/code/projects/rv/steps/03-traps/build.zig.zon [build.zig.zon]
<<< @/code/projects/rv/steps/03-traps/guest/hello.zig [guest/hello.zig]
<<< @/code/projects/rv/steps/03-traps/guest/link.ld [guest/link.ld]
<<< @/code/projects/rv/steps/03-traps/src/bus.zig [bus.zig]
<<< @/code/projects/rv/steps/03-traps/src/elf.zig [elf.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/projects/rv/diffs/03-traps.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/emulator-and-kernel/03-traps) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
