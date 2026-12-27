//! A KV cache: the labels and values of the words already written, kept so they are not worked out again.
//!
//! Writing a story a word at a time, the model reads the whole text back every time: at word 200 it works out a
//! label and a value for all 200, having worked out 199 of them a moment ago and thrown them away. They cannot have
//! changed. The weights are fixed and a word only ever looks back, so word 7's label is the same whether the text is
//! 8 words long or 200.
//!
//! So keep them. Each new word adds one row to each head's store and asks its question against everything in there.
//! The work for one word stops growing with the length of the text.
//!
//! The one thing to be careful about is where a word stands. The labels are turned by their place before they go in
//! (`graph.spinFrom`), so a row that went in as the 37th word stays turned as the 37th word for ever after.

const std = @import("std");
const Allocator = std.mem.Allocator;
const graphs = @import("graph.zig");
const Graph = graphs.Graph;
const Grid = graphs.Grid;
const Id = graphs.Id;

// #region cache
/// What one head has already worked out. `room` rows are set aside; `used` of them are filled.
pub const Head = struct {
    labels: []f64,
    values: []f64,
    cols: usize,

    pub fn init(allocator: Allocator, room: usize, cols: usize) !Head {
        const both = try allocator.alloc(f64, 2 * room * cols);
        @memset(both, 0);
        return .{ .labels = both[0 .. room * cols], .values = both[room * cols ..], .cols = cols };
    }

    /// The row this head worked out for the word at `at`, kept for every word after it.
    pub fn put(head: Head, at: usize, label: []const f64, value: []const f64) void {
        @memcpy(head.labels[at * head.cols ..][0..head.cols], label);
        @memcpy(head.values[at * head.cols ..][0..head.cols], value);
    }

    /// The `used` rows that are filled, as a grid the graph can read. No slopes: nothing here is learned.
    pub fn grids(head: Head, used: usize) struct { labels: Grid, values: Grid } {
        return .{
            .labels = .{ .rows = used, .cols = head.cols, .values = head.labels[0 .. used * head.cols], .slopes = &.{} },
            .values = .{ .rows = used, .cols = head.cols, .values = head.values[0 .. used * head.cols], .slopes = &.{} },
        };
    }
};

/// One head's store for every head of every block, and how many words are in them.
pub const Cache = struct {
    heads: []Head,
    room: usize,
    used: usize = 0,

    pub fn init(allocator: Allocator, many: usize, room: usize, cols: usize) !Cache {
        const heads = try allocator.alloc(Head, many);
        for (heads) |*head| head.* = try .init(allocator, room, cols);
        return .{ .heads = heads, .room = room };
    }

    /// Start again, without giving the memory back: the next story reuses it.
    pub fn clear(cache: *Cache) void {
        cache.used = 0;
    }

    /// How many numbers it holds: two for each place, each head, each number across a head.
    pub fn numbers(cache: Cache) usize {
        return 2 * cache.heads.len * cache.room * cache.heads[0].cols;
    }
};
// #endregion cache

// #region look
/// One word looking back at every word in the store, and joining it.
///
/// `own` is the head's three grids, `word` is one row, and `at` is where that word stands in the text. The question
/// and the label are turned by `at` rather than by 0, which is the whole reason a row can be kept: it was turned by
/// where it was, and that does not change.
pub fn look(graph: *Graph, own: []const Id, word: Id, head: Head, at: usize, turned: bool) !Id {
    std.debug.assert(graph.at(word).rows == 1);
    var question = try graph.dot(word, own[0]);
    var label = try graph.dot(word, own[1]);
    if (turned) {
        question = try graph.spinFrom(question, at);
        label = try graph.spinFrom(label, at);
    }
    const value = try graph.dot(word, own[2]);
    head.put(at, graph.at(label).values, graph.at(value).values);

    const kept = head.grids(at + 1);
    const labels = try graph.leaf(kept.labels);
    const values = try graph.leaf(kept.values);

    // The same two lines as `attention.Head.weigh`, with one difference: the mask. This row is the word at `at`, not
    // the first word, so it may look at all `at + 1` rows in the store. `soft` alone would show it only the first.
    const fits = try graph.dot(question, try graph.turn(labels));
    const size: f64 = @floatFromInt(graph.at(labels).cols);
    const shares = try graph.softFrom(try shrink(graph, fits, size), at);
    return graph.dot(shares, values);
}

