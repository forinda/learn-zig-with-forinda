//! contests: the longest increasing subsequence.

const std = @import("std");
const lis = @import("lis.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const gpa = std.heap.page_allocator;
    var rng = std.Random.DefaultPrng.init(2468);
    const r = rng.random();

    // #region both
    // The recurrence and the faster algorithm, on the same lists, at growing sizes.
    {
        try out.writeAll("the same answer, two ways\n");
        try out.writeAll("      n     O(n^2)      O(n log n)     ratio   answer\n");
        for ([_]usize{ 1000, 4000, 16_000, 64_000 }) |n| {
            const a = try gpa.alloc(i64, n);
            defer gpa.free(a);
            for (a) |*x| x.* = r.intRangeAtMost(i64, 0, 1_000_000);

            const longest = try gpa.alloc(u32, n);
            defer gpa.free(longest);
            const tails = try gpa.alloc(i64, n);
            defer gpa.free(tails);

            const slow_started = std.Io.Clock.now(.awake, init.io);
            const by_table = lis.quadratic(a, longest);
            const slow_ms = nanos(slow_started, init.io);

            const fast_started = std.Io.Clock.now(.awake, init.io);
            const by_tails = lis.fast(a, tails);
            const fast_ms = nanos(fast_started, init.io);

            std.debug.assert(by_table == by_tails);
            try out.print("  {d: >5}   {d: >8.2} ms   {d: >8.3} ms   {d: >7.0}x   {d: >6}\n", .{
                n, slow_ms, fast_ms, slow_ms / fast_ms, by_table,
            });
        }
        try out.writeAll("  Four times the input is sixteen times the quadratic work and about four times\n");
        try out.writeAll("  the other, so the ratio roughly quadruples down the column.\n\n");
    }
    // #endregion both

    // #region nottable
    // The thing worth seeing: `tails` is not the recurrence's table. Print it alongside.
    {
        const a = [_]i64{ 3, 1, 4, 1, 5, 9, 2, 6 };
        var longest: [8]u32 = undefined;
        var tails: [8]i64 = undefined;
        const len = lis.quadratic(&a, &longest);
        _ = lis.fast(&a, &tails);

        try out.writeAll("on 3 1 4 1 5 9 2 6, the two things each algorithm keeps\n");
        try out.writeAll("  list:                 ");
        for (a) |x| try out.print("{d: >3}", .{@as(u64, @intCast(x))});
        try out.writeAll("\n  longest ending here:  ");
        for (longest) |x| try out.print("{d: >3}", .{x});
        try out.writeAll("\n  smallest tails:       ");
        for (tails[0..len]) |x| try out.print("{d: >3}", .{@as(u64, @intCast(x))});
        try out.print("\n  answer {d} either way\n", .{len});
        try out.writeAll("  The second row is the recurrence's answers. The third is not a row of anything:\n");
        try out.writeAll("  its entries come from different places in the list and it is not a subsequence.\n");
        try out.writeAll("  Only its length means something, which is why recovering the picks needs more.\n\n");
    }
    // #endregion nottable

    // #region recovered
    // Recovering the subsequence itself, and checking it rather than trusting it.
    {
        const n = 200_000;
        const a = try gpa.alloc(i64, n);
        defer gpa.free(a);
        for (a) |*x| x.* = r.intRangeAtMost(i64, 0, 1_000_000_000);

        const tails = try gpa.alloc(i64, n);
        defer gpa.free(tails);
        const at_length = try gpa.alloc(usize, n);
        defer gpa.free(at_length);
        const came = try gpa.alloc(usize, n);
        defer gpa.free(came);
        const picks = try gpa.alloc(usize, n);
        defer gpa.free(picks);

        const started = std.Io.Clock.now(.awake, init.io);
        const len = lis.recover(a, tails, at_length, came, picks);
        const took = nanos(started, init.io);

        var in_order = true;
        var increasing = true;
        if (len > 0) for (1..len) |k| {
            if (picks[k - 1] >= picks[k]) in_order = false;
            if (a[picks[k - 1]] >= a[picks[k]]) increasing = false;
        };

        try out.print("{d} numbers: longest increasing run is {d}, found in {d:.1} ms\n", .{ n, len, took });
        try out.print("  the picks are in order: {s}, and increasing: {s}\n", .{
            if (in_order) "yes" else "NO",
            if (increasing) "yes" else "NO",
        });
        try out.writeAll("  Both checked rather than assumed: a length that matches proves neither.\n");
        try out.writeAll("  The quadratic version would need 4*10^10 comparisons for the same answer.\n");
    }
    // #endregion recovered
}

fn nanos(started: std.Io.Timestamp, io: std.Io) f64 {
    const ended = std.Io.Clock.now(.awake, io);
    return @as(f64, @floatFromInt(started.durationTo(ended).nanoseconds)) / 1e6;
}

test {
    _ = @import("lis.zig");
}
