//! contests: bipartite matching.

const std = @import("std");
const flow = @import("flow.zig");
const karp = @import("karp.zig");
const matching = @import("matching.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const gpa = std.heap.page_allocator;

    // #region displace
    // The smallest case where a greedy pass gets it wrong: left 0 can only take right 0, left 1 can take
    // either. A greedy pass that gives right 0 to left 1 leaves left 0 stuck.
    {
        var starts: [3]u32 = undefined;
        var rights: [3]u32 = undefined;
        @memset(&starts, 0);
        // left 0 -> {0}, left 1 -> {0, 1}
        starts[0] = 0;
        starts[1] = 1;
        starts[2] = 3;
        rights[0] = 0;
        rights[1] = 0;
        rights[2] = 1;
        const pairs = matching.Pairs{ .starts = &starts, .rights = &rights };

        var taken_by: [2]i32 = undefined;
        var tried: [2]bool = undefined;
        const total = matching.matching(pairs, 2, 2, &taken_by, &tried);

        try out.print("left 0 allows only right 0; left 1 allows right 0 or 1\n", .{});
        try out.print("  matched {d} of 2\n", .{total});
        for (taken_by, 0..) |by, r| try out.print("  right {d} <- left {d}\n", .{ r, by });
        try out.writeAll("  A greedy pass in the other order gives right 0 to left 1 and matches only 1.\n");
        try out.writeAll("  Displacing a holder who can move is what augmenting along a residual edge means.\n\n");
    }
    // #endregion displace

    // #region same
    // The direct algorithm and the flow network, on the same random bipartite graph, at a real size.
    {
        const L: u32 = 2000;
        const R: u32 = 2000;
        var rng = std.Random.DefaultPrng.init(2718);
        const r = rng.random();

        // Each left node allows about 8 random right nodes.
        const per = 8;
        const m = L * per;
        const starts = try gpa.alloc(u32, L + 1);
        defer gpa.free(starts);
        const rights = try gpa.alloc(u32, m);
        defer gpa.free(rights);
        for (0..L) |l| {
            starts[l] = @intCast(l * per);
            for (0..per) |k| rights[l * per + k] = r.uintLessThan(u32, R);
        }
        starts[L] = m;
        const pairs = matching.Pairs{ .starts = starts, .rights = rights };

        const taken_by = try gpa.alloc(i32, R);
        defer gpa.free(taken_by);
        const tried = try gpa.alloc(bool, R);
        defer gpa.free(tried);

        const started = std.Io.Clock.now(.awake, init.io);
        const direct = matching.matching(pairs, L, R, taken_by, tried);
        const direct_ms = nanos(started, init.io);

        // The same thing, built as a flow network and solved by Edmonds-Karp.
        const n = 2 + L + R;
        const edges = L + R + m;
        const to = try gpa.alloc(u32, edges * 2);
        defer gpa.free(to);
        const capacity = try gpa.alloc(i64, edges * 2);
        defer gpa.free(capacity);
        const head = try gpa.alloc(i32, n);
        defer gpa.free(head);
        const next = try gpa.alloc(i32, edges * 2);
        defer gpa.free(next);
        const came = try gpa.alloc(i32, n);
        defer gpa.free(came);
        const queue = try gpa.alloc(u32, n);
        defer gpa.free(queue);

        var net = flow.Network.init(to, capacity, head, next);
        matching.buildNetwork(&net, pairs, L, R);
        var searches: u32 = 0;
        const flow_started = std.Io.Clock.now(.awake, init.io);
        const as_flow = karp.maxFlow(net, 0, n - 1, came, queue, &searches);
        const flow_ms = nanos(flow_started, init.io);

        try out.print("{d} left, {d} right, {d} allowed pairs\n", .{ L, R, m });
        try out.print("  displacing directly       {d:8.2} ms   {d} matched\n", .{ direct_ms, direct });
        try out.print("  the same thing as a flow  {d:8.2} ms   {d} matched, {d} searches\n", .{ flow_ms, as_flow, searches });
        try out.print("  same answer: {s}, and the direct version is {d:.0}x faster\n", .{
            if (@as(i64, direct) == as_flow) "yes" else "NO",
            flow_ms / direct_ms,
        });
        try out.writeAll("  Same algorithm. The direct one leaves the source, the sink and the capacities implicit,\n");
        try out.writeAll("  so each search walks the pairs instead of a network three times the size.\n");
        try out.writeAll("  Build the network when the problem is a flow; write this when the problem is a matching.\n\n");
    }
    // #endregion same

    // #region cover
    // Koenig's theorem, on a size where the matching is easy and the cover is not obvious by eye.
    {
        const L: u32 = 400;
        const R: u32 = 400;
        var rng = std.Random.DefaultPrng.init(31);
        const r = rng.random();
        const per = 3;
        const m = L * per;

        const starts = try gpa.alloc(u32, L + 1);
        defer gpa.free(starts);
        const rights = try gpa.alloc(u32, m);
        defer gpa.free(rights);
        for (0..L) |l| {
            starts[l] = @intCast(l * per);
            for (0..per) |k| rights[l * per + k] = r.uintLessThan(u32, R);
        }
        starts[L] = m;
        const pairs = matching.Pairs{ .starts = starts, .rights = rights };

        const taken_by = try gpa.alloc(i32, R);
        defer gpa.free(taken_by);
        const tried = try gpa.alloc(bool, R);
        defer gpa.free(tried);
        const total = matching.matching(pairs, L, R, taken_by, tried);

        // Build the cover rather than assert it exists, then check it really covers every pair.
        const cover_left = try gpa.alloc(bool, L);
        defer gpa.free(cover_left);
        const cover_right = try gpa.alloc(bool, R);
        defer gpa.free(cover_right);
        const size = matching.smallestCover(pairs, L, R, taken_by, cover_left, cover_right);

        var uncovered: u32 = 0;
        for (0..L) |l| {
            for (pairs.allowed(@intCast(l))) |right| {
                if (!cover_left[l] and !cover_right[right]) uncovered += 1;
            }
        }
        var from_left: u32 = 0;
        for (cover_left) |c| {
            if (c) from_left += 1;
        }

        try out.print("{d} left, {d} right, {d} pairs\n", .{ L, R, m });
        try out.print("  largest matching           {d}\n", .{total});
        try out.print("  smallest covering set      {d}  ({d} left nodes, {d} right)\n", .{ size, from_left, size - from_left });
        try out.print("  equal: {s}, and it leaves {d} pairs uncovered\n", .{
            if (total == size) "yes" else "NO",
            uncovered,
        });
        try out.writeAll("  That is Koenig's theorem, which is max-flow min-cut with the cut read as nodes\n");
        try out.writeAll("  rather than edges - so it needs no proof of its own, and the cover is built, not assumed.\n");
    }
    // #endregion cover
}

fn nanos(started: std.Io.Timestamp, io: std.Io) f64 {
    const ended = std.Io.Clock.now(.awake, io);
    return @as(f64, @floatFromInt(started.durationTo(ended).nanoseconds)) / 1e6;
}

test {
    _ = @import("flow.zig");
    _ = @import("karp.zig");
    _ = @import("cut.zig");
    _ = @import("matching.zig");
}
