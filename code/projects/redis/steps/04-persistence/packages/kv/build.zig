//! kv as a package: Project 1's key-value database (step 05), with `keyIterator` and `sync` added for zedis.
const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});
    const kv = b.addModule("kv", .{ .root_source_file = b.path("src/kv.zig"), .target = target, .optimize = optimize });
    const tests = b.addTest(.{ .root_module = kv });
    b.step("test", "Run kv's tests").dependOn(&b.addRunArtifact(tests).step);
}
