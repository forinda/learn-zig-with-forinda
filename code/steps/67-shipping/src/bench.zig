//! How long a race takes to simulate, measured so the number means something:
//! `zig build bench -Doptimize=ReleaseFast` (try each mode: the differences are the point).

const std = @import("std");
const simulate = @import("sim").sim.simulate;

const races_per_run = 500;
const warm_up_runs = 2; // not counted: caches, page faults, the CPU raising its clock
const runs = 9; // counted: an odd number has a middle one

// #region work
/// The work being measured: `races_per_run` races, from `first_seed` on. It returns something that depends on every
/// race, and the caller hands it to `doNotOptimizeAway`: work whose result is never used can be deleted by the
/// optimiser, and then you'd be timing an empty loop.
fn work(first_seed: u64) u64 {
    var total_s: u64 = 0;
    for (0..races_per_run) |i| total_s += simulate(first_seed + i).clock_s;
    return total_s;
}
// #endregion work

// #region median
/// The middle value: one slow run (another program woke up, the laptop throttled) moves the mean, not the median.
fn median(times_ns: []u64) u64 {
    std.mem.sortUnstable(u64, times_ns, {}, std.sort.asc(u64));
    return times_ns[times_ns.len / 2];
}
// #endregion median

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    var buffer: [1024]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), io, &buffer);
    const out = &stdout.interface;

    // #region measure
    // Each run reads its first seed through a `volatile` pointer: the optimiser must assume it could be anything, each
    // time, so it can't work the races out once and reuse the answer.
    var seed_zero: u64 = 0;
    const first_seed: *volatile u64 = &seed_zero;
    for (0..warm_up_runs) |_| std.mem.doNotOptimizeAway(work(first_seed.*));
    var times_ns: [runs]u64 = undefined;
    for (&times_ns) |*time_ns| {
        const start = std.Io.Timestamp.now(io, .awake);
        std.mem.doNotOptimizeAway(work(first_seed.*));
        time_ns.* = @intCast(start.untilNow(io, .awake).toNanoseconds());
    }
    // #endregion measure
    const fastest = std.mem.min(u64, &times_ns);
    const middle = median(&times_ns);
    try out.print("{s}: {d} runs of {d} races\n", .{ @tagName(@import("builtin").mode), runs, races_per_run });
    try out.print("  per race: fastest {d:.1} us, median {d:.1} us\n", .{ perRace_us(fastest), perRace_us(middle) });
    try out.flush();
}

fn perRace_us(run_ns: u64) f64 {
    return @as(f64, @floatFromInt(run_ns)) / races_per_run / 1000;
}

test "the median is the middle, whatever the order" {
    var times = [_]u64{ 9, 1, 5, 7, 3 };
    try std.testing.expectEqual(@as(u64, 5), median(&times));
}

test "the work is the same every time: the same seeds, the same races" {
    try std.testing.expectEqual(work(0), work(0));
    try std.testing.expect(work(0) > 0);
}
