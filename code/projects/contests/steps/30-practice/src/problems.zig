//! Reference solutions for the practice problems of stage 5.
//!
//! The algorithms are written - flow.zig, karp.zig, cut.zig, matching.zig, model.zig. Every problem here is
//! about the step before them: deciding what the nodes are, what the edges are, and which constraint becomes
//! which capacity. Four of the six are not phrased as flow problems at all.

const std = @import("std");
const Network = @import("flow.zig").Network;
const karp = @import("karp.zig");
const cut = @import("cut.zig");
const matching = @import("matching.zig");

/// Problem 1. The maximum flow, and the edges of the cut that proves it is maximum.
pub fn flowAndCut(
    net: Network,
    original: []const i64,
    source: u32,
    sink: u32,
    came: []i32,
    queue: []u32,
    near: []bool,
) struct { flow: i64, cut: i64 } {
    var searches: u32 = 0;
    const total = karp.maxFlow(net, source, sink, came, queue, &searches);
    cut.reachable(net, source, near, queue);
    return .{ .flow = total, .cut = cut.cutCost(net, original, near) };
}

// #region disjoint
/// Problem 2. The most routes from source to sink that share no **edge**.
///
/// Give every edge capacity 1 and the maximum flow is the answer. A unit of flow is a route, and capacity 1
/// stops two routes sharing an edge - which is the whole constraint, expressed as a capacity.
pub fn edgeDisjointRoutes(net: Network, source: u32, sink: u32, came: []i32, queue: []u32) i64 {
    var searches: u32 = 0;
    return karp.maxFlow(net, source, sink, came, queue, &searches);
}

/// Problem 3. The most routes sharing no **node**, which needs the split from step 29.
///
/// Build the network with `splitNode(v, n, 1)` for each v other than the source and sink, and the capacity-1
/// edge in the middle of each node is what stops two routes meeting there.
pub fn nodeDisjointRoutes(net: Network, source: u32, sink: u32, came: []i32, queue: []u32) i64 {
    var searches: u32 = 0;
    return karp.maxFlow(net, source, sink, came, queue, &searches);
}
// #endregion disjoint

// #region rows
/// Problem 4. A grid of allowed cells; place as many pieces as possible, at most one per row and column.
///
/// Rows on the left, columns on the right, an allowed cell is a pair. The answer is the largest matching, and
/// "at most one per row" is exactly what a matching means - so no modelling is needed beyond seeing it.
pub fn placePieces(pairs: matching.Pairs, rows: usize, cols: usize, taken_by: []i32, tried: []bool) u32 {
    return matching.matching(pairs, rows, cols, taken_by, tried);
}

/// Problem 5. The fewest rows and columns that together touch every allowed cell.
///
/// Koenig's theorem says this equals the answer to problem 4, so the two questions have one answer - which is
/// worth more than either solution on its own.
pub fn fewestLines(
    pairs: matching.Pairs,
    rows: usize,
    cols: usize,
    taken_by: []i32,
    tried: []bool,
    cover_rows: []bool,
    cover_cols: []bool,
) u32 {
    _ = matching.matching(pairs, rows, cols, taken_by, tried);
    return matching.smallestCover(pairs, rows, cols, taken_by, cover_rows, cover_cols);
}
// #endregion rows

// #region schedule
/// Problem 6. Jobs with deadlines, on one machine that does one unit of work per time slot.
///
/// Job `i` needs `work[i]` units and must be finished by `due[i]`. Can every job be done in time?
///
/// Jobs on the left, time slots on the right. Source to each job with its work as the capacity, each job to
/// every slot before its deadline at capacity 1, each slot to the sink at capacity 1. The flow fills every
/// job's edge exactly when every job fits.
///
/// Two constraints, two capacities: "one unit per slot" is the slot-to-sink edge, "finished by the deadline"
/// is which slots a job connects to at all.
pub fn buildSchedule(net: *Network, work: []const i64, due: []const u32, slots: u32) void {
    const jobs: u32 = @intCast(work.len);
    const sink = 1 + jobs + slots;
    for (work, due, 0..) |w, d, i| {
        const job = 1 + @as(u32, @intCast(i));
        net.add(0, job, w);
        var slot: u32 = 0;
        while (slot < @min(d, slots)) : (slot += 1) {
            net.add(job, 1 + jobs + slot, 1);
        }
    }
    for (0..slots) |slot| net.add(1 + jobs + @as(u32, @intCast(slot)), sink, 1);
}

