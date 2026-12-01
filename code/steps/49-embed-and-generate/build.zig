const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});
    const seed = b.option(u64, "seed", "Race every season with this seed (default: a fresh one each time)");
    const options = b.addOptions();
    options.addOption(?u64, "seed", seed);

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

    // #region generate
    // The built-in courses, generated while building: a program of our own (built for this computer, whatever the
    // target) reads every course file and writes a Zig file, which the game imports as "builtin_courses".
    const gen = b.addExecutable(.{
        .name = "gen_courses",
        .root_module = b.createModule(.{ .root_source_file = b.path("tools/gen_courses.zig"), .target = b.graph.host }),
    });
    const run_gen = b.addRunArtifact(gen);
    const generated = run_gen.addOutputFileArg("builtin_courses.zig");
    for (courseFiles(b)) |name| run_gen.addFileArg(b.path(b.fmt("courses/{s}", .{name}))); // each file is an input
    game.addAnonymousImport("builtin_courses", .{ .root_source_file = generated });
    // #endregion generate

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

    const run = b.addRunArtifact(exe);
    run.addPassthruArgs();
    b.step("run", "Run the game").dependOn(&run.step);
    const run_stats = b.addRunArtifact(stats);
    run_stats.addPassthruArgs(); // zig build stats -- 500
    b.step("stats", "Simulate many seasons and count the wins").dependOn(&run_stats.step);

    // Each module's tests are their own test program; `zig build test` runs all three.
    const test_step = b.step("test", "Run the tests");
    const check = b.step("check", "Check that everything compiles");
    for ([_]*std.Build.Module{ sim, game, stats_mod, gen.root_module }) |mod| {
        const tests = b.addTest(.{ .root_module = mod });
        test_step.dependOn(&b.addRunArtifact(tests).step);
        check.dependOn(&tests.step);
    }
    check.dependOn(&exe.step);
    check.dependOn(&stats.step);
}

// #region course-files
/// The names of the .txt files in the courses folder, sorted. Zig caches what build() decided, so it's told that the
/// decision depends on the folder: a course file added, removed or renamed runs build() again.
fn courseFiles(b: *std.Build) []const []const u8 {
    b.dependOnDirectoryContents(b.path("courses"));
    var names: std.ArrayList([]const u8) = .empty;
    var dir = b.root.openDir(b.graph.io, "courses", .{ .iterate = true }) catch return &.{};
    defer dir.close(b.graph.io);
    var entries = dir.iterate();
    while (entries.next(b.graph.io) catch null) |entry| {
        if (entry.kind == .file and std.mem.endsWith(u8, entry.name, ".txt")) names.append(b.allocator, b.dupe(entry.name)) catch @panic("OOM");
    }
    std.mem.sort([]const u8, names.items, {}, struct {
        fn lessThan(_: void, a: []const u8, c: []const u8) bool {
            return std.mem.lessThan(u8, a, c);
        }
    }.lessThan);
    return names.items;
}
// #endregion course-files
