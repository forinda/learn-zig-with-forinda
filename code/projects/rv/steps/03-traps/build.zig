const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    // #region guest
    // The guest: a program for the machine rv builds, compiled for RISC-V. 32-bit, the base instructions only
    // (generic_rv32: no multiply, no compressed instructions), no operating system ("freestanding").
    const riscv = b.resolveTargetQuery(.{
        .cpu_arch = .riscv32,
        .os_tag = .freestanding,
        .cpu_model = .{ .explicit = &std.Target.riscv.cpu.generic_rv32 },
    });
    const hello = b.addExecutable(.{
        .name = "hello",
        .root_module = b.createModule(.{ .root_source_file = b.path("guest/hello.zig"), .target = riscv, .optimize = .ReleaseSmall }),
    });
    hello.setLinkerScript(b.path("guest/link.ld"));
    hello.entry = .disabled; // the linker script names it
    b.getInstallStep().dependOn(&b.addInstallArtifact(hello, .{ .dest_dir = .{ .override = .{ .custom = "guest" } } }).step);
    // #endregion guest
    const kernel = b.addExecutable(.{
        .name = "kernel",
        .root_module = b.createModule(.{ .root_source_file = b.path("guest/kernel.zig"), .target = riscv, .optimize = .ReleaseSmall }),
    });
    kernel.setLinkerScript(b.path("guest/link.ld"));
    kernel.entry = .disabled;
    b.getInstallStep().dependOn(&b.addInstallArtifact(kernel, .{ .dest_dir = .{ .override = .{ .custom = "guest" } } }).step);

    const exe = b.addExecutable(.{
        .name = "rv",
        .root_module = b.createModule(.{ .root_source_file = b.path("src/main.zig"), .target = target, .optimize = optimize }),
    });
    exe.root_module.addAnonymousImport("hello.elf", .{ .root_source_file = hello.getEmittedBin() }); // for the tests
    exe.root_module.addAnonymousImport("kernel.elf", .{ .root_source_file = kernel.getEmittedBin() });
    b.installArtifact(exe);

    const run = b.addRunArtifact(exe);
    run.addPassthruArgs(); // zig build run -- run zig-out/guest/hello
    b.step("run", "Run rv").dependOn(&run.step);

    // `zig build hello`: the guest, on the emulator.
    const run_hello = b.addRunArtifact(exe);
    run_hello.addArg("run");
    run_hello.addFileArg(hello.getEmittedBin());
    b.step("hello", "Run the hello guest on the emulator").dependOn(&run_hello.step);

    // `zig build kernel`: the kernel and its program, on the emulator.
    const run_kernel = b.addRunArtifact(exe);
    run_kernel.addArg("run");
    run_kernel.addFileArg(kernel.getEmittedBin());
    b.step("kernel", "Run the kernel on the emulator").dependOn(&run_kernel.step);

    const tests = b.addTest(.{ .root_module = exe.root_module });
    b.step("test", "Run the tests").dependOn(&b.addRunArtifact(tests).step);
}
