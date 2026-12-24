//! Writes sentences: from the last few words, a chance for each word to come next; pick one, and again.

const std = @import("std");
const corpus = @import("corpus.zig");
const Model = @import("model.zig").Model;
const probability = @import("probability.zig");

pub const max_context = 5;

// #region writer
pub const Writer = struct {
    model: Model,
    context: usize, // how many words back it sees, at most max_context

    pub fn init(arena: std.mem.Allocator, random: std.Random, context: usize) !Writer {
        std.debug.assert(context >= 1 and context <= max_context);
        return .{ .model = try .init(arena, random, context, corpus.vocabulary.len), .context = context };
    }

    /// The `context` words before place `i`, edges where the sentence hadn't started.
    fn before(w: Writer, s: corpus.Sentence, i: usize, buffer: *[max_context]u8) []const u8 {
        for (buffer[0..w.context], 0..) |*word, k| {
            word.* = s.at(@as(isize, @intCast(i + k)) - @as(isize, @intCast(w.context)));
        }
        return buffer[0..w.context];
    }
    // #endregion writer

    // #region train
    /// Learns from `n` training sentences: after each word, which came next, the edge at the end included.
    pub fn train(w: Writer, random: std.Random, n: usize) void {
        var buffer: [max_context]u8 = undefined;
        for (0..n) |i| {
            const s = corpus.draw(random, false);
            // Large steps first, small ones at the end, to settle rather than keep jumping.
            const rate = 0.05 * (1 - @as(f32, @floatFromInt(i)) / @as(f32, @floatFromInt(n)));
            for (0..s.len + 1) |at| _ = w.model.learn(w.before(s, at, &buffer), s.at(@intCast(at)), rate);
        }
    }
    // #endregion train

    // #region test-loss
    /// The mean loss for each next word of `n` held-out sentences.
    pub fn testLoss(w: Writer, random: std.Random, n: usize) f64 {
        var buffer: [max_context]u8 = undefined;
        var total: f64 = 0;
        var count: f64 = 0;
        for (0..n) |_| {
            const s = corpus.draw(random, true);
            for (0..s.len + 1) |at| {
                total += probability.loss(w.model.forward(w.before(s, at, &buffer)), s.at(@intCast(at)));
                count += 1;
            }
        }
        return total / count;
    }
    // #endregion test-loss

    // #region write
    /// One new sentence. It ends when the edge is picked, or at `longest` words.
    pub fn write(w: Writer, random: std.Random) corpus.Sentence {
        var buffer: [max_context]u8 = undefined;
        var s: corpus.Sentence = .{};
        while (s.len < corpus.longest) {
            const next = pick(w.model.forward(w.before(s, s.len, &buffer)), random.float(f32));
            if (next == corpus.edge) break;
            s.words[s.len] = next;
            s.len += 1;
        }
        return s;
    }
    // #endregion write
};

// #region pick
/// Picks a place in `chances` as often as its chance says: walk along them until `at` (0 to 1) is used up.
fn pick(chances: []const f32, at: f32) u8 {
    var left = at;
    for (chances, 0..) |chance, i| {
        left -= chance;
        if (left < 0) return @intCast(i);
    }
    return @intCast(chances.len - 1); // rounding can leave a crumb
}
// #endregion pick

// #region test
test "pick follows the chances" {
    const chances = [_]f32{ 0.5, 0.25, 0.25 };
    try std.testing.expectEqual(0, pick(&chances, 0));
    try std.testing.expectEqual(0, pick(&chances, 0.49));
    try std.testing.expectEqual(1, pick(&chances, 0.5));
    try std.testing.expectEqual(2, pick(&chances, 0.99));
    try std.testing.expectEqual(2, pick(&chances, 1));
}

test "more words of context write better sentences" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var prng: std.Random.DefaultPrng = .init(1);
    const random = prng.random();
    var allowed: [2]usize = @splat(0);
    for (&allowed, [_]usize{ 1, 5 }) |*count, context| {
        const w: Writer = try .init(arena.allocator(), random, context);
        w.train(random, 2000);
        for (0..200) |_| {
            const s = w.write(random);
            count.* += @intFromBool(corpus.allows(s.words[0..s.len]));
        }
    }
    try std.testing.expect(allowed[1] > 2 * allowed[0]);
}
// #endregion test
