//! rv: a RISC-V computer in Zig, and (by step 05) a small kernel running on it.
//!
//!     zig build run -- demo

const std = @import("std");
const cpu_ = @import("cpu.zig");
const enc = cpu_.enc;

pub fn main(init: std.process.Init) !void {
    var buffer: [1024]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};
    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len != 2 or !std.mem.eql(u8, args[1], "demo")) return out.writeAll("usage: rv demo\n");

    // #region demo
    // Fibonacci numbers below 1000, in a loop, each one stored to memory as it's made.
    const program = [_]u32{
        enc.addi(10, 0, 0), //            a0 = 0          (one number)
        enc.addi(11, 0, 1), //            a1 = 1          (the next)
        enc.i(0b0010011, 0, 12, 0, 0x400), // a2 = 0x400  (where to store them, from the start of RAM)
        enc.addi(13, 0, 1000), //         a3 = 1000       (stop at)
        enc.lui(14, 0x80000), //          a4 = 0x80000000 (the start of RAM)
        enc.add(12, 12, 14), //           a2 = RAM + 0x400
        enc.s(2, 12, 10, 0), // loop:     sw a0, 0(a2)
        enc.addi(12, 12, 4), //           a2 += 4
        enc.add(15, 10, 11), //           a5 = a0 + a1
        enc.addi(10, 11, 0), //           a0 = a1
        enc.addi(11, 15, 0), //           a1 = a5
        enc.b(4, 10, 13, -20), //         blt a0, a3, loop
        enc.ecall,
    };
    // #endregion demo
    var ram: [4096]u8 = @splat(0);
    for (program, 0..) |word, n| std.mem.writeInt(u32, ram[n * 4 ..][0..4], word, .little);
    var memory: cpu_.Memory = .{ .ram = &ram };
    var cpu: cpu_.Cpu = .{ .memory = &memory };
    var count: usize = 0;
    while (!cpu.halted) : (count += 1) try cpu.step();
    try out.print("{d} instructions; in memory from 0x80000400:", .{count});
    var addr: u32 = 0x8000_0400;
    while (addr < cpu.x[12]) : (addr += 4) try out.print(" {d}", .{try memory.load(u32, addr)});
    try out.writeAll("\n");
}

test {
    _ = cpu_;
}
