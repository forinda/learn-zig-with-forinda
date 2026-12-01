const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});
    const seed = b.option(u64, "seed", "Race every season with this seed (default: a fresh one each time)");
    const options = b.addOptions();
    options.addOption(?u64, "seed", seed);

    // #region modules
    // The rules: a module of their own, from src/sim/root.zig. Anything that imports "sim" gets them.
    const sim = b.createModule(.{ .root_source_file = b.path("src/sim/root.zig"), .target = target, .optimize = optimize });

    // The game: the terminal side, importing the rules by name.
    const game = b.createModule(.{
        .root_source_file = b.path("src/main.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "sim", .module = sim }},
    });
    game.addOptions("build_options", options);
    // #endregion modules

    // #region programs
    // Two programs from one project, sharing the rules.
    const exe = b.addExecutable(.{ .name = "tour", .root_module = game });
    b.installArtifact(exe);
    const stats_mod = b.createModule(.{
        .root_source_file = b.path("src/stats.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "sim", .module = sim }},
    });
    const stats = b.addExecutable(.{ .name = "stats", .root_module = stats_mod });
    b.installArtifact(stats);
    // #endregion programs

    // #region steps
    const run = b.addRunArtifact(exe);
    run.addPassthruArgs();
    b.step("run", "Run the game").dependOn(&run.step);
    const run_stats = b.addRunArtifact(stats);
    run_stats.addPassthruArgs(); // zig build stats -- 500
    b.step("stats", "Simulate many seasons and count the wins").dependOn(&run_stats.step);

    // Each module's tests are their own test program; `zig build test` runs all three.
    const test_step = b.step("test", "Run the tests");
    const check = b.step("check", "Check that everything compiles");
    for ([_]*std.Build.Module{ sim, game, stats_mod }) |mod| {
        const tests = b.addTest(.{ .root_module = mod });
        test_step.dependOn(&b.addRunArtifact(tests).step);
        check.dependOn(&tests.step);
    }
    check.dependOn(&exe.step);
    check.dependOn(&stats.step);
    // #endregion steps
}
