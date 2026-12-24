//! neuro: a neural network from nothing. Step 10: a writer of sentences.
//!
//!     neuro                                train a writer, and let it write
//!     neuro compare                        writers that see 1, 2, 3 and 5 words back
//!     neuro tag "the rider can climb"      train the tagger, and tag this sentence

const std = @import("std");
const corpus = @import("corpus.zig");
const tagger = @import("tagger.zig");
const Writer = @import("writer.zig").Writer;

pub fn main(init: std.process.Init) !void {
    var buffer: [1024]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};
    const arena = init.arena.allocator();
    const args = try init.minimal.args.toSlice(arena);
    var prng: std.Random.DefaultPrng = .init(1);
    const random = prng.random();

    if (args.len == 1) {
        try write(arena, random, out);
    } else if (args.len == 2 and std.mem.eql(u8, args[1], "compare")) {
        try compare(arena, random, out);
    } else if (args.len == 3 and std.mem.eql(u8, args[1], "tag")) {
        try tag(arena, random, out, args[2]);
    } else {
        try out.writeAll("usage: neuro | neuro compare | neuro tag \"<sentence>\"\n");
    }
}

// #region write
fn write(arena: std.mem.Allocator, random: std.Random, out: *std.Io.Writer) !void {
    const writer: Writer = try .init(arena, random, 5);
    writer.train(random, 10_000);
    for (0..8) |_| {
        const s = writer.write(random);
        for (s.words[0..s.len]) |word| try out.print("{s} ", .{corpus.vocabulary[word]});
        try out.writeAll(if (corpus.allows(s.words[0..s.len])) "\n" else "  (not a sentence)\n");
    }
}
// #endregion write

// #region compare
fn compare(arena: std.mem.Allocator, random: std.Random, out: *std.Io.Writer) !void {
    try out.writeAll("words back   loss   choices   sentences the grammar allows\n");
    for ([_]usize{ 1, 2, 3, 5 }) |context| {
        const writer: Writer = try .init(arena, random, context);
        writer.train(random, 10_000);
        var allowed: usize = 0;
        for (0..1000) |_| {
            const s = writer.write(random);
            allowed += @intFromBool(corpus.allows(s.words[0..s.len]));
        }
        const loss = writer.testLoss(random, 1000);
        try out.print("{d:>10}  {d:.3}  {d:>8.2}  {d:>5} of 1000\n", .{ context, loss, @exp(loss), allowed });
    }
    try out.print("the grammar  {d:.3}  {d:>7.2}\n", .{ corpus.floor(), @exp(corpus.floor()) });
}
// #endregion compare

fn tag(arena: std.mem.Allocator, random: std.Random, out: *std.Io.Writer, text: []const u8) !void {
    const sentence = tagger.read(text) catch |err| return out.print("can't read \"{s}\": {t}\n", .{ text, err });
    const model = try tagger.init(arena, random);
    _ = tagger.train(model, random, 2000);
    for (0..sentence.len) |i| {
        try out.print("{s}/{t} ", .{ corpus.vocabulary[sentence.words[i]], tagger.guess(model, sentence, i) });
    }
    try out.writeAll("\n");
}

test {
    _ = @import("writer.zig");
    _ = tagger;
    _ = corpus;
    _ = @import("baseline.zig");
    _ = @import("table.zig");
    _ = @import("net.zig");
    _ = @import("probability.zig");
    _ = @import("layer.zig");
    _ = @import("matrix.zig");
}
