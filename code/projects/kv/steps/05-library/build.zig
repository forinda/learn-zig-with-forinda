const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});
    // #region module
    // The library, as a module other packages can use: b.dependency("kv", .{}).module("kv").
    const kv = b.addModule("kv", .{ .root_source_file = b.path("src/kv.zig"), .target = target, .optimize = optimize });
    // #endregion module
    const exe = b.addExecutable(.{
        .name = "kv",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/main.zig"),
            .target = target,
            .optimize = optimize,
            .imports = &.{.{ .name = "kv", .module = kv }},
        }),
    });
    b.installArtifact(exe);

    const run = b.addRunArtifact(exe);
    run.addPassthruArgs(); // zig build run -- set colour blue
    b.step("run", "Run kv").dependOn(&run.step);

    // `zig build bench -Doptimize=ReleaseFast`: a get by scanning the log, and through the index.
    const bench = b.addExecutable(.{
        .name = "bench",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/bench.zig"),
            .target = target,
            .optimize = optimize,
            .imports = &.{.{ .name = "kv", .module = kv }},
        }),
    });
    b.step("bench", "Time a get, by scanning and through the index").dependOn(&b.addRunArtifact(bench).step);

    // The library's tests, and the program's (which use the library only through its public API).
    const test_step = b.step("test", "Run the tests");
    for ([_]*std.Build.Module{ kv, exe.root_module }) |module| {
        test_step.dependOn(&b.addRunArtifact(b.addTest(.{ .root_module = module })).step);
    }
}
