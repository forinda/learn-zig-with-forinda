//! rv: a RISC-V computer in Zig, and (by step 05) a small kernel running on it.
//!
//!     zig build hello                          the guest program, built for RISC-V and run here
//!     zig build kernel                         a kernel, and a program it runs in user mode
//!     zig build run -- run zig-out/guest/hello

const std = @import("std");
const Cpu = @import("cpu.zig").Cpu;
const Bus = @import("bus.zig").Bus;
const elf = @import("elf.zig");

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    var buffer: [1024]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};
    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len != 3 or !std.mem.eql(u8, args[1], "run")) return out.writeAll("usage: rv run <program.elf>\n");
    const file = try std.Io.Dir.cwd().readFileAlloc(io, args[2], init.gpa, .limited(64 << 20));
    defer init.gpa.free(file);
    const ram = try init.gpa.alloc(u8, 16 << 20); // 16 MB
    defer init.gpa.free(ram);
    const instructions = try run(ram, out, file, 100_000_000);
    std.debug.print("({d} instructions)\n", .{instructions});
}

// #region run
/// Loads a program and runs it until it stops (`ecall`), or for `limit` instructions; how many it ran.
pub fn run(ram: []u8, console: *std.Io.Writer, program: []const u8, limit: u64) !u64 {
    @memset(ram, 0);
    var bus: Bus = .{ .ram = ram, .console = console };
    var cpu: Cpu = .{ .bus = &bus, .pc = try elf.load(&bus, program) };
    var count: u64 = 0;
    while (count < limit) : (count += 1) {
        cpu.step() catch |err| switch (err) {
            error.Halt => break, // the program switched the machine off
            else => { // a fault with no handler: no kernel to send it to
                try console.flush();
                std.debug.print("rv: {s} at 0x{x} with no trap handler\n", .{ @errorName(err), cpu.pc });
                return err;
            },
        };
    }
    try console.flush();
    return count;
}
// #endregion run

test {
    _ = @import("cpu.zig");
}

// #region test-hello
test "a program Zig compiled for RISC-V runs, and prints through the serial port" {
    const ram = try std.testing.allocator.alloc(u8, 1 << 20);
    defer std.testing.allocator.free(ram);
    var console: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer console.deinit();
    _ = try run(ram, &console.writer, @embedFile("hello.elf"), 1_000_000);
    try std.testing.expectEqualStrings("Hello from RISC-V!\n3^10 = 59049\n", console.written());
}
// #endregion test-hello

// #region test-kernel
test "the kernel runs a program in user mode, serves its system calls, and stops it when it oversteps" {
    const ram = try std.testing.allocator.alloc(u8, 1 << 20);
    defer std.testing.allocator.free(ram);
    var console: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer console.deinit();
    _ = try run(ram, &console.writer, @embedFile("kernel.elf"), 1_000_000);
    const out = console.written();
    try std.testing.expect(std.mem.startsWith(u8, out,
        \\kernel: starting the program in user mode
        \\program: hello from user mode
        \\program: now reading a machine-mode register...
        \\kernel: the program was stopped: cause 0x00000002 at
    ));
    try std.testing.expect(std.mem.indexOf(u8, out, "never printed") == null);
}
// #endregion test-kernel
