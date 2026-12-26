---
title: "Programs"
description: "Check your understanding of freestanding Zig, linker scripts, naked entry points, ELF loading and memory-mapped devices."
group: "An emulator and a kernel"
order: 2
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 02-programs
competency: "I can write code that runs with no operating system beneath it"
---

# Programs

**Read first:** [Programs](/projects/emulator-and-kernel/02-programs) in Projects. This lesson checks you understood it.

## Recall

::: quiz Why is _start a naked function?
- [ ] To make it faster
- [x] No stack exists yet, and an ordinary function's prologue would use one: naked means only the instructions written in it
- [ ] Zig requires it for RISC-V
- [ ] So the linker can find it

Its first job is to set the stack pointer.
:::

::: quiz How does the guest print with no operating system?
- [ ] Through a system call
- [x] It writes the byte to the serial port's address: the bus sends that address to the device, not RAM
- [ ] Zig's std.debug.print
- [ ] The emulator reads its memory

Memory-mapped I/O: devices are addresses.
:::

::: quiz What do an ELF file's program headers say?
- [ ] The program's functions
- [x] Which bytes of the file go where in memory, and how much more to zero
- [ ] The compiler version
- [ ] Which CPU it needs

Loading is copying them there and starting at the entry address.
:::

## Predict

A guest with no multiply instruction available computes `n *= 3`.

::: quiz What runs?
- [ ] An illegal instruction trap
- [x] A call to Zig's own software multiply, which the compiler includes
- [ ] A repeated add written by the programmer
- [ ] Nothing: it's computed at compile time

The program needs no C library: the compiler brings what it needs.
:::

## Fix it

```zig
bus.console.writeByte(value) catch return error.AccessFault;
```

```text
src/bus.zig:32:35: error: expected type 'u8', found 'u16'
src/bus.zig:32:35: note: unsigned 8-bit int cannot represent all possible unsigned 16-bit values
```

::: quiz Why u16, when the guest writes bytes?
- [ ] The UART is 16 bits wide
- [x] store is generic over the size; it's compiled for u16 and u32 stores too, and those don't fit a byte: `@truncate(value)` sends the low byte, as the device does
- [ ] writeByte takes a u16
- [ ] The guest's string is UTF-16

A generic function must work for every type it's instantiated with.
:::

## Build it

### Exercise

Reading from the serial port: keys typed in the terminal arrive at the UART's receive register (offset 0) with the
"data ready" bit (offset 5, bit 0) set. Write a guest that echoes what you type. Tests first, with input from a buffer.

```sh
zig build test --summary all
```
