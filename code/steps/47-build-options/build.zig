const std = @import("std");

pub fn build(b: *std.Build) void {
    // #region options
    // Options: `zig build -Dname=value`. The standard two pick the system to build for and how to optimize.
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});
    // One of the game's own: a season's seed, built into the program (`zig build run -Dseed=42`).
    const seed = b.option(u64, "seed", "Race every season with this seed (default: a fresh one each time)");
    const options = b.addOptions();
    options.addOption(?u64, "seed", seed);
    // #endregion options

    // #region artifacts
    const mod = b.createModule(.{ .root_source_file = b.path("src/main.zig"), .target = target, .optimize = optimize });
    mod.addOptions("build_options", options); // the code reads them with @import("build_options")
    const exe = b.addExecutable(.{ .name = "tour", .root_module = mod });
    b.installArtifact(exe);
    // #endregion artifacts

    // #region steps
    const run = b.addRunArtifact(exe);
    run.addPassthruArgs();
    b.step("run", "Run the game").dependOn(&run.step);

    const tests = b.addTest(.{ .root_module = mod });
    b.step("test", "Run the tests").dependOn(&b.addRunArtifact(tests).step);

    // `zig build check`: compile the game and the tests, run nothing, install nothing. Quick, for an editor.
    const check = b.step("check", "Check that everything compiles");
    check.dependOn(&exe.step);
    check.dependOn(&tests.step);
    // #endregion steps
}
