//! Bipartite matching: the flow problem that turns up more than flow does.
//!
//! Two groups - workers and jobs, students and places, left and right - and a list of which pairs are allowed.
//! Pair up as many as possible, each used at most once.
//!
//! This is a maximum flow, and seeing why is the stage's main trick. Add a source joined to every left node, a
//! sink joined from every right node, and give **every** edge capacity 1. Then:
//!
//! - a unit of flow is one pairing, because it leaves one left node and arrives at one right node;
//! - the capacity-1 edge from the source stops a left node being used twice;
//! - the capacity-1 edge to the sink stops a right node being used twice.
//!
//! So the maximum flow is the largest matching, and the integrality of the answer - that nobody gets matched
//! half way - is not an extra assumption. With whole-number capacities every augmenting path pushes a whole
//! number, so the flow is whole all the way through.
//!
//! The direct algorithm below is the same augmenting-path idea with the network left implicit: "find a free
//! right node, or displace someone who can move elsewhere" **is** an augmenting path, and the displacement is
//! the residual edge.

const std = @import("std");
const Network = @import("flow.zig").Network;

// #region direct
/// A bipartite graph as a list of allowed right nodes per left node, in the flat layout of stage 4.
pub const Pairs = struct {
    starts: []u32,
    rights: []u32,

    pub fn allowed(self: Pairs, left: u32) []const u32 {
        return self.rights[self.starts[left]..self.starts[left + 1]];
    }
};

/// Try to find a partner for `left`, displacing others who can move. Returns true if it succeeded.
///
/// `taken_by[r]` is the left node currently holding right node `r`, or -1. `tried` stops the search
/// revisiting a right node within one attempt.
pub fn pairUp(pairs: Pairs, left: u32, taken_by: []i32, tried: []bool) bool {
    for (pairs.allowed(left)) |right| {
        if (tried[right]) continue;
        tried[right] = true;
        // Free, or its holder can move somewhere else.
        if (taken_by[right] == -1 or pairUp(pairs, @intCast(taken_by[right]), taken_by, tried)) {
            taken_by[right] = @intCast(left);
            return true;
        }
    }
    return false;
}

/// The largest matching: try every left node once.
pub fn matching(pairs: Pairs, lefts: usize, rights: usize, taken_by: []i32, tried: []bool) u32 {
    @memset(taken_by[0..rights], -1);
    var total: u32 = 0;
    for (0..lefts) |left| {
        @memset(tried[0..rights], false);
        if (pairUp(pairs, @intCast(left), taken_by, tried)) total += 1;
    }
    return total;
}
// #endregion direct

// #region asflow
/// The same problem as an explicit flow network: source 0, lefts 1..L, rights L+1..L+R, sink last.
///
/// Every capacity is 1. The maximum flow is the largest matching.
pub fn buildNetwork(net: *Network, pairs: Pairs, lefts: u32, rights: u32) void {
    const sink = 1 + lefts + rights;
    for (0..lefts) |l| {
        net.add(0, 1 + @as(u32, @intCast(l)), 1);
        for (pairs.allowed(@intCast(l))) |r| {
            net.add(1 + @as(u32, @intCast(l)), 1 + lefts + r, 1);
        }
    }
    for (0..rights) |r| net.add(1 + lefts + @as(u32, @intCast(r)), sink, 1);
}
// #endregion asflow

// #region cover
/// Koenig's construction: the smallest set of nodes touching every allowed pair, built from a finished matching.
///
/// Walk alternating paths out of every **unmatched** left node: left to right along an allowed pair, right back
/// to left along a matched one. Then the cover is the left nodes the walk did **not** reach, together with the
/// right nodes it did.
///
/// Why those: an allowed pair whose left end the walk reached must have its right end reached too, by the first
/// kind of step. So no pair escapes both halves. Writes into `cover_left` and `cover_right`, and returns the
/// size - which equals the matching, though this function does not assume that.
pub fn smallestCover(
    pairs: Pairs,
    lefts: usize,
    rights: usize,
    taken_by: []const i32,
    cover_left: []bool,
    cover_right: []bool,
) u32 {
    // `holds[l]` is the right node left node `l` is matched to, or -1.
    var seen_left = cover_left; // reused as "reached by the walk", then inverted
    @memset(seen_left[0..lefts], false);
    @memset(cover_right[0..rights], false);

    for (0..lefts) |l| {
        if (matchedTo(taken_by, rights, @intCast(l)) == -1 and !seen_left[l]) {
            walk(pairs, rights, taken_by, @intCast(l), seen_left, cover_right);
        }
    }

    var size: u32 = 0;
    for (0..lefts) |l| {
        cover_left[l] = !seen_left[l]; // the ones the walk did NOT reach
        if (cover_left[l]) size += 1;
    }
    for (0..rights) |r| {
        if (cover_right[r]) size += 1;
    }
    return size;
}

