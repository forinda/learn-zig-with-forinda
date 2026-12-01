const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});
    const seed = b.option(u64, "seed", "Race every season with this seed (default: a fresh one each time)");
    const options = b.addOptions();
    options.addOption(?u64, "seed", seed);
    // #region version
    // The version is written once, in build.zig.zon, and the program is told it while building: `tour --version`.
    const version = @import("build.zig.zon").version;
    options.addOption([]const u8, "version", version);
    // #endregion version

    // The built-in courses, generated while building by a program built for this computer (see step 49).
    const gen = b.addExecutable(.{
        .name = "gen_courses",
        .root_module = b.createModule(.{ .root_source_file = b.path("tools/gen_courses.zig"), .target = b.graph.host }),
    });
    const run_gen = b.addRunArtifact(gen);
    const generated = run_gen.addOutputFileArg("builtin_courses.zig");
    for (courseFiles(b)) |name| run_gen.addFileArg(b.path(b.fmt("courses/{s}", .{name})));

    // A dependency, named in build.zig.zon: its build.zig runs with these options, and offers the "bars" module.
    const bars = b.dependency("bars", .{ .target = target, .optimize = optimize }).module("bars");

    const programs = addPrograms(b, target, optimize, options, generated, bars);
    b.installArtifact(programs.tour);
    b.installArtifact(programs.stats);
    b.installArtifact(programs.board);
    b.installArtifact(programs.netinfo);

    const run = b.addRunArtifact(programs.tour);
    run.addPassthruArgs();
    b.step("run", "Run the game").dependOn(&run.step);
    const run_stats = b.addRunArtifact(programs.stats);
    run_stats.addPassthruArgs(); // zig build stats -- 500
    b.step("stats", "Simulate many seasons and count the wins").dependOn(&run_stats.step);
    const run_netinfo = b.addRunArtifact(programs.netinfo);
    run_netinfo.addPassthruArgs(); // zig build netinfo -- 192.168.1.37/24
    b.step("netinfo", "Show what an IPv4 address and prefix mean").dependOn(&run_netinfo.step);
    const run_board = b.addRunArtifact(programs.board);
    run_board.addPassthruArgs(); // zig build board -- --port 7171
    b.step("board", "Run the results server").dependOn(&run_board.step);
    // `zig build bench -Doptimize=ReleaseFast`: how long a race takes, in the mode you choose.
    const run_bench = b.addRunArtifact(programs.bench);
    b.step("bench", "Time how long a race takes to simulate").dependOn(&run_bench.step);
    // `zig build layout -Doptimize=ReleaseFast`: the same question over riders stored two ways.
    const run_layout = b.addRunArtifact(programs.layout);
    b.step("layout", "Time the riders stored by rider and by field").dependOn(&run_layout.step);

    // Every module's tests: the game's, the rules', the stats tool's, the generator's, and the package's.
    const test_step = b.step("test", "Run the tests");
    const check = b.step("check", "Check that everything compiles");
    for ([_]*std.Build.Module{ programs.sim, programs.tour.root_module, programs.stats.root_module, programs.board.root_module, programs.net, programs.netinfo.root_module, programs.bench.root_module, programs.layout.root_module, gen.root_module, bars, b.dependency("ride", .{ .target = target, .optimize = optimize }).module("ride") }) |mod| {
        const tests = b.addTest(.{ .root_module = mod });
        test_step.dependOn(&b.addRunArtifact(tests).step);
        check.dependOn(&tests.step);
    }
    check.dependOn(&programs.tour.step);
    check.dependOn(&programs.stats.step);
    check.dependOn(&programs.board.step);
    check.dependOn(&programs.netinfo.step);
    check.dependOn(&programs.bench.step);
    check.dependOn(&programs.layout.step);

    // `zig build release`: the game for three systems, from whichever one you're on, each in zig-out/release/<name>.
    const release = b.step("release", "Build the game for Linux, Windows and macOS");
    const systems = [_]struct { name: []const u8, query: std.Target.Query }{
        .{ .name = "x86_64-linux", .query = .{ .cpu_arch = .x86_64, .os_tag = .linux } },
        .{ .name = "x86_64-windows", .query = .{ .cpu_arch = .x86_64, .os_tag = .windows } },
        .{ .name = "aarch64-macos", .query = .{ .cpu_arch = .aarch64, .os_tag = .macos } },
    };
    for (systems) |system| {
        const for_system = b.resolveTargetQuery(system.query);
        const release_bars = b.dependency("bars", .{ .target = for_system, .optimize = .ReleaseSafe }).module("bars");
        const built = addPrograms(b, for_system, .ReleaseSafe, options, generated, release_bars);
        built.tour.root_module.strip = true; // no debug info: a player doesn't need it, and it's most of the size
        // #region release-folder
        // zig-out/release/tour-0.1.0-x86_64-linux/: the program, the courses it reads, and how to use it.
        const folder = b.fmt("release/tour-{s}-{s}", .{ version, system.name });
        const install = b.addInstallArtifact(built.tour, .{ .dest_dir = .{ .override = .{ .custom = folder } } });
        const courses = b.addInstallDirectory(.{ .source_dir = b.path("courses"), .install_dir = .prefix, .install_subdir = b.fmt("{s}/courses", .{folder}) });
        const readme = b.addInstallFile(b.path("README.md"), b.fmt("{s}/README.md", .{folder}));
        // #endregion release-folder
        release.dependOn(&install.step);
        release.dependOn(&courses.step);
        release.dependOn(&readme.step);
    }
}

