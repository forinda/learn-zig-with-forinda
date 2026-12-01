//! ride as a package: the interpreter from steps 01 to 04, for a program to embed.
const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});
    const ride = b.addModule("ride", .{ .root_source_file = b.path("src/ride.zig"), .target = target, .optimize = optimize });
    const tests = b.addTest(.{ .root_module = ride });
    b.step("test", "Run ride's tests").dependOn(&b.addRunArtifact(tests).step);
}
