//! contests: modelling a problem as a flow.

const std = @import("std");
const flow = @import("flow.zig");
const karp = @import("karp.zig");
const cut = @import("cut.zig");
const model = @import("model.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    // #region nodes
    // A junction that passes 2, on a graph with three routes through it. Twice: once with the limit on the
    // node, once without, so the difference the split makes is the difference in the two answers.
    {
        const n = 4;
        var to: [16 * 2]u32 = undefined;
        var capacity: [16 * 2]i64 = undefined;
        var head: [n * 2]i32 = undefined;
        var next: [16 * 2]i32 = undefined;
        var came: [n * 2]i32 = undefined;
        var queue: [n * 2]u32 = undefined;

        var split = flow.Network.init(&to, &capacity, &head, &next);
        model.splitNode(&split, 0, n, 100);
        model.splitNode(&split, 1, n, 2); // the junction's own limit
        model.splitNode(&split, 2, n, 100);
        model.splitNode(&split, 3, n, 100);
        model.splitEdge(&split, 0, 1, n, 10);
        model.splitEdge(&split, 1, 2, n, 10);
        model.splitEdge(&split, 2, 3, n, 10);
        model.splitEdge(&split, 1, 3, n, 10);
        var searches: u32 = 0;
        const with_limit = karp.maxFlow(split, 0, 3 + n, &came, &queue, &searches);

        var to2: [8]u32 = undefined;
        var cap2: [8]i64 = undefined;
        var head2: [n]i32 = undefined;
        var next2: [8]i32 = undefined;
        var came2: [n]i32 = undefined;
        var queue2: [n]u32 = undefined;
        var plain = flow.Network.init(&to2, &cap2, &head2, &next2);
        plain.add(0, 1, 10);
        plain.add(1, 2, 10);
        plain.add(2, 3, 10);
        plain.add(1, 3, 10);
        const without = karp.maxFlow(plain, 0, 3, &came2, &queue2, &searches);

        try out.writeAll("a junction that can pass only 2, on a graph whose edges all carry 10\n");
        try out.print("  with the node split in two   {d} gets through\n", .{with_limit});
        try out.print("  with the node left alone     {d} gets through\n", .{without});
        try out.writeAll("  A flow network limits edges. Splitting a node into in and out, joined by one edge\n");
        try out.writeAll("  of that capacity, is how a limit on a node becomes a limit on an edge.\n\n");
    }
    // #endregion nodes

    // #region supply
    // Three warehouses, two shops. Whether the demands can be met is a flow, and the min cut says why not.
    {
        const n = 7; // 0 super source, 1..3 warehouses, 4..5 shops, 6 super sink
        var to: [20]u32 = undefined;
        var capacity: [20]i64 = undefined;
        var original: [20]i64 = undefined;
        var head: [n]i32 = undefined;
        var next: [20]i32 = undefined;
        var came: [n]i32 = undefined;
        var queue: [n]u32 = undefined;
        var near: [n]bool = undefined;

        var net = flow.Network.init(&to, &capacity, &head, &next);
        model.addSupply(&net, 0, 1, 4);
        model.addSupply(&net, 0, 2, 4);
        model.addSupply(&net, 0, 3, 4);
        net.add(1, 4, 10); // warehouse 1 reaches shop 4 only
        net.add(2, 5, 10);
        net.add(3, 5, 10);
        model.addDemand(&net, 4, 6, 6);
        model.addDemand(&net, 5, 6, 5);
        @memcpy(original[0..net.len], capacity[0..net.len]);

        var searches: u32 = 0;
        const total = karp.maxFlow(net, 0, 6, &came, &queue, &searches);
        const demand: i64 = 11;

        try out.writeAll("three warehouses supplying 4 each, two shops demanding 6 and 5\n");
        try out.print("  delivered {d} of {d}\n", .{ total, demand });
        try out.print("  every demand met: {s}\n", .{if (model.allDemandsMet(net, 6)) "yes" else "no"});

        cut.reachable(net, 0, &near, &queue);
        try out.writeAll("  the bottleneck, read off the cut:");
        const names = [_][]const u8{ "super source", "warehouse 1", "warehouse 2", "warehouse 3", "shop 4", "shop 5", "super sink" };
        for (0..net.len) |e| {
            if (e % 2 == 1) continue;
            const from = net.to[e ^ 1];
            if (near[from] and !near[net.to[e]]) try out.print(" {s}->{s}({d})", .{ names[from], names[net.to[e]], original[e] });
        }
        try out.writeAll("\n  Shop 4 wants 6 and only warehouse 1 reaches it, so 4 is all it can get.\n");
        try out.writeAll("  The cut is not just a number here: it is the explanation.\n\n");
    }
    // #endregion supply

    // #region recognise
    try out.writeAll("the four moves, and the constraint each one turns into a capacity\n");
    try out.writeAll("  a limit on a node          split it in two, joined by an edge of that limit\n");
    try out.writeAll("  several sources or sinks   a super source and a super sink, one edge each\n");
    try out.writeAll("  at most k of something     k+1 copies of every node, and move between copies\n");
    try out.writeAll("  pair things up             capacity 1 everywhere, and the flow is the matching\n");
    try out.writeAll("\n  A capacity is the only limit a flow network can state. Modelling is the work of\n");
    try out.writeAll("  rewriting the problem's limits as capacities - and if a limit will not become one,\n");
    try out.writeAll("  that is the signal this is not a flow problem.\n");
    // #endregion recognise
}

test {
    _ = @import("flow.zig");
    _ = @import("karp.zig");
    _ = @import("cut.zig");
    _ = @import("matching.zig");
    _ = @import("model.zig");
}