const Programs = struct { sim: *std.Build.Module, net: *std.Build.Module, tour: *std.Build.Step.Compile, stats: *std.Build.Step.Compile, board: *std.Build.Step.Compile, netinfo: *std.Build.Step.Compile, bench: *std.Build.Step.Compile, layout: *std.Build.Step.Compile };

/// The rules module and the two programs, for one target and optimize mode: a function, so the release step can
/// build the same thing for each system.
fn addPrograms(
    b: *std.Build,
    target: std.Build.ResolvedTarget,
    optimize: std.builtin.OptimizeMode,
    options: *std.Build.Step.Options,
    generated: std.Build.LazyPath,
    bars: *std.Build.Module,
) Programs {
    // The rules now include some C: src/c/pace.c is compiled into the sim module, linked against the C library
    // (snprintf), and its header is translated into Zig, as a module named "c".
    const sim = b.createModule(.{
        .root_source_file = b.path("src/sim/root.zig"),
        .target = target,
        .optimize = optimize,
        .link_libc = true,
    });
    // #region ride
    // The interpreter, as a package: races can take riders' tactics from scripts.
    sim.addImport("ride", b.dependency("ride", .{ .target = target, .optimize = optimize }).module("ride"));
    // #endregion ride
    sim.addCSourceFile(.{ .file = b.path("src/c/pace.c"), .flags = &.{ "-std=c99", "-Wall", "-Wextra" } });
    // SQLite: a package with no build.zig, only C files. Its sqlite3.c is compiled into the same module, with a
    // few of SQLite's own options to leave out what the game doesn't use.
    const sqlite = b.dependency("sqlite", .{});
    sim.addCSourceFile(.{
        .file = sqlite.path("sqlite3.c"),
        .flags = &.{ "-DSQLITE_THREADSAFE=0", "-DSQLITE_OMIT_LOAD_EXTENSION", "-DSQLITE_DQS=0" },
    });
    // Both headers, translated together (src/c/c.h includes them), as the module "c".
    const c_h = b.addTranslateC(.{ .root_source_file = b.path("src/c/c.h"), .target = target, .optimize = optimize });
    c_h.addIncludePath(sqlite.path(""));
    sim.addImport("c", c_h.createModule());
    const game = b.createModule(.{
        .root_source_file = b.path("src/main.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "sim", .module = sim }},
    });
    game.addOptions("build_options", options);
    game.addAnonymousImport("builtin_courses", .{ .root_source_file = generated });
    const stats = b.createModule(.{
        .root_source_file = b.path("src/stats.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{ .{ .name = "sim", .module = sim }, .{ .name = "bars", .module = bars } },
    });
    // A third program: the results server. Like stats, it imports the rules and nothing of the game's.
    const board = b.createModule(.{
        .root_source_file = b.path("src/board/main.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "sim", .module = sim }},
    });
    // Addresses, subnets and packet headers (step 55), and the program that prints what an address means.
    const net = b.createModule(.{ .root_source_file = b.path("src/net/ip.zig"), .target = target, .optimize = optimize });
    const netinfo = b.createModule(.{
        .root_source_file = b.path("src/netinfo.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "net", .module = net }},
    });
    // The benchmark (step 64): the rules and a clock, nothing else.
    const bench = b.createModule(.{
        .root_source_file = b.path("src/bench.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "sim", .module = sim }},
    });
    // Riders by rider and by field (step 66).
    const layout = b.createModule(.{
        .root_source_file = b.path("src/layout.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "sim", .module = sim }},
    });
    return .{
        .layout = b.addExecutable(.{ .name = "layout", .root_module = layout }),
        .bench = b.addExecutable(.{ .name = "bench", .root_module = bench }),
        .net = net,
        .netinfo = b.addExecutable(.{ .name = "netinfo", .root_module = netinfo }),
        .board = b.addExecutable(.{ .name = "board", .root_module = board }),
        .sim = sim,
        .tour = b.addExecutable(.{ .name = "tour", .root_module = game }),
        .stats = b.addExecutable(.{ .name = "stats", .root_module = stats }),
    };
}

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
