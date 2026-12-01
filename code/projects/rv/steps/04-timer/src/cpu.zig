//! A RISC-V CPU: the RV32I base instruction set, 40 instructions on 32 registers. Fetch the instruction at pc,
//! decode its fields, do what it says, move on. Everything a computer runs comes down to a loop like this one.

const std = @import("std");

const Bus = @import("bus.zig").Bus;
pub const ram_base = @import("bus.zig").ram_base;

/// Why an instruction couldn't run. Each becomes a trap with its own cause number, except Halt: the machine was
/// switched off.
pub const Fault = error{ InstructionFault, IllegalInstruction, Breakpoint, LoadFault, StoreFault, EnvironmentCall, Halt };

pub const Mode = enum(u2) { user = 0, machine = 3 };

// #region csrs
/// The control and status registers a machine-mode kernel uses: where traps go (mtvec), why one happened (mcause,
/// mtval), where it happened (mepc), the interrupt switches (mstatus, mie, mip), and a spare for the kernel
/// (mscratch). The memory-protection registers are kept (a kernel writes them for QEMU) but not enforced.
pub const Csrs = struct {
    mstatus: u32 = 0,
    mtvec: u32 = 0,
    mepc: u32 = 0,
    mcause: u32 = 0,
    mtval: u32 = 0,
    mscratch: u32 = 0,
    mie: u32 = 0,
    mip: u32 = 0,
    pmp: [20]u32 = @splat(0), // pmpcfg0-3 and pmpaddr0-15

    fn at(c: *Csrs, number: u12) ?*u32 {
        return switch (number) {
            0x300 => &c.mstatus, 0x304 => &c.mie,   0x305 => &c.mtvec,  0x340 => &c.mscratch,
            0x341 => &c.mepc,    0x342 => &c.mcause, 0x343 => &c.mtval, 0x344 => &c.mip,
            0x3a0...0x3a3 => &c.pmp[number - 0x3a0], 0x3b0...0x3bf => &c.pmp[4 + number - 0x3b0],
            else => null,
        };
    }
};
// #endregion csrs

