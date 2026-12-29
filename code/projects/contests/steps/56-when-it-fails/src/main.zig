//! contests: where greedy stops working.

const std = @import("std");
const fails = @import("fails.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};


    // #region systems
    // Which coin systems greedy is right for, and the smallest amount where it is not.
    {
        var table: [4001]u32 = undefined;
        try out.writeAll("is taking the largest coin always right?\n");
        try out.writeAll("                       coins   right?   first amount where it is wrong\n");

        const systems = [_][]const u32{
            &[_]u32{ 1, 5, 10, 25 },
            &[_]u32{ 1, 2, 5, 10, 20, 50 },
            &[_]u32{ 1, 2, 4, 8, 16 },
            &[_]u32{ 1, 3, 4 },
            &[_]u32{ 1, 7, 10 },
            &[_]u32{ 1, 15, 25 },
        };
        for (systems) |coins| {
            var first: ?u32 = null;
            for (1..4001) |a| {
                const g = fails.greedyCoins(coins, @intCast(a));
                const best = fails.fewestCoins(coins, @intCast(a), &table);
                if (g != best) {
                    first = @intCast(a);
                    break;
                }
            }
            try out.writeAll("  ");
            var written: usize = 0;
            for (coins) |c| {
                try out.print("{d} ", .{c});
                written += countDigits(c) + 1;
            }
            while (written < 26) : (written += 1) try out.writeAll(" ");
            if (first) |f| {
                try out.print("  no     {d}\n", .{f});
            } else {
                try out.writeAll("  yes    -\n");
            }
        }
        try out.writeAll("  Nothing about the algorithm says which row it lands in. The everyday coins are\n");
        try out.writeAll("  canonical, which is why the idea feels obviously right - and 1 3 4 breaks at 6,\n");
        try out.writeAll("  where greedy takes 4+1+1 and the answer is 3+3.\n\n");
    }
    // #endregion systems

    // #region worse
    // Greedy that does not merely overspend but fails entirely.
    {
        var table: [200]u32 = undefined;
        try out.writeAll("greedy can also report no answer where one exists\n");
        try out.writeAll("        coins   amount        greedy    the truth\n");
        for ([_]struct { coins: []const u32, amount: u32 }{
            .{ .coins = &[_]u32{ 3, 5 }, .amount = 6 },
            .{ .coins = &[_]u32{ 3, 5 }, .amount = 9 },
            .{ .coins = &[_]u32{ 4, 6 }, .amount = 8 },
            .{ .coins = &[_]u32{ 2, 7 }, .amount = 6 },
        }) |c| {
            const g = fails.greedyCoins(c.coins, c.amount);
            const best = fails.fewestCoins(c.coins, c.amount, &table);
            try out.writeAll("  ");
            for (c.coins) |x| try out.print("{d} ", .{x});
            try out.print("      {d: >6}   ", .{c.amount});
            if (g) |gv| try out.print("{d: >6} coins", .{gv}) else try out.writeAll("    no answer");
            if (best) |b| try out.print("   {d: >4} coins\n", .{b}) else try out.writeAll("    no answer\n");
        }
        try out.writeAll("  Taking 5 from 6 leaves 1, which no coin covers. The greedy choice did not cost\n");
        try out.writeAll("  extra coins - it made the rest of the problem unsolvable. That is the distinction\n");
        try out.writeAll("  worth holding on to: a greedy choice can change what the remaining problem IS,\n");
        try out.writeAll("  and when it can, no exchange argument exists to be found.\n\n");
    }
    // #endregion worse

    // #region knapsack
    // How wrong the greedy knapsack gets.
    {
        const rounds: usize = 100_000;
        var wrong: usize = 0;
        var total_gap: f64 = 0;
        var worst_gap: f64 = 0;
        var worst: struct { w: [8]u64, v: [8]u64, n: usize, room: u64, greedy: u64, best: u64 } = undefined;

        var rng = std.Random.DefaultPrng.init(8080);
        const r = rng.random();
        for (0..rounds) |_| {
            const n = r.intRangeAtMost(usize, 2, 8);
            var weights: [8]u64 = undefined;
            var values: [8]u64 = undefined;
            for (0..n) |i| {
                weights[i] = r.intRangeAtMost(u64, 1, 20);
                values[i] = r.intRangeAtMost(u64, 1, 40);
            }
            const room = r.intRangeAtMost(u64, 1, 40);

            var order: [8]usize = undefined;
            var table: [41]u64 = undefined;
            const greedy = fails.greedyKnapsack(weights[0..n], values[0..n], room, order[0..n]);
            const best = fails.bestKnapsack(weights[0..n], values[0..n], room, &table);

            if (greedy < best) {
                wrong += 1;
                const gap = 100 * (1 - @as(f64, @floatFromInt(greedy)) / @as(f64, @floatFromInt(best)));
                total_gap += gap;
                if (gap > worst_gap) {
                    worst_gap = gap;
                    worst = .{ .w = weights, .v = values, .n = n, .room = room, .greedy = greedy, .best = best };
                }
            }
        }

        try out.print("the greedy knapsack over {d} random instances\n", .{rounds});
        try out.print("  worse than optimal   {d:.1}%\n", .{100 * @as(f64, @floatFromInt(wrong)) / @as(f64, @floatFromInt(rounds))});
        try out.print("  average shortfall    {d:.1}%\n", .{total_gap / @as(f64, @floatFromInt(wrong))});
        try out.print("  worst shortfall      {d:.1}%\n", .{worst_gap});
        try out.writeAll("  the worst instance   ");
        for (0..worst.n) |i| try out.print("(w{d} v{d}) ", .{ worst.w[i], worst.v[i] });
        try out.print("\n                       room {d}: greedy {d}, best {d}\n", .{ worst.room, worst.greedy, worst.best });
        try out.writeAll("  Taking the best value per weight is exactly right when items can be CUT, because\n");
        try out.writeAll("  then you can swap any fraction of a worse-ratio item for the same weight of a\n");
        try out.writeAll("  better one. With whole items that swap is unavailable, and the shortfall is not\n");
        try out.writeAll("  a rounding error - the worst case here loses most of the value.\n");
    }
    // #endregion knapsack
}

fn countDigits(x: u32) usize {
    var n: usize = 1;
    var v = x;
    while (v >= 10) : (v /= 10) n += 1;
    return n;
}

test {
    _ = @import("fails.zig");
}
