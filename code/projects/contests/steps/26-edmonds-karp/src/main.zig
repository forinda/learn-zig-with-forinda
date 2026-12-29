//! contests: Edmonds-Karp, the shortest augmenting path.

const std = @import("std");
const flow = @import("flow.zig");
const karp = @import("karp.zig");

/// One random edge, before it is added to a network.
const Spec = struct { from: u32, to: u32, cap: i64 };

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const gpa = std.heap.page_allocator;

    // #region against
    // The layered network from step 25, scaled up: source, three layers of `width`, sink, every edge capacity 1.
    // Depth-first and breadth-first both answer `width`, and the comparison is what each pays to get there.
    {
        const width: u32 = 220;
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
        const came = try gpa.alloc(i32, n);
        defer gpa.free(came);
        const queue = try gpa.alloc(u32, n);
        defer gpa.free(queue);

        const sink = n - 1;
        try out.print("a layered network {d} wide: {d} nodes, {d} edges, every capacity 1\n", .{ width, n, m });

        var depth_ms: f64 = 0;
        var depth_total: i64 = 0;
        {
            var net = flow.Network.init(to, capacity, head, next);
            buildLayered(&net, width, sink);
            const started = std.Io.Clock.now(.awake, init.io);
            depth_total = flow.maxFlow(net, 0, sink, seen);
            depth_ms = ms(started, init.io);
        }

        var karp_ms: f64 = 0;
        var karp_total: i64 = 0;
        var searches: u32 = 0;
        {
            var net = flow.Network.init(to, capacity, head, next);
            buildLayered(&net, width, sink);
            const started = std.Io.Clock.now(.awake, init.io);
            karp_total = karp.maxFlow(net, 0, sink, came, queue, &searches);
            karp_ms = ms(started, init.io);
        }

        try out.print("  depth-first augmenting   {d:9.2} ms   {d} through\n", .{ depth_ms, depth_total });
        try out.print("  shortest augmenting      {d:9.2} ms   {d} through, in {d} searches\n", .{ karp_ms, karp_total, searches });
        try out.print("  same answer: {s}, and the queue is {d:.1}x the time of the stack\n", .{
            if (depth_total == karp_total) "yes" else "NO",
            karp_ms / depth_ms,
        });
        try out.writeAll("  Both make one search per unit of flow, so the queue is not buying fewer searches here.\n");
        try out.writeAll("  It is paying for them: a breadth-first search scans the whole frontier before it reaches\n");
        try out.writeAll("  the sink, while a depth-first search dives straight through the layers. What the queue\n");
        try out.writeAll("  buys on this graph is the bound, and the bound is not what makes it finish sooner.\n\n");
    }
    // #endregion against

    // #region capacity
    // The bound's real difference. Scale the capacities, not the graph, and watch the search counts.
    {
        try out.writeAll("the same five-edge graph at three capacities, counting searches\n");
        try out.writeAll("  capacity    depth-first    shortest\n");
        for ([_]i64{ 100, 10_000, 1_000_000 }) |cap| {
            var to: [10]u32 = undefined;
            var capacity: [10]i64 = undefined;
            var head: [4]i32 = undefined;
            var next: [10]i32 = undefined;
            var came: [4]i32 = undefined;
            var queue: [4]u32 = undefined;
            var seen: [4]bool = undefined;

            var a = flow.Network.init(&to, &capacity, &head, &next);
            buildFive(&a, cap);
            var depth: u32 = 0;
            while (true) : (depth += 1) {
                @memset(&seen, false);
                if (flow.augment(a, 0, 3, std.math.maxInt(i64), &seen) == 0) break;
            }

            var b = flow.Network.init(&to, &capacity, &head, &next);
            buildFive(&b, cap);
            var shortest: u32 = 0;
            _ = karp.maxFlow(b, 0, 3, &came, &queue, &shortest);

            try out.print("  {d: >9}    {d: >11}    {d: >8}\n", .{ @as(u64, @intCast(cap)), depth, shortest });
        }
        try out.writeAll("  Neither grows. The bound allows it; this graph does not produce it.\n");
        try out.writeAll("  The difference is that O(V*E^2) promises that for every graph, and O(E*F) promises it\n");
        try out.writeAll("  for the ones that happen to behave - which you cannot tell by looking.\n");
    }
    // #endregion capacity

    // #region random
    // And on graphs nobody designed: random, dense, with mixed capacities. Both are run on the same graph.
    {
        const n: u32 = 400;
        const m = n * 12;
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
        const came = try gpa.alloc(i32, n);
        defer gpa.free(came);
        const queue = try gpa.alloc(u32, n);
        defer gpa.free(queue);

        var rng = std.Random.DefaultPrng.init(90210);
        const r = rng.random();
        const edges = try gpa.alloc(Spec, m);
        defer gpa.free(edges);
        for (edges) |*e| e.* = .{
            .from = r.uintLessThan(u32, n - 1),
            .to = 1 + r.uintLessThan(u32, n - 1),
            .cap = r.intRangeAtMost(i64, 1, 1000),
        };

        var depth_total: i64 = 0;
        var depth_ms: f64 = 0;
        var depth_searches: u32 = 0;
        {
            var net = flow.Network.init(to, capacity, head, next);
            for (edges) |e| net.add(e.from, e.to, e.cap);
            const started = std.Io.Clock.now(.awake, init.io);
            while (true) : (depth_searches += 1) {
                @memset(seen, false);
                const pushed = flow.augment(net, 0, n - 1, std.math.maxInt(i64), seen);
                if (pushed == 0) break;
                depth_total += pushed;
            }
            depth_ms = ms(started, init.io);
        }

        var karp_total: i64 = 0;
        var karp_ms: f64 = 0;
        var karp_searches: u32 = 0;
        {
            var net = flow.Network.init(to, capacity, head, next);
            for (edges) |e| net.add(e.from, e.to, e.cap);
            const started = std.Io.Clock.now(.awake, init.io);
            karp_total = karp.maxFlow(net, 0, n - 1, came, queue, &karp_searches);
            karp_ms = ms(started, init.io);
        }

        try out.print("\n{d} nodes, {d} edges, capacities 1 to 1000\n", .{ n, m });
        try out.print("  depth-first augmenting   {d:8.2} ms   {d: >6} through, {d} searches\n", .{ depth_ms, @as(u64, @intCast(depth_total)), depth_searches });
        try out.print("  shortest augmenting      {d:8.2} ms   {d: >6} through, {d} searches\n", .{ karp_ms, @as(u64, @intCast(karp_total)), karp_searches });
        try out.print("  same answer: {s}, and the queue is {d:.0}x faster, on {d:.0}x fewer searches\n", .{
            if (depth_total == karp_total) "yes" else "NO",
            depth_ms / karp_ms,
            @as(f64, @floatFromInt(depth_searches)) / @as(f64, @floatFromInt(karp_searches)),
        });
        try out.writeAll("  Here the route choice is the whole difference. A stack takes whatever long way it finds\n");
        try out.writeAll("  first and carries that route's bottleneck, which on mixed capacities is usually small.\n");
    }
    // #endregion random
}

fn ms(started: std.Io.Timestamp, io: std.Io) f64 {
    const ended = std.Io.Clock.now(.awake, io);
    return @as(f64, @floatFromInt(started.durationTo(ended).nanoseconds)) / 1e6;
}

/// Source, three layers of `width`, sink; every edge capacity 1.
fn buildLayered(net: *flow.Network, width: u32, sink: u32) void {
    for (0..width) |i| {
        net.add(0, 1 + @as(u32, @intCast(i)), 1);
        net.add(1 + 2 * width + @as(u32, @intCast(i)), sink, 1);
    }
    for (0..width) |a| for (0..width) |b| {
        net.add(1 + @as(u32, @intCast(a)), 1 + width + @as(u32, @intCast(b)), 1);
        net.add(1 + width + @as(u32, @intCast(a)), 1 + 2 * width + @as(u32, @intCast(b)), 1);
    };
}

/// The four-node example from step 25, with one unit in the middle.
fn buildFive(net: *flow.Network, cap: i64) void {
    net.add(0, 1, cap);
    net.add(0, 2, cap);
    net.add(1, 2, 1);
    net.add(1, 3, cap);
    net.add(2, 3, cap);
}

test {
    _ = @import("flow.zig");
    _ = @import("karp.zig");
}
