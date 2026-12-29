//! Reference solutions for the practice problems of stage 2.
//!
//! Every one is a disjoint-set problem wearing different clothes. The work is recognising that, which is the whole
//! skill the stage teaches: the structure is twenty lines and never changes, so the difficulty is seeing that a
//! question about groups is in front of you.
//!
//! For all of these, `count` items numbered `0..count` and a list of pairs. `parent` and `size` must be at least
//! `count` long. Nothing here allocates.

const std = @import("std");
const Sets = @import("sets.zig").Sets;

pub const Pair = struct { a: u32, b: u32 };
pub const Edge = struct { a: u32, b: u32, weight: i64 };

/// Problem 1. How many separate groups are left after every pair has been joined?
pub fn countGroups(count: usize, pairs: []const Pair, parent: []u32, size: []u32) usize {
    const s = Sets.init(parent[0..count], size[0..count]);
    for (pairs) |p| s.join(p.a, p.b);
    return s.groups();
}

/// Problem 2. How many items are in the largest group?
pub fn largestGroup(count: usize, pairs: []const Pair, parent: []u32, size: []u32) u32 {
    if (count == 0) return 0;
    const s = Sets.init(parent[0..count], size[0..count]);
    for (pairs) |p| s.join(p.a, p.b);
    var best: u32 = 0;
    for (0..count) |i| {
        if (parent[i] == i) best = @max(best, size[i]); // sizes are only meaningful at a root
    }
    return best;
}

/// Problem 3. How many of the pairs were redundant - both ends already in the same group when it arrived?
pub fn redundantPairs(count: usize, pairs: []const Pair, parent: []u32, size: []u32) usize {
    const s = Sets.init(parent[0..count], size[0..count]);
    var redundant: usize = 0;
    for (pairs) |p| {
        if (s.connected(p.a, p.b)) redundant += 1 else s.join(p.a, p.b);
    }
    return redundant;
}

/// Problem 4. How many more pairs would it take to put everything in one group?
///
/// One fewer than the number of groups. Worth stating as its own problem because the answer is a sentence, not an
/// algorithm, once the structure is there.
pub fn pairsStillNeeded(count: usize, pairs: []const Pair, parent: []u32, size: []u32) usize {
    const groups = countGroups(count, pairs, parent, size);
    return if (groups == 0) 0 else groups - 1;
}

// #region moment
/// Problem 5. After which pair does everything first become one group? Null if it never does.
///
/// Returns the 1-based position, so 3 means "after the third pair". The naive answer re-runs the whole join from
/// scratch after each pair, which is O(m^2); joining as you go and watching the group count is one pass.
pub fn momentConnected(count: usize, pairs: []const Pair, parent: []u32, size: []u32) ?usize {
    if (count <= 1) return 0;
    const s = Sets.init(parent[0..count], size[0..count]);
    var groups = count;
    for (pairs, 0..) |p, i| {
        if (!s.connected(p.a, p.b)) {
            s.join(p.a, p.b);
            groups -= 1;
            if (groups == 1) return i + 1;
        }
    }
    return null;
}
// #endregion moment

/// Problem 6. The weight of a *maximum* spanning tree, or null if the graph is in pieces.
/// The same algorithm as the minimum one, with the sort turned around.
pub fn maxSpanningTree(count: usize, edges: []Edge, parent: []u32, size: []u32) ?i64 {
    if (count <= 1) return 0;
    const s = Sets.init(parent[0..count], size[0..count]);
    std.mem.sort(Edge, edges, {}, dearerFirst);
    var total: i64 = 0;
    var taken: usize = 0;
    for (edges) |e| {
        if (s.connected(e.a, e.b)) continue;
        s.join(e.a, e.b);
        total += e.weight;
        taken += 1;
        if (taken == count - 1) break;
    }
    return if (taken == count - 1) total else null;
}

fn dearerFirst(_: void, x: Edge, y: Edge) bool {
    return x.weight > y.weight;
}

const testing = std.testing;

/// The obvious way to count groups: repeated sweeps over the pairs until nothing changes.
fn countGroupsBrute(comptime cap: usize, count: usize, pairs: []const Pair) usize {
    var label: [cap]u32 = undefined;
    for (0..count) |i| label[i] = @intCast(i);
    var changed = true;
    while (changed) {
        changed = false;
        for (pairs) |p| {
            const lo = @min(label[p.a], label[p.b]);
            if (label[p.a] != lo or label[p.b] != lo) {
                const hi = @max(label[p.a], label[p.b]);
                for (label[0..count]) |*l| {
                    if (l.* == hi) l.* = lo;
                }
                changed = true;
            }
        }
    }
    var seen: [cap]bool = @splat(false);
    var groups: usize = 0;
    for (0..count) |i| {
        if (!seen[label[i]]) {
            seen[label[i]] = true;
            groups += 1;
        }
    }
    return groups;
}

