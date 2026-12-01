---
title: "Programs"
description: "Compiling Zig for a machine with no operating system, a linker script, a first instruction that sets the stack, ELF files and loading them, memory-mapped devices on a bus, a serial port, and the same program on QEMU."
group: "An emulator and a kernel"
order: 2
step: 02-programs
---

# Programs

Encoding instructions by hand is how CPUs were programmed once; it's not how you'd want to write a kernel. This step
runs programs **written in Zig**, compiled for RISC-V, on the emulator. Two things have to exist for that: a way to
load a compiled file, and a way for the program to say anything.

## Zig, for a machine with nothing on it

Zig cross-compiles to RISC-V with no extra tools, as Part 9 built Tour for three systems. This target has no
operating system at all, **freestanding**, and only the base instructions:

<<< @/code/projects/rv/steps/02-programs/build.zig#guest

With no multiply instruction in the base set, `n *= 3` becomes a call to Zig's own software multiply, which the
compiler includes by itself. The program needs no C library and no runtime.

### Where everything goes: a linker script

On an operating system, a program is loaded wherever the system decides. Here nothing decides, so a **linker
script** says: code from `0x8000_0000` (where QEMU's machine starts running), the program's first instruction first,
then constants and data, then room for a stack:

<<< @/code/projects/rv/steps/02-programs/guest/link.ld

### The first instruction

Nothing has set up a stack yet, and Zig functions need one. So the entry point is a **naked** function: no
prologue, no stack frame, only the instructions written in it. It points `sp` at the stack, calls `main`, and then
runs `ecall`, which `rv` treats as "stop" for now (the next step gives it its real meaning):

<<< @/code/projects/rv/steps/02-programs/guest/hello.zig#start

## Talking to devices: a bus

How does a program with no operating system print? Through a **device**, reached the same way as memory: certain
addresses aren't RAM, they're the device's registers. Writing a byte to the serial port's address sends that byte.
That's **memory-mapped I/O**, and every load and store now goes through a **bus** that sends each address to the
right place:

<<< @/code/projects/rv/steps/02-programs/src/bus.zig#map

<<< @/code/projects/rv/steps/02-programs/src/bus.zig#load

The serial port is a **16550 UART**, a chip design from 1987 that every PC had, and QEMU's `virt` machine has one at
`0x1000_0000`. The guest's `putc` waits for its "ready" bit, then writes the byte:

<<< @/code/projects/rv/steps/02-programs/guest/hello.zig#putc

## Loading an ELF file

Zig writes the program as an **ELF** file, the format compilers use on Linux and most other systems. Its header says
where to start; its **program headers** say which bytes of the file go where in memory. Loading is copying them:

<<< @/code/projects/rv/steps/02-programs/src/elf.zig#load

The bytes a segment needs but the file doesn't have (variables that start at zero, `.bss`) are zeroed. Every byte
goes through the bus, so a file that tries to load somewhere that isn't RAM is an error, not a crash.

## Running it, twice

```text
$ zig build hello
Hello from RISC-V!
3^10 = 59049
(414 instructions)
```

And the **same file** on QEMU 9.0.2's `virt` machine:

```text
$ qemu-system-riscv32 -machine virt -bios none -kernel zig-out/guest/hello -nographic
Hello from RISC-V!
3^10 = 59049
```

Same output: `rv`'s CPU, bus, serial port and loader agree with QEMU's, at least as far as this program can tell.
(QEMU doesn't stop at the final `ecall`: on a real machine it traps, with nowhere to trap to. The next step makes the
program switch the machine off properly, on both.)

<<< @/code/projects/rv/steps/02-programs/src/main.zig#test-hello

::: tip Try it
Add a function to the guest that prints a number in hex, and print the address of `main` (`@intFromPtr(&main)`).
Is it what the linker script says?
:::

## In the project

`src/bus.zig` and `src/elf.zig` are new, the CPU uses the bus, and `guest/` is the program. The project's files:

::: code-group
<<< @/code/projects/rv/steps/02-programs/guest/hello.zig [guest/hello.zig]
<<< @/code/projects/rv/steps/02-programs/guest/link.ld [guest/link.ld]
<<< @/code/projects/rv/steps/02-programs/src/bus.zig [bus.zig]
<<< @/code/projects/rv/steps/02-programs/src/elf.zig [elf.zig]
<<< @/code/projects/rv/steps/02-programs/build.zig [build.zig]
<<< @/code/projects/rv/steps/02-programs/src/main.zig [main.zig]
<<< @/code/projects/rv/steps/02-programs/build.zig.zon [build.zig.zon]
<<< @/code/projects/rv/steps/02-programs/src/cpu.zig [cpu.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/projects/rv/diffs/02-programs.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/emulator-and-kernel/02-programs) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