fn matchedTo(taken_by: []const i32, rights: usize, left: u32) i32 {
    for (0..rights) |r| {
        if (taken_by[r] == @as(i32, @intCast(left))) return @intCast(r);
    }
    return -1;
}

fn walk(pairs: Pairs, rights: usize, taken_by: []const i32, left: u32, seen_left: []bool, seen_right: []bool) void {
    seen_left[left] = true;
    for (pairs.allowed(left)) |right| {
        if (seen_right[right]) continue;
        seen_right[right] = true;
        if (taken_by[right] != -1) walk(pairs, rights, taken_by, @intCast(taken_by[right]), seen_left, seen_right);
    }
}
// #endregion cover

const testing = std.testing;

/// Build `Pairs` from a list of (left, right) pairs.
fn build(starts: []u32, rights_out: []u32, lefts: usize, list: []const [2]u32) Pairs {
    @memset(starts[0 .. lefts + 1], 0);
    for (list) |p| starts[p[0] + 1] += 1;
    for (1..lefts + 1) |i| starts[i] += starts[i - 1];
    var at = std.mem.zeroes([64]u32);
    for (list) |p| {
        rights_out[starts[p[0]] + at[p[0]]] = p[1];
        at[p[0]] += 1;
    }
    return .{ .starts = starts[0 .. lefts + 1], .rights = rights_out[0..list.len] };
}

test "a worked example, where somebody has to be displaced" {
    // Left 0 can take right 0 only. Left 1 can take right 0 or 1.
    // Taking left 0 -> right 0 first is correct only because left 1 can move to right 1.
    var starts: [3]u32 = undefined;
    var rights: [3]u32 = undefined;
    const pairs = build(&starts, &rights, 2, &[_][2]u32{ .{ 0, 0 }, .{ 1, 0 }, .{ 1, 1 } });

    var taken_by: [2]i32 = undefined;
    var tried: [2]bool = undefined;
    try testing.expectEqual(@as(u32, 2), matching(pairs, 2, 2, &taken_by, &tried));
}

test "a left node nothing allows is simply unmatched" {
    var starts: [3]u32 = undefined;
    var rights: [1]u32 = undefined;
    const pairs = build(&starts, &rights, 2, &[_][2]u32{.{ 0, 0 }});
    var taken_by: [1]i32 = undefined;
    var tried: [1]bool = undefined;
    try testing.expectEqual(@as(u32, 1), matching(pairs, 2, 1, &taken_by, &tried));
}

test "everyone wanting the same one right node matches exactly one of them" {
    var starts: [5]u32 = undefined;
    var rights: [4]u32 = undefined;
    const pairs = build(&starts, &rights, 4, &[_][2]u32{ .{ 0, 0 }, .{ 1, 0 }, .{ 2, 0 }, .{ 3, 0 } });
    var taken_by: [1]i32 = undefined;
    var tried: [1]bool = undefined;
    try testing.expectEqual(@as(u32, 1), matching(pairs, 4, 1, &taken_by, &tried));
}