test "problems 1, 2 and 4 on a worked example" {
    // {0,1,2}, {3,4}, {5} - three groups, largest of 3, two more pairs needed.
    const pairs = [_]Pair{ .{ .a = 0, .b = 1 }, .{ .a = 1, .b = 2 }, .{ .a = 3, .b = 4 } };
    var p: [6]u32 = undefined;
    var z: [6]u32 = undefined;
    try testing.expectEqual(@as(usize, 3), countGroups(6, &pairs, &p, &z));
    try testing.expectEqual(@as(u32, 3), largestGroup(6, &pairs, &p, &z));
    try testing.expectEqual(@as(usize, 2), pairsStillNeeded(6, &pairs, &p, &z));
}

test "problem 1 agrees with repeated sweeps on random cases" {
    const n = 14;
    var p: [n]u32 = undefined;
    var z: [n]u32 = undefined;
    var pairs: [30]Pair = undefined;
    var rng = std.Random.DefaultPrng.init(8);
    const r = rng.random();
    for (0..2000) |_| {
        const m = r.intRangeAtMost(usize, 0, pairs.len);
        for (pairs[0..m]) |*q| q.* = .{
            .a = r.intRangeLessThan(u32, 0, n),
            .b = r.intRangeLessThan(u32, 0, n),
        };
        try testing.expectEqual(countGroupsBrute(n, n, pairs[0..m]), countGroups(n, pairs[0..m], &p, &z));
    }
}

test "problem 3 counts a repeated pair and a self-pair as redundant" {
    const pairs = [_]Pair{
        .{ .a = 0, .b = 1 },
        .{ .a = 0, .b = 1 }, // the same pair again
        .{ .a = 1, .b = 0 }, // and the other way round
        .{ .a = 2, .b = 2 }, // an item with itself
        .{ .a = 1, .b = 2 },
    };
    var p: [3]u32 = undefined;
    var z: [3]u32 = undefined;
    try testing.expectEqual(@as(usize, 3), redundantPairs(3, &pairs, &p, &z));
}

test "problem 5: the moment is the pair that closes the last gap, not the last pair" {
    // After pair 3 everything is one group; pair 4 is redundant and must not move the answer.
    const pairs = [_]Pair{
        .{ .a = 0, .b = 1 },
        .{ .a = 2, .b = 3 },
        .{ .a = 1, .b = 2 },
        .{ .a = 0, .b = 3 },
    };
    var p: [4]u32 = undefined;
    var z: [4]u32 = undefined;
    try testing.expectEqual(@as(?usize, 3), momentConnected(4, &pairs, &p, &z));

    const never = [_]Pair{.{ .a = 0, .b = 1 }};
    try testing.expectEqual(@as(?usize, null), momentConnected(4, &never, &p, &z));
    try testing.expectEqual(@as(?usize, 0), momentConnected(1, &never, &p, &z));
}

test "problem 5 agrees with re-running the count after every pair" {
    const n = 10;
    var p: [n]u32 = undefined;
    var z: [n]u32 = undefined;
    var pairs: [24]Pair = undefined;
    var rng = std.Random.DefaultPrng.init(44);
    const r = rng.random();
    for (0..2000) |_| {
        const m = r.intRangeAtMost(usize, 0, pairs.len);
        for (pairs[0..m]) |*q| q.* = .{
            .a = r.intRangeLessThan(u32, 0, n),
            .b = r.intRangeLessThan(u32, 0, n),
        };
        // The obvious version: after each pair, count the groups from scratch.
        var want: ?usize = null;
        for (1..m + 1) |k| {
            if (countGroupsBrute(n, n, pairs[0..k]) == 1) {
                want = k;
                break;
            }
        }
        try testing.expectEqual(want, momentConnected(n, pairs[0..m], &p, &z));
    }
}

test "problem 6: turning the sort around turns the answer around" {
    // 0-1 of 1, 1-2 of 2, 0-2 of 5. Minimum takes 1 + 2 = 3; maximum takes 5 + 2 = 7.
    var edges = [_]Edge{
        .{ .a = 0, .b = 1, .weight = 1 },
        .{ .a = 1, .b = 2, .weight = 2 },
        .{ .a = 0, .b = 2, .weight = 5 },
    };
    // Four wide, because the second call below has four nodes: the function slices these to `count`.
    var p: [4]u32 = undefined;
    var z: [4]u32 = undefined;
    try testing.expectEqual(@as(?i64, 7), maxSpanningTree(3, &edges, &p, &z));

    var apart = [_]Edge{.{ .a = 0, .b = 1, .weight = 3 }};
    try testing.expectEqual(@as(?i64, null), maxSpanningTree(4, &apart, &p, &z));
}