// #region cpu
pub const Cpu = struct {
    /// x0 to x31. x0 is always zero: writes to it are dropped.
    x: [32]u32 = @splat(0),
    pc: u32 = ram_base,
    bus: *Bus,
    /// Machine mode (3) runs the kernel, with every privilege; user mode (0) runs programs, which can't touch the
    /// control registers. The machine starts in machine mode.
    mode: Mode = .machine,
    csr: Csrs = .{},
    /// The address a load or store faulted on, for mtval.
    fault_addr: u32 = 0,
    // #endregion cpu

    fn set(cpu: *Cpu, rd: u5, value: u32) void {
        if (rd != 0) cpu.x[rd] = value;
    }

    // #region step
    /// Runs one instruction. If it can't be run (a bad address, an instruction that doesn't exist or isn't allowed
    /// here, an `ecall`), that's a trap: the CPU jumps to the kernel's handler instead. The host only hears about
    /// it if there's no handler yet.
    pub fn step(cpu: *Cpu) !void {
        cpu.bus.mtime +%= 1; // the timer ticks once per instruction
        if (cpu.interruptDue()) return cpu.trap(0x8000_0007, 0); // a timer interrupt, taken before the next instruction
        cpu.execute() catch |err| {
            const cause: u32, const value: u32 = switch (err) {
                error.InstructionFault => .{ 1, cpu.pc },
                error.IllegalInstruction => .{ 2, cpu.bus.load(u32, cpu.pc) catch 0 },
                error.Breakpoint => .{ 3, cpu.pc },
                error.LoadFault => .{ 5, cpu.fault_addr },
                error.StoreFault => .{ 7, cpu.fault_addr },
                error.EnvironmentCall => .{ if (cpu.mode == .user) 8 else 11, 0 },
                error.Halt => return error.Halt,
            };
            if (cpu.csr.mtvec == 0) return err; // nowhere to go: no kernel has set a handler
            cpu.trap(cause, value);
        };
    }
    // #endregion step

    // #region interrupt
    /// A timer interrupt is due when the time has reached mtimecmp (that's mip.MTIP), the kernel has enabled timer
    /// interrupts (mie.MTIE), and interrupts are on: always in user mode, only with mstatus.MIE in machine mode
    /// (which a trap turns off, so a handler isn't interrupted by the next tick).
    fn interruptDue(cpu: *Cpu) bool {
        const pending = cpu.bus.mtime >= cpu.bus.mtimecmp;
        cpu.csr.mip = if (pending) cpu.csr.mip | 0x80 else cpu.csr.mip & ~@as(u32, 0x80);
        const enabled = cpu.csr.mie & 0x80 != 0;
        const on = cpu.mode == .user or cpu.csr.mstatus & 0x8 != 0;
        return pending and enabled and on;
    }
    // #endregion interrupt

    // #region trap
    /// Into the kernel: remember where (mepc), why (mcause, mtval) and from which mode (mstatus.MPP), turn interrupts
    /// off, switch to machine mode, and jump to the handler (mtvec).
    pub fn trap(cpu: *Cpu, cause: u32, value: u32) void {
        cpu.csr.mepc = cpu.pc;
        cpu.csr.mcause = cause;
        cpu.csr.mtval = value;
        const mie = cpu.csr.mstatus >> 3 & 1;
        cpu.csr.mstatus = (cpu.csr.mstatus & ~@as(u32, 0x1888)) | mie << 7 | @as(u32, @intFromEnum(cpu.mode)) << 11; // MPIE = MIE, MIE = 0, MPP = mode
        cpu.mode = .machine;
        cpu.pc = cpu.csr.mtvec & ~@as(u32, 3);
    }

    /// `mret`: back out of a trap, to mepc, in the mode it came from, with interrupts as they were.
    fn mret(cpu: *Cpu) u32 {
        const mpie = cpu.csr.mstatus >> 7 & 1;
        cpu.mode = @enumFromInt(@as(u2, @truncate(cpu.csr.mstatus >> 11)));
        cpu.csr.mstatus = (cpu.csr.mstatus & ~@as(u32, 0x1888)) | mpie << 3 | 1 << 7; // MIE = MPIE, MPIE = 1, MPP = user
        return cpu.csr.mepc;
    }
    // #endregion trap

    fn execute(cpu: *Cpu) Fault!void {
        const inst = cpu.bus.load(u32, cpu.pc) catch return error.InstructionFault;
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
            0b1110011 => if (d.funct3 == 0) switch (d.inst >> 20) {
                0x000 => return error.EnvironmentCall, // ecall: a request to the kernel
                0x001 => return error.Breakpoint, // ebreak
                0x302 => next = if (cpu.mode == .machine) cpu.mret() else return error.IllegalInstruction, // mret
                0x105 => {}, // wfi: wait for an interrupt; carrying on is a correct way to wait
                else => return error.IllegalInstruction,
            } else cpu.set(d.rd, try cpu.csrInstruction(d)),
            else => return error.IllegalInstruction,
        }
        cpu.pc = next;
    }
    // #endregion step

    fn loadValue(cpu: *Cpu, funct3: u3, addr: u32) Fault!u32 {
        cpu.fault_addr = addr;
        return switch (funct3) {
            0 => @bitCast(@as(i32, cpu.bus.load(i8, addr) catch return error.LoadFault)), // lb: sign-extended
            1 => @bitCast(@as(i32, cpu.bus.load(i16, addr) catch return error.LoadFault)), // lh
            2 => cpu.bus.load(u32, addr) catch error.LoadFault, // lw
            4 => cpu.bus.load(u8, addr) catch error.LoadFault, // lbu: zero-extended
            5 => cpu.bus.load(u16, addr) catch error.LoadFault, // lhu
            else => error.IllegalInstruction,
        };
    }

    fn storeValue(cpu: *Cpu, funct3: u3, addr: u32, value: u32) Fault!void {
        cpu.fault_addr = addr;
        const stored = switch (funct3) {
            0 => cpu.bus.store(u8, addr, @truncate(value)), // sb
            1 => cpu.bus.store(u16, addr, @truncate(value)), // sh
            2 => cpu.bus.store(u32, addr, value), // sw
            else => return error.IllegalInstruction,
        };
        stored catch |err| return if (err == error.Halt) error.Halt else error.StoreFault;
    }

    // #region csr-instruction
    /// csrrw, csrrs, csrrc and their immediate forms: read a control register into rd, and write, set bits in or
    /// clear bits in it. Only machine mode may; from user mode it's an illegal instruction (a trap).
    fn csrInstruction(cpu: *Cpu, d: Decoded) Fault!u32 {
        if (cpu.mode != .machine) return error.IllegalInstruction;
        const number: u12 = @truncate(d.inst >> 20);
        if (number == 0xf14) return 0; // mhartid: this is CPU number 0, read-only
        const reg = cpu.csr.at(number) orelse return error.IllegalInstruction;
        const old = reg.*;
        const operand: u32 = if (d.funct3 >= 5) d.rs1 else cpu.x[d.rs1]; // the immediate forms use rs1's 5 bits
        reg.* = switch (@as(u2, @truncate(d.funct3))) {
            1 => operand, // write
            2 => if (d.rs1 == 0) old else old | operand, // set bits (rs1 = x0: just read)
            3 => if (d.rs1 == 0) old else old & ~operand, // clear bits
            0 => return error.IllegalInstruction,
        };
        return old;
    }
    // #endregion csr-instruction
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
fn alu(funct3: u3, funct7: u7, imm: bool, a: u32, b: u32) Fault!u32 {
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

fn branch(funct3: u3, a: u32, b: u32) Fault!bool {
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

var test_console: std.Io.Writer = .fixed(&.{});

/// Runs `program` from the start of RAM until it halts, at most `limit` instructions.
fn runProgram(program: []const u32, ram: []u8, limit: usize) !Cpu {
    @memset(ram, 0);
    for (program, 0..) |word, n| std.mem.writeInt(u32, ram[n * 4 ..][0..4], word, .little);
    var bus: Bus = .{ .ram = ram, .console = &test_console };
    var cpu: Cpu = .{ .bus = &bus };
    for (0..limit) |_| {
        cpu.step() catch |err| return if (err == error.EnvironmentCall) cpu else err; // no kernel: ecall ends it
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

test "an address that isn't RAM is a store fault, not a crash" {
    var ram: [64]u8 = undefined;
    try std.testing.expectError(error.StoreFault, runProgram(&.{ enc.s(2, 0, 0, 0x100), enc.ecall }, &ram, 10));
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
