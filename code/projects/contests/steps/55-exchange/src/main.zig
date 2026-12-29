//! contests: the exchange argument.

const std = @import("std");
const exchange = @import("exchange.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const gpa = std.heap.page_allocator;

    // #region worked
    {
        var jobs = [_]exchange.Job{
            .{ .length = 3, .weight = 1 },
            .{ .length = 1, .weight = 2 },
            .{ .length = 4, .weight = 6 },
            .{ .length = 2, .weight = 1 },
        };

        try out.writeAll("four jobs, scheduled three ways\n");
        try out.writeAll("                    order   total weighted completion time\n");

        var by_length = jobs;
        std.mem.sort(exchange.Job, &by_length, {}, struct {
            fn f(_: void, a: exchange.Job, b: exchange.Job) bool {
                return a.length < b.length;
            }
        }.f);
        try printSchedule(out, "shortest first", &by_length);

        var by_weight = jobs;
        std.mem.sort(exchange.Job, &by_weight, {}, struct {
            fn f(_: void, a: exchange.Job, b: exchange.Job) bool {
                return a.weight > b.weight;
            }
        }.f);
        try printSchedule(out, "heaviest first", &by_weight);

        exchange.order(&jobs);
        try printSchedule(out, "by length/weight", &jobs);

        try out.writeAll("  The third order comes from the swap: putting a before b is at least as good\n");
        try out.writeAll("  exactly when a.length * b.weight <= b.length * a.weight. That comparison IS the\n");
        try out.writeAll("  sort order, read off the algebra rather than guessed and tested.\n\n");
    }
    // #endregion worked

    // #region wrong
    // How often the two plausible orderings are wrong.
    {
        const rounds: usize = 200_000;
        var length_worse: usize = 0;
        var weight_worse: usize = 0;
        var length_total: f64 = 0;
        var weight_total: f64 = 0;
        var length_worst: f64 = 0;
        var weight_worst: f64 = 0;

        var rng = std.Random.DefaultPrng.init(4040);
        const r = rng.random();
        for (0..rounds) |_| {
            var jobs: [6]exchange.Job = undefined;
            for (&jobs) |*j| j.* = .{
                .length = r.intRangeAtMost(u64, 1, 20),
                .weight = r.intRangeAtMost(u64, 1, 20),
            };

            var good = jobs;
            exchange.order(&good);
            const best = exchange.totalCost(&good);

            var by_length = jobs;
            std.mem.sort(exchange.Job, &by_length, {}, struct {
                fn f(_: void, a: exchange.Job, b: exchange.Job) bool {
                    return a.length < b.length;
                }
            }.f);
            const lc = exchange.totalCost(&by_length);
            if (lc > best) {
                length_worse += 1;
                const over = 100 * (@as(f64, @floatFromInt(lc)) / @as(f64, @floatFromInt(best)) - 1);
                length_total += over;
                length_worst = @max(length_worst, over);
            }

            var by_weight = jobs;
            std.mem.sort(exchange.Job, &by_weight, {}, struct {
                fn f(_: void, a: exchange.Job, b: exchange.Job) bool {
                    return a.weight > b.weight;
                }
            }.f);
            const wc = exchange.totalCost(&by_weight);
            if (wc > best) {
                weight_worse += 1;
                const over = 100 * (@as(f64, @floatFromInt(wc)) / @as(f64, @floatFromInt(best)) - 1);
                weight_total += over;
                weight_worst = @max(weight_worst, over);
            }
        }

        try out.print("the two plausible orderings, over {d} random sets of 6 jobs\n", .{rounds});
        try out.writeAll("            ordering     worse than optimal   average overspend   worst\n");
        try out.print("      shortest first   {d: >17.1}%   {d: >17.1}%   {d: >5.1}%\n", .{
            100 * @as(f64, @floatFromInt(length_worse)) / @as(f64, @floatFromInt(rounds)),
            length_total / @as(f64, @floatFromInt(length_worse)),
            length_worst,
        });
        try out.print("      heaviest first   {d: >17.1}%   {d: >17.1}%   {d: >5.1}%\n", .{
            100 * @as(f64, @floatFromInt(weight_worse)) / @as(f64, @floatFromInt(rounds)),
            weight_total / @as(f64, @floatFromInt(weight_worse)),
            weight_worst,
        });
        try out.writeAll("  Neither is a near miss. Both are wrong most of the time and by a wide margin,\n");
        try out.writeAll("  which is the comfortable case - you would notice. Stage 6 measured the dangerous\n");
        try out.writeAll("  kind: a greedy idea wrong on 17.5% of inputs and only 3% off, which passes your\n");
        try out.writeAll("  own tests and fails the judge's.\n\n");
    }
    // #endregion wrong

    // #region size
    // What greedy buys: it is a sort, so it scales where searching cannot.
    {
        try out.writeAll("scheduling by the exchange order\n");
        try out.writeAll("          jobs        time                        total cost\n");
        for ([_]usize{ 100_000, 1_000_000, 10_000_000 }) |n| {
            const jobs = try gpa.alloc(exchange.Job, n);
            defer gpa.free(jobs);
            var rng = std.Random.DefaultPrng.init(5050);
            const r = rng.random();
            for (jobs) |*j| j.* = .{
                .length = r.intRangeAtMost(u64, 1, 1000),
                .weight = r.intRangeAtMost(u64, 1, 1000),
            };

            const started = std.Io.Clock.now(.awake, init.io);
            exchange.order(jobs);
            const cost = exchange.totalCost(jobs);
            const took = nanos(started, init.io);

            try out.print("  {d: >12}   {d: >7.0} ms   {d: >31}\n", .{ n, took, cost });
        }
        try out.writeAll("  Ten million jobs in a few seconds, because the whole algorithm is one sort.\n");
        try out.writeAll("  Searching permutations would be 10000000! orderings. That gap is why it is worth\n");
        try out.writeAll("  proving a greedy choice correct rather than settling for a table - but the proof\n");
        try out.writeAll("  has to come first, because an unproven greedy algorithm is just a guess that runs\n");
        try out.writeAll("  quickly.\n");
    }
    // #endregion size
}

fn printSchedule(out: anytype, name: []const u8, jobs: []const exchange.Job) !void {
    try out.print("  {s: >23}   ", .{name});
    for (jobs) |j| try out.print("({d},{d}) ", .{ j.length, j.weight });
    try out.print("  cost {d}\n", .{exchange.totalCost(jobs)});
}

fn nanos(started: std.Io.Timestamp, io: std.Io) f64 {
    const ended = std.Io.Clock.now(.awake, io);
    return @as(f64, @floatFromInt(started.durationTo(ended).nanoseconds)) / 1e6;
}

test {
    _ = @import("exchange.zig");
}
