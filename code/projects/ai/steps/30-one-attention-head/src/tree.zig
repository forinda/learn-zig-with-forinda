//! Trees that ask one question after another, and forests that let many of them vote.

const std = @import("std");
const split = @import("split.zig");
const Row = split.Row;

// #region gini
/// How mixed a group is: 0 if all rows are the same, 0.5 if it's half and half. (Gini)
pub fn mixed(yes: usize, count: usize) f64 {
    if (count == 0) return 0;
    const p = @as(f64, @floatFromInt(yes)) / @as(f64, @floatFromInt(count));
    return 2 * p * (1 - p);
}
// #endregion gini

// #region question
/// "Is input number `input` below `edge`?" `left` is how mixed both groups are afterwards, on average.
pub const Question = struct { input: usize, edge: f64, left: f64 };

/// Tries every edge between two rows, and takes the one that leaves the least mixed groups. `null` if there's nothing to ask.
/// Sorts `chosen` as it goes.
pub fn best(rows: []const Row, chosen: []usize, only: ?usize) ?Question {
    var found: ?Question = null;
    for (0..2) |input| {
        if (only) |one| if (one != input) continue;
        std.mem.sort(usize, chosen, Order{ .rows = rows, .input = input }, Order.less);
        var all: usize = 0;
        for (chosen) |i| all += @intFromBool(rows[i].yes);
        var below: usize = 0;
        for (chosen[0 .. chosen.len - 1], chosen[1..], 1..) |i, next, count| {
            below += @intFromBool(rows[i].yes);
            const a = rows[i].x[input];
            const b = rows[next].x[input];
            if (a == b) continue; // no edge fits between two equal numbers
            const n: f64 = @floatFromInt(chosen.len);
            const k: f64 = @floatFromInt(count);
            const left = (k * mixed(below, count) + (n - k) * mixed(all - below, chosen.len - count)) / n;
            // Halfway between the two, except where the two are so close that halfway rounds onto the lower
            // one: `grow` asks "below the edge?", so an edge equal to `a` leaves both rows on the same side and
            // the split separates nothing. `b` always separates them, so it is the fallback.
            const half = (a + b) / 2;
            const edge = if (half > a) half else b;
            if (found == null or left < found.?.left) found = .{ .input = input, .edge = edge, .left = left };
        }
    }
    return found;
}

const Order = struct {
    rows: []const Row,
    input: usize,

    fn less(order: Order, a: usize, b: usize) bool {
        return order.rows[a].x[order.input] < order.rows[b].x[order.input];
    }
};
// #endregion question

// #region tree
pub const Tree = struct {
    /// A question with two branches, or a leaf with an answer: the share of yes.
    const Node = struct { input: usize = 0, edge: f64 = 0, below: usize = 0, above: usize = 0, share: f64 };

    nodes: [1023]Node = undefined,
    count: usize = 0,

    /// Grows until every group is pure or `depth` questions deep. With `random`, each question may only look at one input, drawn
    /// by chance.
    pub fn grow(tree: *Tree, rows: []const Row, chosen: []usize, depth: usize, random: ?std.Random) usize {
        const place = tree.count;
        tree.count += 1;
        var yes: usize = 0;
        for (chosen) |i| yes += @intFromBool(rows[i].yes);
        tree.nodes[place] = .{ .share = @as(f64, @floatFromInt(yes)) / @as(f64, @floatFromInt(chosen.len)) };
        if (depth == 0 or yes == 0 or yes == chosen.len) return place;

        const only: ?usize = if (random) |r| r.uintLessThan(usize, 2) else null;
        const question = best(rows, chosen, only) orelse return place;
        // Those below the edge to the front, and then the same again for both groups.
        var cut: usize = 0;
        for (chosen) |*i| if (rows[i.*].x[question.input] < question.edge) {
            std.mem.swap(usize, i, &chosen[cut]);
            cut += 1;
        };
        const below = tree.grow(rows, chosen[0..cut], depth - 1, random);
        const above = tree.grow(rows, chosen[cut..], depth - 1, random);
        tree.nodes[place] = .{ .input = question.input, .edge = question.edge, .below = below, .above = above, .share = tree.nodes[place].share };
        return place;
    }

    /// Follows the questions down to a leaf.
    pub fn ask(tree: *const Tree, x: [2]f64) f64 {
        var node = tree.nodes[0];
        while (node.below != 0) node = tree.nodes[if (x[node.input] < node.edge) node.below else node.above];
        return node.share;
    }

    pub fn leaves(tree: *const Tree) usize {
        return (tree.count + 1) / 2;
    }
};
// #endregion tree

