//! A RISC-V CPU: the RV32I base instruction set, 40 instructions on 32 registers. Fetch the instruction at pc,
//! decode its fields, do what it says, move on. Everything a computer runs comes down to a loop like this one.

const std = @import("std");

// #region memory
/// RAM, where QEMU's "virt" machine has it: from 0x8000_0000. (Other addresses come in step 02.)
pub const ram_base: u32 = 0x8000_0000;

pub const Memory = struct {
    ram: []u8,

    fn slice(m: *Memory, addr: u32, len: u32) ![]u8 {
        if (addr < ram_base or addr - ram_base > m.ram.len - len) return error.AccessFault;
        return m.ram[addr - ram_base ..][0..len];
    }

    pub fn load(m: *Memory, comptime T: type, addr: u32) !T {
        return std.mem.readInt(T, (try m.slice(addr, @sizeOf(T)))[0..@sizeOf(T)], .little); // RISC-V is little-endian
    }

    pub fn store(m: *Memory, comptime T: type, addr: u32, value: T) !void {
        std.mem.writeInt(T, (try m.slice(addr, @sizeOf(T)))[0..@sizeOf(T)], value, .little);
    }
};
// #endregion memory

// #region cpu
pub const Cpu = struct {
    /// x0 to x31. x0 is always zero: writes to it are dropped.
    x: [32]u32 = @splat(0),
    pc: u32 = ram_base,
    memory: *Memory,
    /// Set by `ecall` (for now: step 03 turns it into a trap into the kernel).
    halted: bool = false,
    // #endregion cpu

    fn set(cpu: *Cpu, rd: u5, value: u32) void {
        if (rd != 0) cpu.x[rd] = value;
    }

    // #region step
    /// Runs one instruction.
    pub fn step(cpu: *Cpu) !void {
        const inst = try cpu.memory.load(u32, cpu.pc);
        const d: Decoded = .from(inst);
        var next = cpu.pc +% 4;
        switch (d.opcode) {
            0b0110111 => cpu.set(d.rd, d.immU()), // lui: a constant's top 20 bits
            0b0010111 => cpu.set(d.rd, cpu.pc +% d.immU()), // auipc: pc plus that
            0b1101111 => { // jal: jump, keeping where to come back to
                cpu.set(d.rd, next);
                next = cpu.pc +% d.immJ();
            },
            0b1100111 => { // jalr: jump to a register (+ offset), keeping where to come back to
                const target = (cpu.x[d.rs1] +% d.immI()) & ~@as(u32, 1);
                cpu.set(d.rd, next);
                next = target;
            },
            0b1100011 => if (try branch(d.funct3, cpu.x[d.rs1], cpu.x[d.rs2])) {
                next = cpu.pc +% d.immB();
            },
            0b0000011 => cpu.set(d.rd, try cpu.loadValue(d.funct3, cpu.x[d.rs1] +% d.immI())),
            0b0100011 => try cpu.storeValue(d.funct3, cpu.x[d.rs1] +% d.immS(), cpu.x[d.rs2]),
            0b0010011 => cpu.set(d.rd, try alu(d.funct3, d.funct7, true, cpu.x[d.rs1], d.immI())),
            0b0110011 => cpu.set(d.rd, try alu(d.funct3, d.funct7, false, cpu.x[d.rs1], cpu.x[d.rs2])),
            0b0001111 => {}, // fence: one CPU, no caches to order
            0b1110011 => cpu.halted = true, // ecall, ebreak: stop, for now
            else => return error.IllegalInstruction,
        }
        cpu.pc = next;
    }
    // #endregion step

    fn loadValue(cpu: *Cpu, funct3: u3, addr: u32) !u32 {
        return switch (funct3) {
            0 => @bitCast(@as(i32, try cpu.memory.load(i8, addr))), // lb: sign-extended
            1 => @bitCast(@as(i32, try cpu.memory.load(i16, addr))), // lh
            2 => try cpu.memory.load(u32, addr), // lw
            4 => try cpu.memory.load(u8, addr), // lbu: zero-extended
            5 => try cpu.memory.load(u16, addr), // lhu
            else => error.IllegalInstruction,
        };
    }

    fn storeValue(cpu: *Cpu, funct3: u3, addr: u32, value: u32) !void {
        switch (funct3) {
            0 => try cpu.memory.store(u8, addr, @truncate(value)), // sb
            1 => try cpu.memory.store(u16, addr, @truncate(value)), // sh
            2 => try cpu.memory.store(u32, addr, value), // sw
            else => return error.IllegalInstruction,
        }
    }
};

