//! contests: the minimum cut.

const std = @import("std");
const flow = @import("flow.zig");
const karp = @import("karp.zig");
const cut = @import("cut.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const gpa = std.heap.page_allocator;

    // #region name
    // A small network where the bottleneck is obvious, so the cut can be read and checked by eye.
    {
        const n = 6;
        const m = 8;
        var to: [m * 2]u32 = undefined;
        var capacity: [m * 2]i64 = undefined;
        var original: [m * 2]i64 = undefined;
        var head: [n]i32 = undefined;
        var next: [m * 2]i32 = undefined;
        var came: [n]i32 = undefined;
        var queue: [n]u32 = undefined;
        var near: [n]bool = undefined;

        var net = flow.Network.init(&to, &capacity, &head, &next);
        const names = [_][]const u8{ "source", "a", "b", "c", "d", "sink" };
        net.add(0, 1, 10);
        net.add(0, 2, 10);
        net.add(1, 3, 4); // the narrow pair
        net.add(2, 4, 3);
        net.add(1, 4, 2);
        net.add(3, 5, 10);
        net.add(4, 5, 10);
        net.add(2, 3, 5);
        @memcpy(original[0..net.len], capacity[0..net.len]);

        var searches: u32 = 0;
        const total = karp.maxFlow(net, 0, 5, &came, &queue, &searches);
        cut.reachable(net, 0, &near, &queue);
        const cost = cut.cutCost(net, &original, &near);

        try out.print("flow {d}, cut {d} - equal: {s}\n", .{ total, cost, if (total == cost) "yes" else "NO" });
        try out.writeAll("  near side:");
        for (near, 0..) |is_near, v| if (is_near) try out.print(" {s}", .{names[v]});
        try out.writeAll("\n  the edges to cut:");
        for (0..net.len) |e| {
            if (e % 2 == 1) continue;
            const from = net.to[e ^ 1];
            if (near[from] and !near[net.to[e]]) {
                try out.print(" {s}->{s}({d})", .{ names[from], names[net.to[e]], original[e] });
            }
        }
        try out.writeAll("\n  Cut those and nothing gets through. Nothing cheaper does.\n\n");
    }
    // #endregion name

    // #region exhaustive
    // The claim is that no split is cheaper. On a graph small enough, check every one of them.
    {
        const n = 12;
        var rng = std.Random.DefaultPrng.init(7);
        const r = rng.random();

        var cap: [n][n]i64 = undefined;
        for (&cap) |*row| @memset(row, 0);
        for (0..n) |a| for (0..n) |b| {
            if (a != b and r.uintLessThan(u8, 100) < 40) cap[a][b] = r.intRangeAtMost(i64, 1, 20);
        };

        const m = n * n;
        var to: [m * 2]u32 = undefined;
        var capacity: [m * 2]i64 = undefined;
        var original: [m * 2]i64 = undefined;
        var head: [n]i32 = undefined;
        var next: [m * 2]i32 = undefined;
        var came: [n]i32 = undefined;
        var queue: [n]u32 = undefined;
        var near: [n]bool = undefined;

        var net = flow.Network.init(&to, &capacity, &head, &next);
        var edges: u32 = 0;
        for (0..n) |a| for (0..n) |b| {
            if (cap[a][b] > 0) {
                net.add(@intCast(a), @intCast(b), cap[a][b]);
                edges += 1;
            }
        };
        @memcpy(original[0..net.len], capacity[0..net.len]);

        var searches: u32 = 0;
        const started = std.Io.Clock.now(.awake, init.io);
        const total = karp.maxFlow(net, 0, n - 1, &came, &queue, &searches);
        const flow_ms = nanos(started, init.io);

        cut.reachable(net, 0, &near, &queue);
        const cost = cut.cutCost(net, &original, &near);

        // Every split: 2^12 of them, 1024 with the source near and the sink far.
        const brute_started = std.Io.Clock.now(.awake, init.io);
        var best: i64 = std.math.maxInt(i64);
        var checked: u32 = 0;
        var mask: u32 = 0;
        while (mask < (@as(u32, 1) << n)) : (mask += 1) {
            if (mask & 1 == 0) continue;
            if (mask & (@as(u32, 1) << (n - 1)) != 0) continue;
            checked += 1;
            var sum: i64 = 0;
            for (0..n) |a| for (0..n) |b| {
                const a_near = mask & (@as(u32, 1) << @intCast(a)) != 0;
                const b_near = mask & (@as(u32, 1) << @intCast(b)) != 0;
                if (a_near and !b_near) sum += cap[a][b];
            };
            best = @min(best, sum);
        }
        const brute_ms = nanos(brute_started, init.io);

        try out.print("{d} nodes, {d} edges, capacities 1 to 20\n", .{ n, edges });
        try out.print("  one flow then one search    {d:9.3} ms   cut {d}\n", .{ flow_ms, cost });
        try out.print("  every one of {d} splits    {d:9.3} ms   cut {d}\n", .{ checked, brute_ms, best });
        try out.print("  same answer: {s}, and the flow is {d:.0}x faster at 12 nodes\n", .{
            if (best == cost and cost == total) "yes" else "NO",
            brute_ms / flow_ms,
        });
        try out.writeAll("  At 60 nodes there are 2^58 splits and the brute force is finished by no one.\n");
        try out.writeAll("  The flow does not care: it never enumerates a split, it reads one off.\n\n");
    }
    // #endregion exhaustive

    // #region scale
    // And at a size where only one of the two can be run at all.
    {
        const n: u32 = 3000;
        const m = n * 8;
        const to = try gpa.alloc(u32, m * 2);
        defer gpa.free(to);
        const capacity = try gpa.alloc(i64, m * 2);
        defer gpa.free(capacity);
        const original = try gpa.alloc(i64, m * 2);
        defer gpa.free(original);
        const head = try gpa.alloc(i32, n);
        defer gpa.free(head);
        const next = try gpa.alloc(i32, m * 2);
        defer gpa.free(next);
        const came = try gpa.alloc(i32, n);
        defer gpa.free(came);
        const queue = try gpa.alloc(u32, n);
        defer gpa.free(queue);
        const near = try gpa.alloc(bool, n);
        defer gpa.free(near);

        var rng = std.Random.DefaultPrng.init(555);
        const r = rng.random();
        var net = flow.Network.init(to, capacity, head, next);
        // A wide fan out of the source and into the sink, so the bottleneck is somewhere in the middle
        // rather than being the source's own handful of edges.
        const fan = 300;
        for (0..fan) |i| {
            net.add(0, 1 + @as(u32, @intCast(i)), 1_000_000);
            net.add(n - 1 - fan + @as(u32, @intCast(i)), n - 1, 1_000_000);
        }
        for (0..m - fan * 2) |_| {
            net.add(
                1 + r.uintLessThan(u32, n - 2),
                1 + r.uintLessThan(u32, n - 2),
                r.intRangeAtMost(i64, 1, 100),
            );
        }
        @memcpy(original[0..net.len], capacity[0..net.len]);

        var searches: u32 = 0;
        const started = std.Io.Clock.now(.awake, init.io);
        const total = karp.maxFlow(net, 0, n - 1, came, queue, &searches);
        const flow_ms = nanos(started, init.io);
        cut.reachable(net, 0, near, queue);
        const cost = cut.cutCost(net, original, near);

        var side: u32 = 0;
        for (near) |is_near| {
            if (is_near) side += 1;
        }

        try out.print("{d} nodes, {d} edges\n", .{ n, m });
        try out.print("  flow {d} in {d:.2} ms, {d} searches\n", .{ total, flow_ms, searches });
        try out.print("  cut {d}, splitting the nodes {d} against {d}\n", .{ cost, side, n - side });
        try out.print("  flow equals cut: {s}\n", .{if (total == cost) "yes" else "NO"});
        try out.writeAll("  Enumerating splits here would mean 2^2998 of them.\n");
    }
    // #endregion scale
}

fn nanos(started: std.Io.Timestamp, io: std.Io) f64 {
    const ended = std.Io.Clock.now(.awake, io);
    return @as(f64, @floatFromInt(started.durationTo(ended).nanoseconds)) / 1e6;
}

test {
    _ = @import("flow.zig");
    _ = @import("karp.zig");
    _ = @import("cut.zig");
}
