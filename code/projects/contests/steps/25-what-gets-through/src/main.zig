//! contests: what gets through a network.

const std = @import("std");
const flow = @import("flow.zig");

/// One edge of the four-node example, before it is added to a network in some order.
const Spec = struct { from: u32, to: u32, cap: i64 };

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const gpa = std.heap.page_allocator;

    // #region cancel
    // The shape that proves the residual edge is needed. Pushing 1 through the middle edge first is the
    // "wrong" choice; the second route has to cancel it to reach the true answer of 2.
    {
        const n = 4;
        const m = 5;
        var to: [m * 2]u32 = undefined;
        var capacity: [m * 2]i64 = undefined;
        var head: [n]i32 = undefined;
        var next: [m * 2]i32 = undefined;
        var seen: [n]bool = undefined;

        var net = flow.Network.init(&to, &capacity, &head, &next);
        net.add(0, 1, 1);
        net.add(0, 2, 1);
        net.add(1, 2, 1); // the middle edge
        net.add(1, 3, 1);
        net.add(2, 3, 1);

        const total = flow.maxFlow(net, 0, 3, &seen);
        try out.print("the shape that needs a residual edge: {d} gets through\n", .{total});
        try out.print("  the middle edge now carries {d}, and its residual {d}\n", .{ capacity[5], capacity[4] });
        try out.writeAll("  so the early choice was taken back, without ever being recognised as a mistake\n\n");
    }
    // #endregion cancel

    // #region scale
    // A layered network: source, three layers of `width`, sink. Every edge has capacity 1, so the answer is
    // the width - but the number of routes to try is width^3.
    {
        const width: u32 = 60;
        const n = 2 + width * 3;
        const m = width * 3 + width * width * 2;

        const to = try gpa.alloc(u32, m * 2);
        defer gpa.free(to);
        const capacity = try gpa.alloc(i64, m * 2);
        defer gpa.free(capacity);
        const head = try gpa.alloc(i32, n);
        defer gpa.free(head);
        const next = try gpa.alloc(i32, m * 2);
        defer gpa.free(next);
        const seen = try gpa.alloc(bool, n);
        defer gpa.free(seen);

        var net = flow.Network.init(to, capacity, head, next);
        const sink = n - 1;
        for (0..width) |i| {
            net.add(0, 1 + @as(u32, @intCast(i)), 1);
            net.add(1 + 2 * width + @as(u32, @intCast(i)), sink, 1);
        }
        for (0..width) |a| for (0..width) |b| {
            net.add(1 + @as(u32, @intCast(a)), 1 + width + @as(u32, @intCast(b)), 1);
            net.add(1 + width + @as(u32, @intCast(a)), 1 + 2 * width + @as(u32, @intCast(b)), 1);
        };

        const started = std.Io.Clock.now(.awake, init.io);
        const total = flow.maxFlow(net, 0, sink, seen);
        const ended = std.Io.Clock.now(.awake, init.io);
        const ms = @as(f64, @floatFromInt(started.durationTo(ended).nanoseconds)) / 1e6;

        try out.print("a layered network {d} wide, {d} nodes and {d} edges\n", .{ width, n, m });
        try out.print("  depth-first augmenting   {d:.2} ms, {d} gets through\n", .{ ms, total });
        try out.writeAll("  every edge has capacity 1, so the answer is the width: each search found a new route\n");
        try out.writeAll("  Whether that holds when the capacities are large is the next block.\n\n");
    }
    // #endregion scale

    // #region unit
    // The bound is O(E * F), where F is the flow's *value* - so the textbook warning is that capacities of a
    // billion could mean a billion searches. On the famous four-node example it does not happen: a depth-first
    // search pushes the whole bottleneck of the route it found, and that saturates the shape in a few goes.
    //
    // So rather than assert the pathology, count it. Every one of the 120 orderings of the five edges, to see
    // whether any of them makes the search take the long way.
    {
        const rounds: i64 = 2000;
        const base = [_]Spec{
            .{ .from = 0, .to = 1, .cap = rounds },
            .{ .from = 0, .to = 2, .cap = rounds },
            .{ .from = 1, .to = 2, .cap = 1 }, // the one unit in the middle
            .{ .from = 1, .to = 3, .cap = rounds },
            .{ .from = 2, .to = 3, .cap = rounds },
        };

        var order = [_]usize{ 0, 1, 2, 3, 4 };
        var worst: u32 = 0;
        var seen_flow: i64 = 0;

        // Heap's algorithm, iteratively, over the order the edges are added in.
        var counters: [5]usize = @splat(0);
        var at: usize = 0;
        worst = @max(worst, searchCount(&base, &order, &seen_flow));
        while (at < 5) {
            if (counters[at] < at) {
                const swap_with = if (at % 2 == 0) 0 else counters[at];
                std.mem.swap(usize, &order[swap_with], &order[at]);
                worst = @max(worst, searchCount(&base, &order, &seen_flow));
                counters[at] += 1;
                at = 0;
            } else {
                counters[at] = 0;
                at += 1;
            }
        }

        try out.print("the same shape with capacities of {d} instead of 1\n", .{rounds});
        try out.print("  {d} gets through, and the worst of all 120 edge orderings takes {d} searches\n", .{ seen_flow, worst });
        try out.writeAll("  not the 4000 the O(E*F) bound allows: each search pushes its route's whole bottleneck,\n");
        try out.writeAll("  so this shape saturates in a handful of goes however the edges are ordered.\n");
        try out.writeAll("  The bound is still real. What is not real is being able to look at a graph and know.\n");
        try out.writeAll("  Step 26 removes the capacities from the bound instead of reasoning about them.\n");
    }
    // #endregion unit
}

/// Run the flow to completion on one edge ordering, and report how many searches it took.
fn searchCount(base: []const Spec, order: []const usize, total_out: *i64) u32 {
    var to: [10]u32 = undefined;
    var capacity: [10]i64 = undefined;
    var head: [4]i32 = undefined;
    var next: [10]i32 = undefined;
    var seen: [4]bool = undefined;

    var net = flow.Network.init(&to, &capacity, &head, &next);
    for (order) |k| net.add(base[k].from, base[k].to, base[k].cap);

    var searches: u32 = 0;
    var total: i64 = 0;
    while (true) : (searches += 1) {
        @memset(&seen, false);
        const pushed = flow.augment(net, 0, 3, std.math.maxInt(i64), &seen);
        if (pushed == 0) break;
        total += pushed;
    }
    total_out.* = total;
    return searches;
}

test {
    _ = @import("flow.zig");
}