// #region decode
/// An instruction's fields. Every RV32I instruction is 32 bits, and the fields are always in the same places, so
/// decoding is shifts and masks; only the immediate's bits are scattered, differently for each format.
pub const Decoded = struct {
    inst: u32,
    opcode: u7,
    rd: u5,
    funct3: u3,
    rs1: u5,
    rs2: u5,
    funct7: u7,

    pub fn from(inst: u32) Decoded {
        return .{
            .inst = inst,
            .opcode = @truncate(inst),
            .rd = @truncate(inst >> 7),
            .funct3 = @truncate(inst >> 12),
            .rs1 = @truncate(inst >> 15),
            .rs2 = @truncate(inst >> 20),
            .funct7 = @truncate(inst >> 25),
        };
    }

    /// I-type: bits 31..20, sign-extended (an arithmetic shift right copies the sign bit down).
    pub fn immI(d: Decoded) u32 {
        return @bitCast(@as(i32, @bitCast(d.inst)) >> 20);
    }
    pub fn immS(d: Decoded) u32 {
        return @bitCast((@as(i32, @bitCast(d.inst)) >> 20 & ~@as(i32, 0x1f)) | @as(i32, d.rd));
    }
    pub fn immB(d: Decoded) u32 {
        const i = d.inst;
        const imm = (i >> 31 << 12) | ((i >> 7 & 1) << 11) | ((i >> 25 & 0x3f) << 5) | ((i >> 8 & 0xf) << 1);
        return @bitCast(@as(i32, @bitCast(imm << 19)) >> 19); // 13 bits, sign-extended
    }
    pub fn immU(d: Decoded) u32 {
        return d.inst & 0xffff_f000;
    }
    pub fn immJ(d: Decoded) u32 {
        const i = d.inst;
        const imm = (i >> 31 << 20) | ((i >> 12 & 0xff) << 12) | ((i >> 20 & 1) << 11) | ((i >> 21 & 0x3ff) << 1);
        return @bitCast(@as(i32, @bitCast(imm << 11)) >> 11); // 21 bits, sign-extended
    }
};
// #endregion decode

// #region alu
/// The arithmetic and logic: `imm` for the forms with a constant (addi...), where there's no `sub` and the shift
/// amount is the constant's low 5 bits.
fn alu(funct3: u3, funct7: u7, imm: bool, a: u32, b: u32) !u32 {
    const alt = funct7 == 0b0100000; // sub instead of add, arithmetic instead of logical shift right
    return switch (funct3) {
        0 => if (alt and !imm) a -% b else a +% b, // add, sub, addi
        1 => a << @truncate(b), // sll: only the low 5 bits of the amount count
        2 => @intFromBool(@as(i32, @bitCast(a)) < @as(i32, @bitCast(b))), // slt: signed
        3 => @intFromBool(a < b), // sltu: unsigned
        4 => a ^ b,
        5 => if (alt) @bitCast(@as(i32, @bitCast(a)) >> @truncate(b)) else a >> @truncate(b), // sra, srl
        6 => a | b,
        7 => a & b,
    };
}
// #endregion alu

