//! contests: Grundy numbers.

const std = @import("std");
const grundy = @import("grundy.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [8192]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    // #region drawn
    {
        var g: [31]u64 = undefined;
        grundy.subtractionGrundy(&[_]u64{ 1, 3, 4 }, &g);
        try out.writeAll("Grundy numbers for the subtraction game {1,3,4}\n  pile  ");
        for (0..31) |k| try out.print("{d: >2} ", .{k % 10});
        try out.writeAll("\n  number");
        for (0..31) |k| try out.print("{d: >2} ", .{g[k]});
        try out.writeAll("\n  The zeros sit at 0 and 2 mod 7, which is exactly step 58's answer for this game.\n");
        try out.writeAll("  The other values are the new information: a 1 and a 2 are both wins on their own\n");
        try out.writeAll("  and cancel in a sum, which a win/lose table cannot express.\n\n");
    }
    // #endregion drawn

    // #region why
    // Why a win/lose table is not enough: two lost games can sum to a lost game, two won games can too.
    {
        var g: [31]u64 = undefined;
        grundy.subtractionGrundy(&[_]u64{ 1, 3, 4 }, &g);

        try out.writeAll("two piles of the same game, and what a win/lose table cannot tell you\n");
        try out.writeAll("        piles   each alone      numbers   together\n");
        for ([_][2]usize{ .{ 1, 1 }, .{ 1, 3 }, .{ 3, 3 }, .{ 5, 6 }, .{ 2, 7 }, .{ 4, 11 } }) |pair| {
            const a = g[pair[0]];
            const b = g[pair[1]];
            try out.print("  {d: >2} and {d: >2}   {s: >10}   {d: >4} {d: >4}   {s: >8}\n", .{
                pair[0],
                pair[1],
                if (a != 0 and b != 0) "both won" else if (a == 0 and b == 0) "both lost" else "one each",
                a,
                b,
                if (grundy.sumWins(&[_]u64{ a, b })) "won" else "lost",
            });
        }
        try out.writeAll("  Two WON games summing to a lost one is the row that matters: 1 and 1 are each\n");
        try out.writeAll("  winnable alone and the pair is lost, because the numbers are equal and cancel.\n");
        try out.writeAll("  Knowing only won-or-lost for each part cannot produce that answer. The number\n");
        try out.writeAll("  can, and the rule for combining them is step 57's exclusive-or unchanged.\n\n");
    }
    // #endregion why

    // #region split
    // Grundy's game, where a single-pile table is not even the right shape.
    {
        var g: [61]u64 = undefined;
        grundy.grundysGame(&g);
        try out.writeAll("Grundy's game: split a pile into two UNEQUAL parts\n  pile  ");
        for (0..31) |k| try out.print("{d: >2} ", .{k % 10});
        try out.writeAll("\n  number");
        for (0..31) |k| try out.print("{d: >2} ", .{g[k]});
        try out.writeAll("\n");

        var zeros: usize = 0;
        for (g[0..61]) |v| {
            if (v == 0) zeros += 1;
        }
        try out.print("  {d} of the first 61 piles have number zero, so most single piles are winnable.\n", .{zeros});
        try out.writeAll("  No period is known for this game - it has been computed to many millions of\n");
        try out.writeAll("  entries without one appearing, and whether it is eventually periodic is open.\n");
        try out.writeAll("  So the table IS the answer here, and the numbers are what make a multi-pile\n");
        try out.writeAll("  position answerable at all.\n\n");
    }
    // #endregion split

    // #region speed
    // What the numbers buy: the search against the table, on combined positions.
    {
        const allowed = [_]u64{ 1, 3, 4 };
        var g: [201]u64 = undefined;
        grundy.subtractionGrundy(&allowed, &g);

        try out.writeAll("a position made of several piles, two ways\n");
        try out.writeAll("                     piles     search   numbers   agree       search time\n");
        for ([_][]const usize{
            &[_]usize{ 4, 5 },
            &[_]usize{ 6, 7, 8 },
            &[_]usize{ 8, 9, 10 },
            &[_]usize{ 9, 10, 11 },
        }) |piles| {
            var scratch: [8]usize = undefined;
            @memcpy(scratch[0..piles.len], piles);
            var numbers: [8]u64 = undefined;
            for (piles, 0..) |p, i| numbers[i] = g[p];

            const started = std.Io.Clock.now(.awake, init.io);
            const searched = searchWins(&allowed, scratch[0..piles.len]);
            const took = nanos(started, init.io);
            const formula = grundy.sumWins(numbers[0..piles.len]);

            var written: usize = 0;
            try out.writeAll("  ");
            for (piles) |p| {
                try out.print("{d} ", .{p});
                written += digits(p) + 1;
            }
            while (written < 26) : (written += 1) try out.writeAll(" ");
            try out.print("{s: >7}   {s: >7}   {s: >5}   {d: >12.3} ms\n", .{
                if (searched) "wins" else "loses",
                if (formula) "wins" else "loses",
                if (searched == formula) "yes" else "NO",
                took,
            });
        }

        // And the answer for piles far beyond any search.
        const huge = [_]usize{ 100, 150, 200 };
        var numbers: [3]u64 = undefined;
        for (huge, 0..) |p, i| numbers[i] = g[p];
        try out.print("  {d} {d} {d}", .{ huge[0], huge[1], huge[2] });
        try out.print("            numbers {d} {d} {d}, so the player to move {s}\n", .{
            numbers[0], numbers[1], numbers[2],
            if (grundy.sumWins(&numbers)) "wins" else "loses",
        });
        try out.writeAll("  The last row is instant and the search would never reach it. Three numbers\n");
        try out.writeAll("  looked up in a table and exclusive-ored together - which is the theorem's whole\n");
        try out.writeAll("  claim, used.\n");
    }
    // #endregion speed
}

fn searchWins(allowed: []const u64, piles: []usize) bool {
    for (piles, 0..) |p, i| {
        for (allowed) |a| {
            if (a <= p) {
                piles[i] = p - @as(usize, @intCast(a));
                const opponent_wins = searchWins(allowed, piles);
                piles[i] = p;
                if (!opponent_wins) return true;
            }
        }
    }
    return false;
}

fn digits(x: usize) usize {
    var n: usize = 1;
    var v = x;
    while (v >= 10) : (v /= 10) n += 1;
    return n;
}

fn nanos(started: std.Io.Timestamp, io: std.Io) f64 {
    const ended = std.Io.Clock.now(.awake, io);
    return @as(f64, @floatFromInt(started.durationTo(ended).nanoseconds)) / 1e6;
}

test {
    _ = @import("grundy.zig");
}