// #region forest
/// Many trees. Each one learns from its own draw of the rows, with some of them twice and others not at all.
pub fn forest(random: std.Random, rows: []const Row, chosen: []const usize, trees: []Tree) void {
    for (trees) |*tree| {
        var drawn: [512]usize = undefined;
        for (drawn[0..chosen.len]) |*i| i.* = chosen[random.uintLessThan(usize, chosen.len)];
        tree.count = 0;
        _ = tree.grow(rows, drawn[0..chosen.len], 100, random);
    }
}

/// The average answer of all trees.
pub fn vote(trees: []const Tree, x: [2]f64) f64 {
    var sum: f64 = 0;
    for (trees) |*tree| sum += tree.ask(x);
    return sum / @as(f64, @floatFromInt(trees.len));
}

/// The share of right answers.
pub fn right(trees: []const Tree, rows: []const Row, asked: []const usize) f64 {
    var count: f64 = 0;
    for (asked) |i| {
        if ((vote(trees, rows[i].x) > 0.5) == rows[i].yes) count += 1;
    }
    return count / @as(f64, @floatFromInt(asked.len));
}
// #endregion forest

// #region test
test "a group is mixed or pure" {
    try std.testing.expectEqual(0.5, mixed(5, 10));
    try std.testing.expectEqual(0, mixed(0, 10));
    try std.testing.expectEqual(0, mixed(10, 10));
    try std.testing.expectApproxEqAbs(@as(f64, 0.375), mixed(3, 4), 1e-12);
}

test "it finds the question that separates best" {
    const rows = [_]Row{
        .{ .x = .{ 1, 7 }, .yes = false },
        .{ .x = .{ 2, 1 }, .yes = false },
        .{ .x = .{ 6, 5 }, .yes = true },
        .{ .x = .{ 8, 3 }, .yes = true },
    };
    var chosen = [_]usize{ 0, 1, 2, 3 };
    const question = best(&rows, &chosen, null).?;
    try std.testing.expectEqual(0, question.input);
    try std.testing.expectEqual(4, question.edge);
    try std.testing.expectEqual(0, question.left);
    // Where all rows are in the same place, there's nothing to ask.
    const same = [_]Row{ rows[0], .{ .x = rows[0].x, .yes = true } };
    var both = [_]usize{ 0, 1 };
    try std.testing.expectEqual(null, best(&same, &both, null));
}

test "two rows a hair apart are still separated" {
    // The gap here is one step of what an f64 can hold, so halfway between them rounds back onto the lower one.
    // The question that comes back has to put them on different sides anyway, or `grow` splits for ever without
    // telling them apart.
    const rows = [_]Row{
        .{ .x = .{ 1, 0 }, .yes = false },
        .{ .x = .{ 1.0000000000000002, 0 }, .yes = true },
    };
    var chosen = [_]usize{ 0, 1 };
    const question = best(&rows, &chosen, null).?;
    try std.testing.expect(rows[0].x[question.input] < question.edge);
    try std.testing.expect(question.edge <= rows[1].x[question.input]);
}

test "a full tree is right about everything it learned" {
    var prng: std.Random.DefaultPrng = .init(1);
    var rows: [200]Row = undefined;
    split.moons(prng.random(), &rows);
    var chosen: [200]usize = undefined;
    for (&chosen, 0..) |*i, k| i.* = k;
    var tree: Tree = .{};
    _ = tree.grow(&rows, &chosen, 100, null);
    try std.testing.expectEqual(1, right((&tree)[0..1], &rows, &chosen));
    // And with three questions in a row, there are at most eight leaves.
    var small: Tree = .{};
    _ = small.grow(&rows, &chosen, 3, null);
    try std.testing.expect(small.leaves() <= 8);
}

test "a forest beats its average tree on rows it hasn't seen" {
    var prng: std.Random.DefaultPrng = .init(2);
    const random = prng.random();
    var rows: [1300]Row = undefined;
    split.moons(random, &rows);
    var order: [1300]usize = undefined;
    _ = split.split(random, &order);
    var trees: [60]Tree = undefined;
    forest(random, &rows, order[0..300], &trees);
    var mean: f64 = 0;
    for (0..trees.len) |t| mean += right(trees[t..][0..1], &rows, order[300..]) / @as(f64, @floatFromInt(trees.len));
    try std.testing.expect(right(&trees, &rows, order[300..]) > mean + 0.02);
}
// #endregion test