fn branch(funct3: u3, a: u32, b: u32) !bool {
    const sa: i32 = @bitCast(a);
    const sb: i32 = @bitCast(b);
    return switch (funct3) {
        0 => a == b, // beq
        1 => a != b, // bne
        4 => sa < sb, // blt
        5 => sa >= sb, // bge
        6 => a < b, // bltu
        7 => a >= b, // bgeu
        else => error.IllegalInstruction,
    };
}

// #region encode
/// Instructions encoded by hand, for the tests: the same fields, put together the other way.
pub const enc = struct {
    pub fn r(op: u7, f3: u3, f7: u7, rd: u5, rs1: u5, rs2: u5) u32 {
        return @as(u32, f7) << 25 | @as(u32, rs2) << 20 | @as(u32, rs1) << 15 | @as(u32, f3) << 12 | @as(u32, rd) << 7 | op;
    }
    pub fn i(op: u7, f3: u3, rd: u5, rs1: u5, imm: i12) u32 {
        return @as(u32, @as(u12, @bitCast(imm))) << 20 | @as(u32, rs1) << 15 | @as(u32, f3) << 12 | @as(u32, rd) << 7 | op;
    }
    pub fn s(f3: u3, rs1: u5, rs2: u5, imm: i12) u32 {
        const u: u32 = @as(u12, @bitCast(imm));
        return (u >> 5) << 25 | @as(u32, rs2) << 20 | @as(u32, rs1) << 15 | @as(u32, f3) << 12 | (u & 0x1f) << 7 | 0b0100011;
    }
    pub fn b(f3: u3, rs1: u5, rs2: u5, imm: i13) u32 {
        const u: u32 = @as(u13, @bitCast(imm));
        return (u >> 12 & 1) << 31 | (u >> 5 & 0x3f) << 25 | @as(u32, rs2) << 20 | @as(u32, rs1) << 15 | @as(u32, f3) << 12 | (u >> 1 & 0xf) << 8 | (u >> 11 & 1) << 7 | 0b1100011;
    }
    pub fn jal(rd: u5, imm: i21) u32 {
        const u: u32 = @as(u21, @bitCast(imm));
        return (u >> 20 & 1) << 31 | (u >> 1 & 0x3ff) << 21 | (u >> 11 & 1) << 20 | (u >> 12 & 0xff) << 12 | @as(u32, rd) << 7 | 0b1101111;
    }
    pub fn lui(rd: u5, upper: u20) u32 {
        return @as(u32, upper) << 12 | @as(u32, rd) << 7 | 0b0110111;
    }
    pub fn addi(rd: u5, rs1: u5, imm: i12) u32 {
        return i(0b0010011, 0, rd, rs1, imm);
    }
    pub fn add(rd: u5, rs1: u5, rs2: u5) u32 {
        return r(0b0110011, 0, 0, rd, rs1, rs2);
    }
    pub const ecall: u32 = 0b1110011;
};
// #endregion encode

/// Runs `program` from the start of RAM until it halts, at most `limit` instructions.
fn runProgram(program: []const u32, ram: []u8, limit: usize) !Cpu {
    @memset(ram, 0);
    for (program, 0..) |word, n| std.mem.writeInt(u32, ram[n * 4 ..][0..4], word, .little);
    var memory: Memory = .{ .ram = ram };
    var cpu: Cpu = .{ .memory = &memory };
    for (0..limit) |_| {
        try cpu.step();
        if (cpu.halted) return cpu;
    }
    return error.TooLong;
}

// #region test-sum
test "a loop: the sum of 1 to 10, in a register" {
    var ram: [256]u8 = undefined;
    const cpu = try runProgram(&.{
        enc.addi(10, 0, 0), //       a0 = 0       (the sum)
        enc.addi(11, 0, 1), //       a1 = 1       (the counter)
        enc.addi(12, 0, 11), //      a2 = 11      (the end)
        enc.add(10, 10, 11), // loop: a0 += a1
        enc.addi(11, 11, 1), //       a1 += 1
        enc.b(1, 11, 12, -8), //      bne a1, a2, loop (two instructions back)
        enc.ecall,
    }, &ram, 1000);
    try std.testing.expectEqual(@as(u32, 55), cpu.x[10]);
}
// #endregion test-sum