// #region cross
test "the direct algorithm and the flow network agree on random bipartite graphs" {
    const L = 7;
    const R = 7;
    var rng = std.Random.DefaultPrng.init(1234);
    const r = rng.random();
    const karp = @import("karp.zig");

    for (0..600) |_| {
        var list: [L * R][2]u32 = undefined;
        var m: usize = 0;
        for (0..L) |a| for (0..R) |b| {
            if (r.uintLessThan(u8, 100) < 30) {
                list[m] = .{ @intCast(a), @intCast(b) };
                m += 1;
            }
        };
        var starts: [L + 1]u32 = undefined;
        var rights: [L * R]u32 = undefined;
        const pairs = build(&starts, &rights, L, list[0..m]);

        var taken_by: [R]i32 = undefined;
        var tried: [R]bool = undefined;
        const direct = matching(pairs, L, R, &taken_by, &tried);

        // The same thing as a flow.
        const n = 2 + L + R;
        const most = (L + R + L * R) * 2; // comptime room for the worst case
        var to: [most]u32 = undefined;
        var capacity: [most]i64 = undefined;
        var head: [n]i32 = undefined;
        var next: [most]i32 = undefined;
        var came: [n]i32 = undefined;
        var queue: [n]u32 = undefined;

        var net = Network.init(&to, &capacity, &head, &next);
        buildNetwork(&net, pairs, L, R);
        var searches: u32 = 0;
        const as_flow = karp.maxFlow(net, 0, n - 1, &came, &queue, &searches);

        try testing.expectEqual(@as(i64, direct), as_flow);

        // And against trying every assignment of left nodes to distinct right nodes.
        var best: u32 = 0;
        var choice: [L]i32 = undefined;
        best = @max(best, bruteForce(pairs, L, R, 0, &choice));
        try testing.expectEqual(best, direct);
    }
}

/// Every way of assigning left nodes to distinct right nodes, for the cross-check.
fn bruteForce(pairs: Pairs, lefts: usize, rights: usize, at: usize, choice: []i32) u32 {
    if (at == lefts) {
        var used = std.mem.zeroes([16]bool);
        var total: u32 = 0;
        for (0..lefts) |l| {
            if (choice[l] < 0) continue;
            const rr: usize = @intCast(choice[l]);
            if (used[rr]) return 0; // not a valid assignment
            used[rr] = true;
            total += 1;
        }
        return total;
    }
    var best: u32 = 0;
    choice[at] = -1;
    best = @max(best, bruteForce(pairs, lefts, rights, at + 1, choice));
    for (pairs.allowed(@intCast(at))) |right| {
        choice[at] = @intCast(right);
        best = @max(best, bruteForce(pairs, lefts, rights, at + 1, choice));
    }
    choice[at] = -1;
    return best;
}
// #endregion cross

// #region konig
test "the largest matching equals the smallest set of nodes covering every allowed pair" {
    // Koenig's theorem: on a bipartite graph these two numbers are equal. It is max-flow min-cut again,
    // with the cut read as a set of nodes rather than a set of edges - which is why no new proof is needed.
    const L = 6;
    const R = 6;
    var rng = std.Random.DefaultPrng.init(99);
    const r = rng.random();

    for (0..400) |_| {
        var grid: [L][R]bool = undefined;
        for (&grid) |*row| @memset(row, false);
        var list: [L * R][2]u32 = undefined;
        var m: usize = 0;
        for (0..L) |a| for (0..R) |b| {
            if (r.uintLessThan(u8, 100) < 25) {
                grid[a][b] = true;
                list[m] = .{ @intCast(a), @intCast(b) };
                m += 1;
            }
        };
        var starts: [L + 1]u32 = undefined;
        var rights: [L * R]u32 = undefined;
        const pairs = build(&starts, &rights, L, list[0..m]);

        var taken_by: [R]i32 = undefined;
        var tried: [R]bool = undefined;
        const match = matching(pairs, L, R, &taken_by, &tried);

        // The smallest set of rows and columns that touches every allowed pair.
        var smallest: u32 = L + R;
        var mask: u32 = 0;
        while (mask < (@as(u32, 1) << (L + R))) : (mask += 1) {
            var covers = true;
            for (0..L) |a| for (0..R) |b| {
                if (!grid[a][b]) continue;
                const row = mask & (@as(u32, 1) << @intCast(a)) != 0;
                const col = mask & (@as(u32, 1) << @intCast(L + b)) != 0;
                if (!row and !col) covers = false;
            };
            if (covers) smallest = @min(smallest, @popCount(mask));
        }
        try testing.expectEqual(smallest, match);

        // And the construction finds a cover of that size, which really does cover every pair.
        var cover_left: [L]bool = undefined;
        var cover_right: [R]bool = undefined;
        const size = smallestCover(pairs, L, R, &taken_by, &cover_left, &cover_right);
        try testing.expectEqual(match, size);
        for (0..L) |a| for (0..R) |b| {
            if (grid[a][b]) try testing.expect(cover_left[a] or cover_right[b]);
        };
    }
}
// #endregion konig
