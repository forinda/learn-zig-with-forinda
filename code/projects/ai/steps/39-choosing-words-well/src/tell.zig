//! Writing a story: the model gives scores for the next piece, `choose` turns them into one piece, and round it goes.

const std = @import("std");
const Allocator = std.mem.Allocator;
const Graph = @import("graph.zig").Graph;
const Gpt = @import("gpt.zig").Gpt;
const choose = @import("choose.zig");
const run = @import("run.zig");
const sentences = @import("sentences.zig");
const tokens = @import("tokens.zig");

// #region tell
pub const Options = struct {
    /// How to pick each piece.
    how: choose.How = .plain,
    /// How many pieces to write.
    pieces: usize = 60,
    /// The piece the story starts from, grown one piece at a time. The model reads at most `run.length` of them.
    start: []const u16,
};

/// Writes `options.pieces` pieces, returning them. One pass of the model per piece: the whole story so far is read
/// again every time, which is what step 40's cache is for.
pub fn tell(arena: Allocator, scratch: *std.heap.ArenaAllocator, net: *const Gpt, random: std.Random, options: Options) ![]const u16 {
    var story: std.ArrayList(u16) = .empty;
    try story.appendSlice(arena, options.start);

    const room = try arena.alloc(f64, run.options.words);
    for (0..options.pieces) |_| {
        defer _ = scratch.reset(.retain_capacity);
        var graph: Graph = .{ .arena = scratch.allocator() };
        const own = try sentences.leaves(&graph, net.params);

        // The model reads a window: the last `run.length` pieces, since that is all it was trained to see.
        const seen = story.items[story.items.len -| run.length ..];
        const all = graph.at(try net.scores(&graph, own, seen));
        const last = all.values[(seen.len - 1) * all.cols ..][0..all.cols];

        try story.append(arena, @intCast(choose.pick(last, options.how, random, room)));
    }
    return story.items;
}
// #endregion tell

// #region text
/// The story as text, for printing.
pub fn text(arena: Allocator, tokenizer: tokens.Tokenizer, pieces: []const u16) ![]const u8 {
    var back: std.Io.Writer.Allocating = .init(arena);
    try tokenizer.decode(&back.writer, pieces);
    return back.written();
}
// #endregion text

// #region same
/// Whether two stories are the same, piece for piece. The check behind "heat near 0 always gives the same story".
pub fn same(a: []const u16, b: []const u16) bool {
    return std.mem.eql(u16, a, b);
}
// #endregion same

// #region test
test "two stories from the same seed and the same way are the same" {
    // No model here: `tell` needs trained weights, so this pins the piece of it that can be checked without them.
    const a = [_]u16{ 1, 2, 3, 4 };
    const b = [_]u16{ 1, 2, 3, 4 };
    const c = [_]u16{ 1, 2, 3, 5 };
    try std.testing.expect(same(&a, &b));
    try std.testing.expect(!same(&a, &c));
}
// #endregion test
