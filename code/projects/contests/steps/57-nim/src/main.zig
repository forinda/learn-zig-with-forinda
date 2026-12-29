//! contests: Nim.

const std = @import("std");
const nim = @import("nim.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    // #region small
    {
        try out.writeAll("small positions, and the move that wins them\n");
        try out.writeAll("            piles   nim-sum   to move   the winning move\n");
        for ([_][]const u64{
            &[_]u64{},
            &[_]u64{1},
            &[_]u64{ 1, 1 },
            &[_]u64{ 1, 2 },
            &[_]u64{ 1, 2, 3 },
            &[_]u64{ 3, 4, 5 },
            &[_]u64{ 1, 3, 5, 7 },
            &[_]u64{ 10, 20, 30 },
        }) |piles| {
            var written: usize = 0;
            try out.writeAll("  ");
            for (piles) |p| {
                try out.print("{d} ", .{p});
                written += digits(p) + 1;
            }
            while (written < 18) : (written += 1) try out.writeAll(" ");
            const s = nim.nimSum(piles);
            try out.print("{d: >7}   {s: >7}   ", .{ s, if (s != 0) "wins" else "loses" });
            if (nim.winningMove(piles)) |m| {
                try out.print("take {d} from pile {d} (leaving {d})\n", .{ m.take, m.pile, piles[m.pile] - m.take });
            } else {
                try out.writeAll("none: every move loses\n");
            }
        }
        try out.writeAll("  1 2 3 has nim-sum zero, so whoever moves first loses - and 1 3 5 7 does too,\n");
        try out.writeAll("  which is why that position is a classic puzzle. The sizes look unbalanced and\n");
        try out.writeAll("  the exclusive-or says otherwise.\n\n");
    }
    // #endregion small

    // #region search
    // The formula against the definition. The search gets a budget, and is allowed to exceed it.
    {
        const limit: u64 = 200_000_000;
        try out.print("the xor rule against searching the game tree (budget {d} positions)\n", .{limit});
        try out.writeAll("        position     search   formula   agree          positions       time\n");
        for ([_][]const u64{
            &[_]u64{ 3, 3 },
            &[_]u64{ 4, 4 },
            &[_]u64{ 5, 5 },
            &[_]u64{ 5, 6, 7 },
            &[_]u64{ 6, 7, 8 },
            &[_]u64{ 7, 8, 9 },
            &[_]u64{ 8, 9, 10 },
        }) |piles| {
            var scratch: [4]u64 = undefined;
            @memcpy(scratch[0..piles.len], piles);

            var budget: Budget = .{ .limit = limit };
            const started = std.Io.Clock.now(.awake, init.io);
            const searched = searchWins(scratch[0..piles.len], &budget);
            const took = nanos(started, init.io);
            const formula = nim.firstPlayerWins(piles);

            var written: usize = 0;
            try out.writeAll("  ");
            for (piles) |p| {
                try out.print("{d} ", .{p});
                written += digits(p) + 1;
            }
            while (written < 16) : (written += 1) try out.writeAll(" ");
            if (budget.spent) {
                try out.print("{s: >7}   {s: >7}   {s: >5}   {d: >16}   {d: >6.0} ms\n", .{
                    "gave up", if (formula) "wins" else "loses", "-", budget.nodes, took,
                });
            } else {
                try out.print("{s: >7}   {s: >7}   {s: >5}   {d: >16}   {d: >6.0} ms\n", .{
                    if (searched) "wins" else "loses",
                    if (formula) "wins" else "loses",
                    if (searched == formula) "yes" else "NO",
                    budget.nodes,
                    took,
                });
            }
        }
        try out.writeAll("  5 6 7 is eighteen stones and finishes in 24 ms. 6 7 8 is twenty-one stones and\n");
        try out.writeAll("  exhausts two hundred million positions without answering. Three more stones.\n");
        try out.writeAll("  The reason is that the search explores every ORDER of play rather than every\n");
        try out.writeAll("  position, and there are far more orders than positions - memoising by position\n");
        try out.writeAll("  would fix that and still leave a table of (a+1)(b+1)(c+1) entries, which is\n");
        try out.writeAll("  hopeless when a pile holds a billion stones. The formula is three exclusive-ors\n");
        try out.writeAll("  whatever the sizes are. That gap is what the proof buys.\n\n");
    }
    // #endregion search

    // #region misere
    {
        try out.writeAll("misere Nim: taking the last stone LOSES\n");
        try out.writeAll("            piles   normal   misere   same?\n");
        for ([_][]const u64{
            &[_]u64{1},
            &[_]u64{ 1, 1 },
            &[_]u64{ 1, 1, 1 },
            &[_]u64{ 1, 1, 1, 1 },
            &[_]u64{ 1, 1, 2 },
            &[_]u64{ 1, 2, 3 },
            &[_]u64{ 3, 5, 7 },
        }) |piles| {
            var written: usize = 0;
            try out.writeAll("  ");
            for (piles) |p| {
                try out.print("{d} ", .{p});
                written += digits(p) + 1;
            }
            while (written < 18) : (written += 1) try out.writeAll(" ");
            const a = nim.firstPlayerWins(piles);
            const b = nim.misereFirstPlayerWins(piles);
            try out.print("{s: >6}   {s: >6}   {s: >5}\n", .{
                if (a) "wins" else "loses",
                if (b) "wins" else "loses",
                if (a == b) "yes" else "no",
            });
        }
        try out.writeAll("  The two rules differ only where every pile has one stone - and there misere is\n");
        try out.writeAll("  simple parity, which is the exact opposite of the normal answer. Everywhere else\n");
        try out.writeAll("  they agree, because a player holding a pile of two or more chooses how the\n");
        try out.writeAll("  single-stone endgame will be reached.\n");
    }
    // #endregion misere
}

const Budget = struct {
    nodes: u64 = 0,
    limit: u64,
    spent: bool = false,
};

/// Is the player to move winning? By definition, not by formula: a position is winning if some move leads to a
/// losing one. The budget is the honest part - without it this does not return for any interesting input.
fn searchWins(piles: []u64, budget: *Budget) bool {
    budget.nodes += 1;
    if (budget.nodes >= budget.limit) {
        budget.spent = true;
        return false;
    }
    for (piles, 0..) |p, i| {
        var take: u64 = 1;
        while (take <= p) : (take += 1) {
            piles[i] -= take;
            const opponent_wins = searchWins(piles, budget);
            piles[i] += take;
            if (budget.spent) return false;
            if (!opponent_wins) return true;
        }
    }
    return false;
}

fn digits(x: u64) usize {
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
    _ = @import("nim.zig");
}
