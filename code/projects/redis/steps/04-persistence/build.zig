const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});
    // The key-value database from Project 1, as a package (build.zig.zon names it).
    const kv = b.dependency("kv", .{ .target = target, .optimize = optimize }).module("kv");
    const exe = b.addExecutable(.{
        .name = "zedis",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/main.zig"),
            .target = target,
            .optimize = optimize,
            .imports = &.{.{ .name = "kv", .module = kv }},
        }),
    });
    b.installArtifact(exe);

    const run = b.addRunArtifact(exe);
    run.addPassthruArgs(); // zig build run -- --port 6380
    b.step("run", "Run zedis").dependOn(&run.step);

    // zedis's tests, and the kv package's.
    const test_step = b.step("test", "Run the tests");
    for ([_]*std.Build.Module{ exe.root_module, kv }) |module| {
        test_step.dependOn(&b.addRunArtifact(b.addTest(.{ .root_module = module })).step);
    }
}
