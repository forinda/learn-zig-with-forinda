//! neuro: a neural network from nothing. Step 9: a tagger that beats the baseline.
//!
//!     neuro                                train it, and watch it improve
//!     neuro "the rider can climb"          then tag this sentence

const std = @import("std");
const baseline = @import("baseline.zig");
const corpus = @import("corpus.zig");
const tagger = @import("tagger.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [1024]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};
    const arena = init.arena.allocator();
    const args = try init.minimal.args.toSlice(arena);
    const text = if (args.len > 1) args[1] else "the rider can climb with that team";
    const sentence = tagger.read(text) catch |err| {
        try out.print("can't read \"{s}\": {t}\n", .{ text, err });
        return;
    };

    // #region train
    var prng: std.Random.DefaultPrng = .init(1);
    const random = prng.random();
    const model = try tagger.init(arena, random);
    try out.writeAll("sentences   loss   all words   ambiguous\n");
    var seen: usize = 0;
    for ([_]usize{ 0, 25, 50, 100, 200, 500, 2000 }) |goal| {
        const loss = if (goal > 0) tagger.train(model, random, goal - seen) else @log(@as(f64, corpus.tag_count));
        seen = goal;
        const s = tagger.score(model, random, 1000);
        try out.print("{d:>9}  {d:.3}  {d:>9.1}%  {d:>9.1}%\n", .{
            seen, loss, baseline.Score.percent(s.right, s.total), baseline.Score.percent(s.ambiguous_right, s.ambiguous_total),
        });
    }
    // #endregion train

    // #region tag
    try out.writeAll("\n");
    for (0..sentence.len) |i| {
        try out.print("{s}/{t} ", .{ corpus.vocabulary[sentence.words[i]], tagger.guess(model, sentence, i) });
    }
    // #endregion tag

    // #region alike
    try out.writeAll("\n\nhow alike the words' numbers are\n");
    for ([_][2][]const u8{ .{ "can", "will" }, .{ "rider", "team" }, .{ "climb", "sprint" }, .{ "climb", "rider" }, .{ "rider", "the" } }) |pair| {
        try out.print("{s:<6} {s:<6} {d:>5.2}\n", .{ pair[0], pair[1], model.similarity(corpus.find(pair[0]).?, corpus.find(pair[1]).?) });
    }
    // #endregion alike
}

test {
    _ = tagger;
    _ = corpus;
    _ = baseline;
    _ = @import("table.zig");
    _ = @import("net.zig");
    _ = @import("probability.zig");
    _ = @import("layer.zig");
    _ = @import("matrix.zig");
}