/// Divides all numbers by the root of `size`, as attention.zig does.
fn shrink(graph: *Graph, a: Id, size: f64) !Id {
    const factors: Grid = try .fixed(graph.arena, 1, graph.at(a).cols);
    @memset(factors.values, 1 / @sqrt(size));
    return graph.times(a, try graph.leaf(factors));
}
// #endregion look

// #region test
const expect = std.testing.expect;

test "a kept row is turned by where it was, not by where it is read" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var graph: Graph = .{ .arena = arena.allocator() };

    // One row of four numbers, turned as the 5th word two ways: on its own, and as the last of six.
    const alone: Grid = try .fixed(arena.allocator(), 1, 4);
    for (alone.values, 0..) |*v, i| v.* = @floatFromInt(i + 1);
    const one = try graph.spinFrom(try graph.leaf(alone), 5);

    const six: Grid = try .fixed(arena.allocator(), 6, 4);
    for (0..4) |c| six.values[5 * 4 + c] = @floatFromInt(c + 1);
    const many = try graph.spin(try graph.leaf(six));

    for (0..4) |c| {
        const gap = @abs(graph.at(one).values[c] - graph.at(many).values[5 * 4 + c]);
        try expect(gap < 1e-12);
    }
}

test "spin with no offset is the spin we had" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var graph: Graph = .{ .arena = arena.allocator() };
    const grid: Grid = try .fixed(arena.allocator(), 3, 4);
    for (grid.values, 0..) |*v, i| v.* = @floatFromInt(i % 7);
    const plain = try graph.spin(try graph.leaf(grid));
    const from0 = try graph.spinFrom(try graph.leaf(grid), 0);
    for (graph.at(plain).values, graph.at(from0).values) |a, b| try expect(a == b);
}

test "a word on its own still looks back at everything behind it" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var graph: Graph = .{ .arena = arena.allocator() };

    // Six scores for one word. Read as the first row, a word may see only the first of them; read as the word at 5,
    // it may see all six. This is the bug the first cache had: one row saw one word, and the stories were nonsense.
    const grid: Grid = try .fixed(arena.allocator(), 1, 6);
    for (grid.values, 0..) |*v, i| v.* = @floatFromInt(i % 3);
    const first = graph.at(try graph.soft(try graph.leaf(grid)));
    const sixth = graph.at(try graph.softFrom(try graph.leaf(grid), 5));

    try expect(first.values[0] == 1);
    for (first.values[1..]) |share| try expect(share == 0);
    var spread: usize = 0;
    var total: f64 = 0;
    for (sixth.values) |share| {
        if (share > 0) spread += 1;
        total += share;
    }
    try expect(spread == 6);
    try expect(@abs(total - 1) < 1e-12);
}

test "softFrom with no offset is the soft we had" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var graph: Graph = .{ .arena = arena.allocator() };
    const grid: Grid = try .fixed(arena.allocator(), 4, 4);
    for (grid.values, 0..) |*v, i| v.* = @floatFromInt(i % 5);
    const plain = graph.at(try graph.soft(try graph.leaf(grid)));
    const from0 = graph.at(try graph.softFrom(try graph.leaf(grid), 0));
    for (plain.values, from0.values) |a, b| try expect(a == b);
}

test "a store keeps what was put in it, and clearing it does not give the memory back" {
    var cache: Cache = try .init(std.testing.allocator, 2, 8, 4);
    defer {
        for (cache.heads) |head| std.testing.allocator.free(head.labels.ptr[0 .. 2 * 8 * 4]);
        std.testing.allocator.free(cache.heads);
    }
    const label = [_]f64{ 1, 2, 3, 4 };
    const value = [_]f64{ 5, 6, 7, 8 };
    cache.heads[0].put(3, &label, &value);
    cache.used = 4;
    const kept = cache.heads[0].grids(cache.used);
    try expect(kept.labels.rows == 4);
    for (label, 0..) |want, c| try expect(kept.labels.values[3 * 4 + c] == want);
    for (value, 0..) |want, c| try expect(kept.values.values[3 * 4 + c] == want);
    const held = cache.numbers();
    cache.clear();
    try expect(cache.used == 0);
    try expect(cache.numbers() == held);
}
// #endregion test
