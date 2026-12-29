//! contests: a recurrence first, a loop second.

const std = @import("std");
const knapsack = @import("knapsack.zig");
const Item = knapsack.Item;

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const gpa = std.heap.page_allocator;
    var rng = std.Random.DefaultPrng.init(12345);
    const r = rng.random();

    // #region repeats
    // The recurrence and the loop, on a size where both can be run. The point is not that the loop wins -
    // it is how much of the recursion's work was the same question asked again.
    {
        try out.writeAll("the same recurrence, run two ways\n");
        try out.writeAll("  items   room      recursion         loop     distinct questions\n");
        for ([_]usize{ 10, 16, 20, 24, 28 }) |n| {
            const items = try gpa.alloc(Item, n);
            defer gpa.free(items);
            for (items) |*item| item.* = .{
                .weight = r.intRangeAtMost(u32, 1, 20),
                .value = r.intRangeAtMost(u64, 1, 1000),
            };
            const room: u32 = 60;

            const slow_started = std.Io.Clock.now(.awake, init.io);
            const by_recursion = knapsack.slow(items, 0, room);
            const slow_ms = nanos(slow_started, init.io);

            const row = try gpa.alloc(u64, room + 1);
            defer gpa.free(row);
            const loop_started = std.Io.Clock.now(.awake, init.io);
            const by_loop = knapsack.best(items, room, row);
            const loop_ms = nanos(loop_started, init.io);

            std.debug.assert(by_recursion == by_loop);
            try out.print("  {d: >5}   {d: >4}   {d: >10.3} ms   {d: >7.4} ms   {d: >9}\n", .{
                n, room, slow_ms, loop_ms, n * (room + 1),
            });
        }
        try out.writeAll("  The recursion doubles with each item. The loop grows by one row of 61 cells.\n");
        try out.writeAll("  Same recurrence, same answers - the only difference is not asking twice.\n\n");
    }
    // #endregion repeats

    // #region cost
    // The third competency of this stage: say what a table costs before filling it.
    {
        try out.writeAll("what a table costs, before filling it\n");
        try out.writeAll("  items     room        cells      memory        time\n");
        for ([_][2]u32{ .{ 100, 1000 }, .{ 1000, 1000 }, .{ 1000, 100_000 }, .{ 100_000, 100_000 } }) |spec| {
            const n = spec[0];
            const room = spec[1];
            const cells = @as(u64, n) * (@as(u64, room) + 1);
            const row_bytes = (@as(u64, room) + 1) * @sizeOf(u64);
            try out.print("  {d: >7}   {d: >6}   {d: >10}   {d: >7} KB   {s}\n", .{
                n, room, cells, row_bytes / 1024,
                if (cells < 200_000_000) "fine" else "too slow",
            });
        }
        try out.writeAll("  The memory column is one row, not the table: the loop never keeps the old rows,\n");
        try out.writeAll("  because each item only reads the row as it was before it.\n");
        try out.writeAll("  The last line is the one to notice. n*room is 10^10 cells: no amount of\n");
        try out.writeAll("  tidy code fixes that, and a problem stating those limits wants a different idea.\n\n");
    }
    // #endregion cost

    // #region measure
    // And the loop at a size the recursion could not reach.
    {
        const n: u32 = 100_000;
        const room: u32 = 10_000;
        const items = try gpa.alloc(Item, n);
        defer gpa.free(items);
        for (items) |*item| item.* = .{
            .weight = r.intRangeAtMost(u32, 1, 100),
            .value = r.intRangeAtMost(u64, 1, 1000),
        };
        const row = try gpa.alloc(u64, room + 1);
        defer gpa.free(row);

        const started = std.Io.Clock.now(.awake, init.io);
        const answer = knapsack.best(items, room, row);
        const took = nanos(started, init.io);

        try out.print("{d} items, room {d}: {d} cells\n", .{ n, room, @as(u64, n) * (room + 1) });
        try out.print("  filled in {d:.0} ms, best value {d}\n", .{ took, answer });
        try out.print("  {d:.0} million cells a second, on {d} KB of row\n", .{
            @as(f64, @floatFromInt(@as(u64, n) * (room + 1))) / took / 1000.0,
            (room + 1) * @sizeOf(u64) / 1024,
        });
        try out.writeAll("  The same recursion would need about 2^100000 calls.\n");
    }
    // #endregion measure
}

fn nanos(started: std.Io.Timestamp, io: std.Io) f64 {
    const ended = std.Io.Clock.now(.awake, io);
    return @as(f64, @floatFromInt(started.durationTo(ended).nanoseconds)) / 1e6;
}

test {
    _ = @import("knapsack.zig");
}