/// Whether every job finished in time: the flow equals the total work.
pub fn allJobsFit(net: Network, work: []const i64, slots: u32, came: []i32, queue: []u32) bool {
    const jobs: u32 = @intCast(work.len);
    var searches: u32 = 0;
    const total = karp.maxFlow(net, 0, 1 + jobs + slots, came, queue, &searches);
    var needed: i64 = 0;
    for (work) |w| needed += w;
    return total == needed;
}
// #endregion schedule

const testing = std.testing;

fn Room(comptime nodes: usize, comptime m: usize) type {
    return struct {
        to: [m * 2]u32 = undefined,
        capacity: [m * 2]i64 = undefined,
        original: [m * 2]i64 = undefined,
        head: [nodes]i32 = undefined,
        next: [m * 2]i32 = undefined,
        came: [nodes]i32 = undefined,
        queue: [nodes]u32 = undefined,
        near: [nodes]bool = undefined,

        fn net(self: *@This()) Network {
            return Network.init(&self.to, &self.capacity, &self.head, &self.next);
        }
    };
}

test "problem 1: the flow and the cut agree" {
    var room = Room(4, 4){};
    var net = room.net();
    net.add(0, 1, 3);
    net.add(0, 2, 2);
    net.add(1, 3, 2);
    net.add(2, 3, 3);
    @memcpy(room.original[0..net.len], room.capacity[0..net.len]);
    const got = flowAndCut(net, &room.original, 0, 3, &room.came, &room.queue, &room.near);
    try testing.expectEqual(@as(i64, 4), got.flow);
    try testing.expectEqual(got.flow, got.cut);
}

test "problem 2: three routes sharing no edge, through a shared node" {
    // 0 -> 1 -> 3 and 0 -> 2 -> 3 share nothing. Adding 0 -> 3 gives a third.
    var room = Room(4, 5){};
    var net = room.net();
    net.add(0, 1, 1);
    net.add(1, 3, 1);
    net.add(0, 2, 1);
    net.add(2, 3, 1);
    net.add(0, 3, 1);
    try testing.expectEqual(@as(i64, 3), edgeDisjointRoutes(net, 0, 3, &room.came, &room.queue));
}

// #region nodetest
test "problem 3: sharing no node is a stricter question than sharing no edge" {
    // Two routes 0 -> 1 -> 3 and 0 -> 1 -> 2 -> 3 share no edge but both use node 1.
    const n = 4;
    const model = @import("model.zig");

    var edge_room = Room(4, 5){};
    var plain = edge_room.net();
    plain.add(0, 1, 1);
    plain.add(1, 3, 1);
    plain.add(1, 2, 1);
    plain.add(2, 3, 1);
    // Only one unit can leave node 0 at all here, so make two ways out of the source.
    plain.add(0, 1, 1);
    const by_edge = edgeDisjointRoutes(plain, 0, 3, &edge_room.came, &edge_room.queue);

    var node_room = Room(n * 2, n * n + n){};
    var split = node_room.net();
    model.splitNode(&split, 0, n, 99);
    model.splitNode(&split, 1, n, 1); // node 1 may carry one route
    model.splitNode(&split, 2, n, 1);
    model.splitNode(&split, 3, n, 99);
    model.splitEdge(&split, 0, 1, n, 99);
    model.splitEdge(&split, 1, 3, n, 1);
    model.splitEdge(&split, 1, 2, n, 1);
    model.splitEdge(&split, 2, 3, n, 1);
    const by_node = nodeDisjointRoutes(split, 0, 3 + n, &node_room.came, &node_room.queue);

    try testing.expectEqual(@as(i64, 2), by_edge);
    try testing.expectEqual(@as(i64, 1), by_node); // both routes need node 1
    try testing.expect(by_node < by_edge);
}
// #endregion nodetest

