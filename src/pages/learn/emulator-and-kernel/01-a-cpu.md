---
title: "A CPU"
description: "Check your understanding of registers, fetch-decode-execute, instruction fields, immediates and signed versus unsigned."
group: "An emulator and a kernel"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 01-cpu
competency: "I can build a computer in software, instruction by instruction"
---

# A CPU

**Read first:** [A CPU](/projects/emulator-and-kernel/01-a-cpu) in Projects. This lesson checks you understood it.

## Recall

::: quiz Why is decoding RV32I just shifts and masks?
- [ ] The instructions are compressed
- [x] Every instruction is 32 bits with its register fields in the same bit positions, so each field is a shift and a truncation
- [ ] RISC-V has only one instruction format
- [ ] The decoder uses a lookup table of all instructions

Only the immediates' bits are scattered, differently per format.
:::

::: quiz How does the CPU know whether 0xffffffff is -1 or 4 294 967 295?
- [ ] Registers have types
- [x] It doesn't: the instruction decides (slt compares as signed, sltu as unsigned)
- [ ] By the top bit of the register
- [ ] Negative numbers are stored separately

Zig's @bitCast between u32 and i32 is the same bits, read the other way, just like the hardware.
:::

::: quiz Why is RAM at 0x80000000?
- [ ] RISC-V requires it
- [x] That's where QEMU's virt machine has its RAM, so programs built for one run on the other
- [ ] Lower addresses are slower
- [ ] Zig puts code there

The same addresses as a real reference machine make every later comparison possible.
:::

## Predict

```zig
enc.addi(0, 0, 5), // addi x0, x0, 5
enc.add(5, 0, 0),  // add  x5, x0, x0
```

::: quiz What's in x5 afterwards?
- [ ] 5
- [ ] 10
- [x] 0
- [ ] It's an illegal instruction

x0 always reads as zero; the write to it was dropped.
:::

## Fix it

```zig
.rd = inst >> 7,
```

```text
src/cpu.zig:112:24: error: expected type 'u5', found 'u32'
src/cpu.zig:112:24: note: unsigned 5-bit int cannot represent all possible unsigned 32-bit values
```

::: quiz What's the fix?
- [ ] `@intCast(inst >> 7)`
- [x] `@truncate(inst >> 7)`: keep the low 5 bits, which are the field; the bits above it are other fields
- [ ] `inst >> 27`
- [ ] Make rd a u32

@intCast would panic, since the other bits aren't zero; truncating is what decoding means.
:::

## Build it

### Exercise

The M extension's multiply: `mul`, `mulh`, `mulhu` (opcode 0110011, funct7 1). `mulh` is the top 32 bits of the
64-bit signed product. Tests first, with negative numbers.

```sh
zig build test --summary all
```
