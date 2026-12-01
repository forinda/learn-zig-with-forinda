//! Does the layout of the riders in memory matter? `zig build layout -Doptimize=ReleaseFast` times one question,
//! "who's in front?", over fields from a thousand riders to a million, with the riders stored two ways.

const std = @import("std");
const race = @import("sim").race;
const Rider = race.Rider;

// #region soa
/// The same riders, stored by field: all the positions together, all the speeds together, and so on. Asking
/// "who's in front?" reads `items(.position_m)`, one array of 8-byte numbers and nothing else.
const Field = std.MultiArrayList(Rider);
// #endregion soa

// #region simd
/// Who's in front, from the positions alone, a vector at a time: `@max` compares several positions in one
/// instruction, `@reduce` finds the largest in the vector. The first rider at that position leads, as in `leaderOf`.
fn frontByVectors(positions: []const f64) usize {
    const n = std.simd.suggestVectorLength(f64) orelse 4;
    const V = @Vector(n, f64);
    var best: V = @splat(-std.math.inf(f64));
    var i: usize = 0;
    while (i + n <= positions.len) : (i += n) best = @max(best, @as(V, positions[i..][0..n].*));
    var max = @reduce(.Max, best);
    for (positions[i..]) |p| max = @max(max, p);
    return std.mem.indexOfScalar(f64, positions, max).?;
}
// #endregion simd

/// A field of `n` riders spread along the course, both ways round. The caller frees both.
fn makeField(gpa: std.mem.Allocator, n: usize, seed: u64) !struct { []Rider, Field } {
    var prng: std.Random.DefaultPrng = .init(seed);
    const by_rider = try gpa.alloc(Rider, n);
    errdefer gpa.free(by_rider);
    var by_field: Field = .empty;
    try by_field.ensureTotalCapacity(gpa, n);
    for (by_rider) |*rider| {
        rider.* = .{ .name = 'A', .speed_mps = 10, .position_m = prng.random().float(f64) * 12_500 };
        by_field.appendAssumeCapacity(rider.*);
    }
    return .{ by_rider, by_field };
}

/// The median time of one call of `question` over `field`, in nanoseconds, from nine runs of enough calls each to
/// take a measurable time.
fn timeIt(io: std.Io, calls: usize, question: anytype, field: anytype) u64 {
    var times: [9]u64 = undefined;
    for (&times) |*time| {
        const start = std.Io.Timestamp.now(io, .awake);
        for (0..calls) |_| {
            std.mem.doNotOptimizeAway(field.ptr); // as if the field might have changed: ask again each time
            std.mem.doNotOptimizeAway(question(field));
        }
        time.* = @intCast(@divTrunc(start.untilNow(io, .awake).toNanoseconds(), calls));
    }
    std.mem.sortUnstable(u64, &times, {}, std.sort.asc(u64));
    return times[4];
}

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    var buffer: [1024]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), io, &buffer);
    const out = &stdout.interface;
    try out.print("a rider is {d} bytes; a position is {d}\n", .{ @sizeOf(Rider), @sizeOf(f64) });
    try out.print("{s:>9}  {s:>9}  {s:>12}  {s:>12}  {s:>12}\n", .{ "riders", "MB", "by rider", "by field", "vectors" });
    for ([_]usize{ 1_000, 10_000, 100_000, 1_000_000 }) |n| {
        const by_rider, var by_field = try makeField(init.gpa, n, 1);
        defer init.gpa.free(by_rider);
        defer by_field.deinit(init.gpa);
        const calls = 20_000_000 / n; // about the same work at every size
        // #region measure
        const aos = timeIt(io, calls, race.leaderOf, by_rider);
        const soa = timeIt(io, calls, indexOfMax, by_field.items(.position_m));
        const simd = timeIt(io, calls, frontByVectors, by_field.items(.position_m));
        // #endregion measure
        const mb = @as(f64, @floatFromInt(n * @sizeOf(Rider))) / 1_000_000;
        try out.print("{d:>9}  {d:>9.1}  {d:>9} ns  {d:>9} ns  {d:>9} ns\n", .{ n, mb, aos, soa, simd });
        try out.flush();
    }
}

fn indexOfMax(positions: []const f64) usize {
    return std.mem.indexOfMax(f64, positions);
}

test "the three ways agree on who's in front" {
    const gpa = std.testing.allocator;
    for ([_]usize{ 1, 3, 8, 1000, 1001 }) |n| {
        const by_rider, var by_field = try makeField(gpa, n, n);
        defer gpa.free(by_rider);
        defer by_field.deinit(gpa);
        const front = race.leaderOf(by_rider);
        try std.testing.expectEqual(front, indexOfMax(by_field.items(.position_m)));
        try std.testing.expectEqual(front, frontByVectors(by_field.items(.position_m)));
    }
}

test "a tie goes to the first rider, every way" {
    const positions = [_]f64{ 5, 9, 2, 9, 9 };
    try std.testing.expectEqual(@as(usize, 1), frontByVectors(&positions));
    try std.testing.expectEqual(@as(usize, 1), indexOfMax(&positions));
}

test "a field by field holds the same riders" {
    const gpa = std.testing.allocator;
    const by_rider, var by_field = try makeField(gpa, 50, 7);
    defer gpa.free(by_rider);
    defer by_field.deinit(gpa);
    for (by_rider, 0..) |rider, i| try std.testing.expectEqualDeep(rider, by_field.get(i));
}
