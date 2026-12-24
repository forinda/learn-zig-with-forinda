//! neuro: a neural network from nothing. Step 8: sentences to learn from, a look at them, and a score to beat.

const std = @import("std");
const baseline = @import("baseline.zig");
const corpus = @import("corpus.zig");
const table = @import("table.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [1024]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};
    const arena = init.arena.allocator();
    var prng: std.Random.DefaultPrng = .init(1);
    const random = prng.random();

    // #region look
    var csv: std.Io.Writer.Allocating = .init(arena);
    try csv.writer.writeAll("sentence,word,tag,one\n");
    for (0..2000) |i| {
        const s = corpus.draw(random, false);
        for (s.words[0..s.len], s.tags[0..s.len]) |word, tag| {
            try csv.writer.print("{d},{s},{t},1\n", .{ i, corpus.vocabulary[word], tag });
        }
    }
    const words: table.Table = try .parse(arena, csv.written());
    try out.print("the first sentence, of {d} rows\n{f}\n", .{ words.rows, try words.take(arena, &.{ 0, 1, 2, 3, 4 }) });

    try out.writeAll("rows for each part of speech\n");
    const tags = try table.groupBy(arena, try words.text("tag"), try words.numbers("one"));
    for (tags.keys(), tags.values()) |tag, g| try out.print("{s:<12}{d:>6}\n", .{ tag, g.count });
    // #endregion look

    // #region baseline
    const counts = try baseline.count(arena, random, 2000);
    try out.writeAll("\n            noun  verb\n");
    for (corpus.vocabulary, 0..) |word, i| {
        if (!corpus.ambiguous(@intCast(i))) continue;
        const row = counts.row(i);
        try out.print("{s:<9}{d:>7}{d:>6}\n", .{ word, row[@backingInt(corpus.Tag.noun)], row[@backingInt(corpus.Tag.verb)] });
    }
    const s = baseline.score(counts, random, 2000);
    try out.print("\nbaseline: {d:.1}% of all words, {d:.1}% of the ambiguous ones\n", .{
        baseline.Score.percent(s.right, s.total), baseline.Score.percent(s.ambiguous_right, s.ambiguous_total),
    });
    // #endregion baseline
}

test {
    _ = corpus;
    _ = baseline;
    _ = table;
    _ = @import("net.zig");
    _ = @import("probability.zig");
    _ = @import("layer.zig");
    _ = @import("matrix.zig");
}
