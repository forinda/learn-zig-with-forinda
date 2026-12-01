//! A second program: many races, simulated with no screen, and how often each rider won.
//! `zig build stats -- 500` for 500 races (200 if you don't say).

const std = @import("std");
const simulate = @import("sim").sim.simulate;
const bar = @import("bars").bar; // from the bars package

/// How `races` races went: wins per rider (A to H), and punctures.
const Tally = struct {
    races: u32,
    wins: [8]u32 = @splat(0),
    punctures: u32 = 0,

    /// Two counts of different races, together.
    fn add(a: Tally, b: Tally) Tally {
        var sum: Tally = .{ .races = a.races + b.races, .punctures = a.punctures + b.punctures };
        for (&sum.wins, a.wins, b.wins) |*w, x, y| w.* = x + y;
        return sum;
    }
};

// #region count-range
/// Races `first` to `end` - 1, each its own seed: one task's share. It writes only to its own `tally`, so tasks
/// running at once share nothing and need no lock.
fn countRange(first: u32, end: u32, tally: *Tally) void {
    tally.* = .{ .races = end - first };
    for (first..end) |seed| {
        const result = simulate(seed);
        if (result.winner) |w| tally.wins[w - 'A'] += 1;
        tally.punctures += result.punctures;
    }
}
// #endregion count-range

const max_parts = 64;

// #region count-wins
/// Races 0 to `races` - 1, split into `parts` shares that run at the same time, one per core: every race is
/// independent of the others, so the order they run in can't change the counts.
fn countWins(io: std.Io, races: u32, parts: usize) !Tally {
    const n: u32 = @intCast(std.math.clamp(parts, 1, max_parts));
    var tallies: [max_parts]Tally = undefined;
    var group: std.Io.Group = .init;
    for (0..n) |i| {
        const first: u32 = @intCast(races * i / n);
        const end: u32 = @intCast(races * (i + 1) / n);
        group.async(io, countRange, .{ first, end, &tallies[i] });
    }
    try group.await(io); // every share done (or this task cancelled)
    var total: Tally = .{ .races = 0 };
    for (tallies[0..n]) |tally| total = total.add(tally);
    return total;
}
// #endregion count-wins

pub fn main(init: std.process.Init) !void {
    var buffer: [1024]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const races = if (args.len > 1) std.fmt.parseInt(u32, args[1], 10) catch {
        try out.print("usage: stats [races]\n", .{});
        return out.flush();
    } else 200;
    const cores = std.Thread.getCpuCount() catch 1;
    const tally = try countWins(init.io, races, cores);
    try out.print("{d} races, {d} punctures\n", .{ tally.races, tally.punctures });
    const most = std.mem.max(u32, &tally.wins);
    for (tally.wins, 0..) |wins, i| {
        try out.print("  {c}  {d:>4}  ", .{ @as(u8, @intCast('A' + i)), wins });
        try bar(out, wins, most, 40);
        try out.writeAll("\n");
    }
    try out.flush();
}

test "every race is counted once, and every race has a winner" {
    const tally = try countWins(std.testing.io, 50, 4);
    var total: u32 = 0;
    for (tally.wins) |w| total += w;
    try std.testing.expectEqual(@as(u32, 50), total);
    try std.testing.expectEqual(@as(u32, 50), tally.races);
}

test "split over any number of tasks, the counts are the same as one task's" {
    for ([_]u32{ 0, 1, 7, 500 }) |races| {
        var one: Tally = undefined;
        countRange(0, races, &one);
        for ([_]usize{ 1, 3, 12, 64, 1000 }) |parts| {
            try std.testing.expectEqualDeep(one, try countWins(std.testing.io, races, parts));
        }
    }
}
