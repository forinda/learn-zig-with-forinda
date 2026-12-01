//! A second program: many races, simulated with no screen, and how often each rider won.
//! `zig build stats -- 500` for 500 races (200 if you don't say).

const std = @import("std");
const simulate = @import("sim").sim.simulate;
const bar = @import("bars").bar; // from the bars package

/// How `races` races went: wins per rider (A to H), and punctures.
const Tally = struct { races: u32, wins: [8]u32 = @splat(0), punctures: u32 = 0 };

/// Races 0 to `races` - 1, each its own seed.
fn countWins(races: u32) Tally {
    var tally: Tally = .{ .races = races };
    for (0..races) |seed| {
        const result = simulate(seed);
        if (result.winner) |w| tally.wins[w - 'A'] += 1;
        tally.punctures += result.punctures;
    }
    return tally;
}

pub fn main(init: std.process.Init) !void {
    var buffer: [1024]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const races = if (args.len > 1) std.fmt.parseInt(u32, args[1], 10) catch {
        try out.print("usage: stats [races]\n", .{});
        return out.flush();
    } else 200;
    const tally = countWins(races);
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
    const tally = countWins(50);
    var total: u32 = 0;
    for (tally.wins) |w| total += w;
    try std.testing.expectEqual(@as(u32, 50), total);
    try std.testing.expectEqual(@as(u32, 50), tally.races);
}

test "the same races, the same counts" {
    try std.testing.expectEqualDeep(countWins(30), countWins(30));
}
