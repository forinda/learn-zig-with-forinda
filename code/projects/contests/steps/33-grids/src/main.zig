//! contests: grids, and what a table costs.

const std = @import("std");
const grid = @import("grid.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const gpa = std.heap.page_allocator;

    // #region memory
    // One row against the whole table, at sizes where the difference stops being academic.
    {
        try out.writeAll("what a grid table costs, one row against all of it\n");
        try out.writeAll("     rows     cols          cells    whole table    one row\n");
        for ([_][2]usize{ .{ 1000, 1000 }, .{ 10_000, 10_000 }, .{ 100_000, 100_000 } }) |spec| {
            const rows = spec[0];
            const cols = spec[1];
            const cells = rows * cols;
            const whole = cells * @sizeOf(u64);
            const one = cols * @sizeOf(u64);
            try out.print("  {d: >7}   {d: >6}   {d: >12}   {d: >8} MB   {d: >4} KB\n", .{
                rows, cols, cells, whole / (1 << 20), one / 1024,
            });
        }
        try out.writeAll("  The time is the same either way: every cell is still visited once.\n");
        try out.writeAll("  What one row saves is the memory limit, which is the one that fails first -\n");
        try out.writeAll("  and it fails at the second line, not the third: 762 MB is already past most.\n\n");
    }
    // #endregion memory

    // #region big
    // A grid big enough that the whole table would not fit, filled with one row.
    {
        const rows: usize = 20_000;
        const cols: usize = 20_000;
        const blocked = try gpa.alloc(bool, rows * cols);
        defer gpa.free(blocked);
        var rng = std.Random.DefaultPrng.init(31415);
        const r = rng.random();
        for (blocked) |*b| b.* = r.uintLessThan(u8, 100) < 20;
        blocked[0] = false;
        blocked[rows * cols - 1] = false;

        const row = try gpa.alloc(u64, cols);
        defer gpa.free(row);

        const started = std.Io.Clock.now(.awake, init.io);
        const routes = grid.countRoutes(rows, cols, blocked, row);
        const took = nanos(started, init.io);

        try out.print("{d}x{d} with a fifth of the cells blocked: {d} cells\n", .{ rows, cols, rows * cols });
        try out.print("  filled in {d:.0} ms, using {d} KB of row\n", .{ took, cols * @sizeOf(u64) / 1024 });
        try out.print("  routes mod 2^64: {d}\n", .{routes});
        try out.print("  the whole table would have been {d} GB\n", .{rows * cols * @sizeOf(u64) / (1 << 30)});
        try out.writeAll("  The count overflows long before the grid does, which is why these problems\n");
        try out.writeAll("  are nearly always stated modulo something - see stage 7.\n\n");
    }
    // #endregion big

    // #region operator
    // The same recurrence with min instead of plus, on the same grid shape.
    {
        const rows: usize = 4000;
        const cols: usize = 4000;
        const cost = try gpa.alloc(u64, rows * cols);
        defer gpa.free(cost);
        var rng = std.Random.DefaultPrng.init(2718);
        const r = rng.random();
        for (cost) |*x| x.* = r.intRangeAtMost(u64, 1, 9);

        const row = try gpa.alloc(u64, cols);
        defer gpa.free(row);
        const started = std.Io.Clock.now(.awake, init.io);
        const cheapest = grid.cheapestRoute(rows, cols, cost, row);
        const took = nanos(started, init.io);

        const steps = rows + cols - 1;
        try out.print("{d}x{d}, costs 1 to 9: cheapest route {d} over {d} cells\n", .{ rows, cols, cheapest, steps });
        try out.print("  filled in {d:.0} ms, average cost per cell {d:.2}\n", .{
            took,
            @as(f64, @floatFromInt(cheapest)) / @as(f64, @floatFromInt(steps)),
        });
        try out.writeAll("  Costs run 1 to 9, averaging 5, and the route averages well under that:\n");
        try out.writeAll("  with two choices at every cell there is a lot of room to avoid the 9s.\n");
        try out.writeAll("  Same loop as the counting version, with min where the + was.\n");
    }
    // #endregion operator
}

fn nanos(started: std.Io.Timestamp, io: std.Io) f64 {
    const ended = std.Io.Clock.now(.awake, io);
    return @as(f64, @floatFromInt(started.durationTo(ended).nanoseconds)) / 1e6;
}

test {
    _ = @import("grid.zig");
}