test "x0 stays zero, whatever is written to it" {
    var ram: [64]u8 = undefined;
    const cpu = try runProgram(&.{ enc.addi(0, 0, 5), enc.add(5, 0, 0), enc.ecall }, &ram, 10);
    try std.testing.expectEqual(@as(u32, 0), cpu.x[0]);
    try std.testing.expectEqual(@as(u32, 0), cpu.x[5]);
}

test "signed and unsigned: slt and sltu, sra and srl, lb and lbu" {
    var ram: [256]u8 = undefined;
    const cpu = try runProgram(&.{
        enc.addi(5, 0, -1), //                          t0 = -1 (0xffffffff)
        enc.r(0b0110011, 2, 0, 6, 5, 0), //             t1 = t0 < 0, signed: 1
        enc.r(0b0110011, 3, 0, 7, 5, 0), //             t2 = t0 < 0, unsigned: 0
        enc.i(0b0010011, 5, 28, 5, 0b0100000_00100), // t3 = t0 >> 4, arithmetic: -1
        enc.i(0b0010011, 5, 29, 5, 4), //               t4 = t0 >> 4, logical: 0x0fffffff
        enc.lui(30, 0x80000), //                        t5 = 0x80000000, the start of RAM
        enc.s(0, 30, 5, 0x80), //                       sb t0, 0x80(t5): the byte 0xff
        enc.i(0b0000011, 0, 31, 30, 0x80), //           lb t6: sign-extended, -1
        enc.i(0b0000011, 4, 18, 30, 0x80), //           lbu s2: zero-extended, 255
        enc.ecall,
    }, &ram, 20);
    try std.testing.expectEqual(@as(u32, 1), cpu.x[6]);
    try std.testing.expectEqual(@as(u32, 0), cpu.x[7]);
    try std.testing.expectEqual(@as(u32, 0xffff_ffff), cpu.x[28]);
    try std.testing.expectEqual(@as(u32, 0x0fff_ffff), cpu.x[29]);
    try std.testing.expectEqual(@as(u32, 0xffff_ffff), cpu.x[31]);
    try std.testing.expectEqual(@as(u32, 255), cpu.x[18]);
}

test "an address that isn't RAM is an access fault, not a crash" {
    var ram: [64]u8 = undefined;
    try std.testing.expectError(error.AccessFault, runProgram(&.{ enc.s(2, 0, 0, 0x100), enc.ecall }, &ram, 10));
}

test "calls and returns: jal saves where to come back to, jalr goes back" {
    var ram: [256]u8 = undefined;
    const cpu = try runProgram(&.{
        enc.jal(1, 12), //            call the function 3 instructions on (ra = the next one)
        enc.addi(10, 10, 100), //     ...back here: a0 += 100
        enc.ecall,
        enc.addi(10, 0, 7), //        the function: a0 = 7
        enc.i(0b1100111, 0, 0, 1, 0), // jalr x0, ra: return
    }, &ram, 20);
    try std.testing.expectEqual(@as(u32, 107), cpu.x[10]);
}

test "immediates decode back to what was encoded, negative ones too" {
    const d: Decoded = .from(enc.b(0, 1, 2, -4096));
    try std.testing.expectEqual(@as(u32, @bitCast(@as(i32, -4096))), d.immB());
    try std.testing.expectEqual(@as(u32, @bitCast(@as(i32, -1048576))), Decoded.from(enc.jal(0, -1048576)).immJ());
    try std.testing.expectEqual(@as(u32, @bitCast(@as(i32, -2048))), Decoded.from(enc.s(2, 0, 0, -2048)).immS());
}
