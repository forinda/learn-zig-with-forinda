const std = @import("std");

// A package's build.zig says what it offers. This one offers one module, "bars", and its tests.
pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});
    const bars = b.addModule("bars", .{ .root_source_file = b.path("src/bars.zig"), .target = target, .optimize = optimize });
    const tests = b.addTest(.{ .root_module = bars });
    b.step("test", "Run the tests").dependOn(&b.addRunArtifact(tests).step);
}
