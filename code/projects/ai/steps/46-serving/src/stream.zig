//! Writing a story one word at a time, so each word can be sent the moment it exists.
//!
//! `tell.fast` writes the whole story and then returns it. For a file on disk that is the right shape; for someone
//! waiting at the other end of a connection it is the wrong one, because they see nothing for the length of the
//! whole story and then everything at once. The arithmetic is identical either way — the only difference is who
//! holds the loop.
//!
//! The weights are not touched here. One `Stream` per request holds a cache and a scratch arena of its own, which
//! is what lets many requests share one model.

const std = @import("std");
const Allocator = std.mem.Allocator;
const Graph = @import("graph.zig").Graph;
const Gpt = @import("gpt.zig").Gpt;
const cache = @import("cache.zig");
const choose = @import("choose.zig");
const run = @import("run.zig");
const sentences = @import("sentences.zig");

pub const Stream = struct {
    net: *const Gpt,
    scratch: *std.heap.ArenaAllocator,
    kept: *cache.Cache,
    random: std.Random,
    how: choose.How,
    /// Room for the chances, and for putting them in order. Allocated once, not per word.
    room: []f64,
    /// The piece the next word will be written from.
    last: usize,
    /// How many words have been written, so a stream knows when it has reached its limit.
    said: usize = 0,
    /// How many the model can still take: it reads at most `run.length` pieces in all.
    room_left: usize,

    /// Reads the opening, leaving the model ready to write the word after it.
    ///
    /// Every piece but the last goes through the model to fill the cache; the last one is kept back, because it is
    /// the piece the first new word is written from.
    pub fn init(
        arena: Allocator,
        scratch: *std.heap.ArenaAllocator,
        net: *const Gpt,
        kept: *cache.Cache,
        random: std.Random,
        how: choose.How,
        start: []const u16,
    ) !Stream {
        std.debug.assert(start.len > 0);
        std.debug.assert(start.len <= run.length);
        kept.clear();
        for (start[0 .. start.len - 1]) |piece| {
            defer _ = scratch.reset(.retain_capacity);
            var graph: Graph = .{ .arena = scratch.allocator() };
            _ = try net.scoresOne(&graph, try sentences.leaves(&graph, net.params), piece, kept);
        }
        return .{
            .net = net,
            .scratch = scratch,
            .kept = kept,
            .random = random,
            .how = how,
            .room = try arena.alloc(f64, 2 * run.options.words),
            .last = start[start.len - 1],
            .room_left = run.length - start.len,
        };
    }

    /// The next piece, or null when the model has no room left for one.
    pub fn word(self: *Stream) !?u16 {
        if (self.room_left == 0) return null;
        defer _ = self.scratch.reset(.retain_capacity);
        var graph: Graph = .{ .arena = self.scratch.allocator() };
        const own = try sentences.leaves(&graph, self.net.params);
        const scores = graph.at(try self.net.scoresOne(&graph, own, self.last, self.kept));
        self.last = choose.pick(scores.values[0..scores.cols], self.how, self.random, self.room);
        self.said += 1;
        self.room_left -= 1;
        return @intCast(self.last);
    }
};

test "a stream writes the same story as tell.fast, word by word" {
    const tell = @import("tell.zig");
    const gpts = @import("gpt.zig");
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();

    // A model small enough to run in a test, with weights that are the same both times.
    const options: gpts.Gpt.Options = .{ .words = 64, .size = 16, .heads = 2, .depth = 2 };
    var rolls: std.Random.DefaultPrng = .init(7);
    const net: gpts.Gpt = try .init(allocator, rolls.random(), options);
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    var kept: cache.Cache = try .init(allocator, options.depth * options.heads, run.length, options.size / options.heads);

    const start = [_]u16{ 1, 2, 3 };
    const how: choose.How = .{ .top = 8 };

    // The whole story at once, from a known seed.
    var one: std.Random.DefaultPrng = .init(99);
    const whole = try tell.fast(allocator, &scratch, &net, one.random(), .{ .how = how, .pieces = 6, .start = &start }, &kept);

    // The same story, a word at a time, from the same seed.
    var two: std.Random.DefaultPrng = .init(99);
    var stream = try Stream.init(allocator, &scratch, &net, &kept, two.random(), how, &start);
    var said: std.ArrayList(u16) = .empty;
    try said.appendSlice(allocator, &start);
    for (0..6) |_| try said.append(allocator, (try stream.word()).?);

    // Streaming is a different shape, not different arithmetic: the two stories have to be the same story.
    try std.testing.expectEqualSlices(u16, whole, said.items);
}

test "a stream stops when the model has no room left" {
    const gpts = @import("gpt.zig");
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    const options: gpts.Gpt.Options = .{ .words = 32, .size = 16, .heads = 2, .depth = 1 };
    var rolls: std.Random.DefaultPrng = .init(3);
    const net: gpts.Gpt = try .init(allocator, rolls.random(), options);
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    var kept: cache.Cache = try .init(allocator, options.depth * options.heads, run.length, options.size / options.heads);

    // An opening that leaves room for exactly two more pieces.
    const start = try allocator.alloc(u16, run.length - 2);
    @memset(start, 1);
    var rng: std.Random.DefaultPrng = .init(5);
    var stream = try Stream.init(allocator, &scratch, &net, &kept, rng.random(), .plain, start);
    try std.testing.expect(try stream.word() != null);
    try std.testing.expect(try stream.word() != null);
    // A third would read past what the model can hold, so the stream says it is finished instead.
    try std.testing.expectEqual(@as(?u16, null), try stream.word());
}