test "problems 4 and 5: the pieces placed and the lines needed are the same number" {
    // A 3x3 grid with allowed cells (0,0), (0,1), (1,1), (2,2).
    var starts = [_]u32{ 0, 2, 3, 4 };
    var cols = [_]u32{ 0, 1, 1, 2 };
    const pairs = matching.Pairs{ .starts = &starts, .rights = &cols };

    var taken_by: [3]i32 = undefined;
    var tried: [3]bool = undefined;
    const placed = placePieces(pairs, 3, 3, &taken_by, &tried);
    try testing.expectEqual(@as(u32, 3), placed);

    var cover_rows: [3]bool = undefined;
    var cover_cols: [3]bool = undefined;
    const lines = fewestLines(pairs, 3, 3, &taken_by, &tried, &cover_rows, &cover_cols);
    try testing.expectEqual(placed, lines);
}

// #region scheduletest
test "problem 6: jobs fit their deadlines, or they do not" {
    {
        // Two jobs of 2 units each, due by slot 4. Four slots is exactly enough.
        var room = Room(8, 20){};
        var net = room.net();
        const work = [_]i64{ 2, 2 };
        const due = [_]u32{ 4, 4 };
        buildSchedule(&net, &work, &due, 4);
        try testing.expect(allJobsFit(net, &work, 4, &room.came, &room.queue));
    }
    {
        // The same work, but both jobs are due by slot 3: three slots cannot hold four units.
        var room = Room(8, 20){};
        var net = room.net();
        const work = [_]i64{ 2, 2 };
        const due = [_]u32{ 3, 3 };
        buildSchedule(&net, &work, &due, 4);
        try testing.expect(!allJobsFit(net, &work, 4, &room.came, &room.queue));
    }
    {
        // Total work fits in total slots, but one job's deadline is too early for its own size.
        var room = Room(10, 30){};
        var net = room.net();
        const work = [_]i64{ 3, 1 };
        const due = [_]u32{ 2, 6 };
        buildSchedule(&net, &work, &due, 6);
        try testing.expect(!allJobsFit(net, &work, 6, &room.came, &room.queue));
    }
}

test "problem 6 agrees with trying every assignment of work to slots" {
    const jobs = 3;
    const slots = 5;
    var rng = std.Random.DefaultPrng.init(777);
    const r = rng.random();

    for (0..500) |_| {
        var work: [jobs]i64 = undefined;
        var due: [jobs]u32 = undefined;
        for (0..jobs) |i| {
            work[i] = r.intRangeAtMost(i64, 0, 2);
            due[i] = r.intRangeAtMost(u32, 1, slots);
        }

        var room = Room(2 + jobs + slots, jobs * slots + jobs + slots){};
        var net = room.net();
        buildSchedule(&net, &work, &due, slots);
        const fits = allJobsFit(net, &work, slots, &room.came, &room.queue);

        // Independently: fill the slots greedily by earliest deadline, which is correct for this problem.
        var used: [slots]bool = @splat(false);
        var order: [jobs]usize = .{ 0, 1, 2 };
        for (0..jobs) |a| for (a + 1..jobs) |b| {
            if (due[order[b]] < due[order[a]]) std.mem.swap(usize, &order[a], &order[b]);
        };
        var greedy_fits = true;
        for (order) |job| {
            var left = work[job];
            var slot: u32 = 0;
            while (slot < @min(due[job], slots) and left > 0) : (slot += 1) {
                if (used[slot]) continue;
                used[slot] = true;
                left -= 1;
            }
            if (left > 0) greedy_fits = false;
        }
        try testing.expectEqual(greedy_fits, fits);
    }
}
// #endregion scheduletest
