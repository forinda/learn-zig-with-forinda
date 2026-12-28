//! ai: artificial intelligence from the ground up. Step 38: a training run that lasts hours. `zig build run` shows the
//! whole step. `rate`, `train` and `resume` move until you press Ctrl+C.

const std = @import("std");
const crews = @import("crew.zig");
const graphs = @import("graph.zig");
const run = @import("run.zig");
const stories = @import("stories.zig");
const Gpt = @import("gpt.zig").Gpt;

pub fn main(init: std.process.Init) !void {
    var buffer: [8192]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const arena = init.arena.allocator();
    const args = try init.minimal.args.toSlice(arena);
    const Mode = enum { all, time, rate, same, train, @"resume", jolt, check };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("time, rate, same, train, resume, jolt or check\n");
    switch (mode) {
        .all => try all(init.io, arena, out),
        .time => try timeMode(init.io, arena, out),
        .rate => try rateMode(init.io, out),
        .same => try sameMode(init.io, out),
        .train => try trainMode(init.io, arena, out, args),
        .@"resume" => try resumeMode(init.io, arena, out, args),
        .jolt => try joltMode(init.io, arena, out),
        .check => try checkMode(init.io, arena, out),
    }
}

fn pause(io: std.Io, out: *std.Io.Writer, milliseconds: i64) !void {
    try out.flush();
    try io.sleep(.fromMilliseconds(milliseconds), .awake);
}

/// The model, the stories, and a crew of helpers: everything a step needs.
const Run = struct {
    net: Gpt,
    train: []const u16,
    valid: []const u16,
    crew: crews.Crew(run.Share),
    reader: run.Reader,

    fn init(io: std.Io, arena: std.mem.Allocator, threads: usize, seed: u64) !Run {
        var rolls: std.Random.DefaultPrng = .init(seed);
        const net: Gpt = try .init(arena, rolls.random(), run.options);
        const train = try stories.load(io, arena, "data/train.bin");
        const valid = try stories.load(io, arena, "data/valid.bin");
        return .{
            .net = net,
            .train = train,
            .valid = valid,
            .crew = try .init(arena, threads, net.params),
            .reader = .init(train, seed),
        };
    }
};

fn weights(net: Gpt) usize {
    var sum: usize = 0;
    for (net.params) |param| sum += param.values.len;
    return sum;
}

fn missing(out: *std.Io.Writer, err: anyerror) !bool {
    if (err != error.FileNotFound) return err;
    try out.writeAll("data/train.bin isn't here. Run step 35's `prepare`, then link or copy train.bin,\n" ++
        "valid.bin and pieces.bin into a folder called data next to build.zig.\n");
    return true;
}

fn all(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer) !void {
    try rateMode(io, out);
    try out.writeAll("\n");
    try timeMode(io, arena, out);
}

// One step, timed, so a run's length can be worked out before starting it.
fn timeMode(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer) !void {
    var state = Run.init(io, arena, 6, 1) catch |err| {
        if (try missing(out, err)) return;
        return err;
    };
    try out.print("{d} weights, {d} pieces of training text, {d} to check against\n", .{
        weights(state.net), state.train.len, state.valid.len,
    });
    try out.print("a step is {d} windows of {d} words: {d} words\n\n", .{ run.batch, run.length, run.batch * run.length });
    const schedule: run.Schedule = .{ .steps = 1000 };
    try out.writeAll(" step   loss     rate    slopes   seconds\n");
    for (0..5) |at| {
        const did = try run.step(io, arena, &state.net, state.crew, &state.reader, schedule, at, 1);
        try out.print("{d:5}  {d:.3}  {e:.2}  {d:8.2}  {d:8.2}\n", .{ at, did.loss, did.rate, did.slopes, did.seconds });
        try out.flush();
    }
}

// The rate at every step of a 20,000-step run, as a drawing.
fn rateMode(io: std.Io, out: *std.Io.Writer) !void {
    const schedule: run.Schedule = .{ .steps = 20_000 };
    try out.writeAll("the rate over a run of 20,000 steps\n\n");
    const rows = 12;
    const columns = 60;
    var picture: [rows][columns]u8 = undefined;
    for (&picture) |*row| @memset(row, ' ');
    for (0..columns) |x| {
        const at = x * schedule.steps / columns;
        const rate = schedule.rate(at);
        const y = rows - 1 - @as(usize, @intFromFloat(@round((rows - 1) * rate / schedule.top)));
        picture[y][x] = '*';
    }
    for (picture, 0..) |row, y| {
        const top = schedule.top * @as(f64, @floatFromInt(rows - 1 - y)) / (rows - 1);
        try out.print("{e:8.1}  {s}\n", .{ top, row });
    }
    try out.print("{s:10}{d}{s:>58}\n", .{ "", 0, "20,000" });
    try pause(io, out, 10);
}

// The published 1.297 is a loss over 512 pieces. This is what it asks of a run over any other vocabulary.
fn sameMode(io: std.Io, out: *std.Io.Writer) !void {
    const published = 1.297;
    const theirs = run.bitsPerCharacter(published, 2.37);
    try out.print("the 260K model: {d:.3} nats a piece over 512 pieces, {d:.4} bits a character\n\n", .{ published, theirs });
    try out.writeAll("pieces   bytes a piece   the same reading, in nats a piece\n");
    for (run.cuttings) |cutting| {
        try out.print("{d:6}   {d:13.2}   {d:33.3}\n", .{ cutting.size, cutting.bytes, run.natsPerPiece(theirs, cutting.bytes) });
        try pause(io, out, 120);
    }
    try out.writeAll("\nSo this run, over 2,048 pieces, is aiming at 2.146, not 1.297.\n");
}

fn trainMode(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer, args: []const []const u8) !void {
    const steps = if (args.len > 2) try std.fmt.parseInt(usize, args[2], 10) else 2000;
    var state = Run.init(io, arena, 6, 1) catch |err| {
        if (try missing(out, err)) return;
        return err;
    };
    try loop(io, arena, out, &state, .{ .steps = steps }, 0, steps);
}

fn resumeMode(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer, args: []const []const u8) !void {
    const steps = if (args.len > 2) try std.fmt.parseInt(usize, args[2], 10) else 2000;
    var state = Run.init(io, arena, 6, 1) catch |err| {
        if (try missing(out, err)) return;
        return err;
    };
    const mark = run.load(io, arena, "run.net", &state.net, .everything) catch |err| {
        if (err == error.FileNotFound) {
            try out.writeAll("run.net isn't here: `train` writes it.\n");
            return;
        }
        return err;
    };
    // The reader is wound forward to where it was, so the run carries on with windows it hasn't seen.
    state.reader = .init(state.train, mark.seed);
    var scratch: std.heap.ArenaAllocator = .init(arena);
    defer scratch.deinit();
    for (0..mark.step * (run.batch)) |_| {
        _ = try state.reader.next(scratch.allocator());
        _ = scratch.reset(.retain_capacity); // the window is thrown away; only the reader's place in it is wanted
    }
    try out.print("carrying on from step {d}, where the loss was {d:.3}\n\n", .{ mark.step, mark.loss });
    try loop(io, arena, out, &state, .{ .steps = steps }, mark.step, steps);
}

fn loop(
    io: std.Io,
    arena: std.mem.Allocator,
    out: *std.Io.Writer,
    state: *Run,
    schedule: run.Schedule,
    from: usize,
    steps: usize,
) !void {
    try out.print("{d} weights, a step of {d} windows of {d} words, {d} helpers\n\n", .{
        weights(state.net), run.batch, run.length, state.crew.helpers.len,
    });
    try out.writeAll(" step   loss     rate    slopes   seconds\n");
    var at = from;
    while (at < steps) : (at += 1) {
        const did = try run.step(io, arena, &state.net, state.crew, &state.reader, schedule, at, 1);
        if (at % 10 == 0 or at + 1 == steps) {
            try out.print("{d:5}  {d:.3}  {e:.2}  {d:8.2}  {d:8.2}\n", .{ at, did.loss, did.rate, did.slopes, did.seconds });
            try out.flush();
        }
        if ((at + 1) % 200 == 0 or at + 1 == steps) {
            try run.save(io, "run.net", state.net, .{ .step = at + 1, .seed = 1, .count = state.net.optimizer.count, .loss = did.loss });
        }
    }
}

// What a checkpoint without Adam's averages costs: the same weights, carried on both ways, side by side.
fn joltMode(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer) !void {
    var losses: [2][12]f64 = undefined;
    for ([_]run.Keep{ .everything, .weights_only }, 0..) |keep, which| {
        var state = Run.init(io, arena, 6, 1) catch |err| {
            if (try missing(out, err)) return;
            return err;
        };
        const mark = run.load(io, arena, "run.net", &state.net, keep) catch |err| {
            if (err == error.FileNotFound) {
                try out.writeAll("run.net isn't here: `train` writes it.\n");
                return;
            }
            return err;
        };
        var scratch: std.heap.ArenaAllocator = .init(arena);
        defer scratch.deinit();
        state.reader = .init(state.train, mark.seed);
        for (0..mark.step * run.batch) |_| {
            _ = try state.reader.next(scratch.allocator());
            _ = scratch.reset(.retain_capacity); // as above: replayed only to move the reader on
        }
        const schedule: run.Schedule = .{ .steps = 60_000 };
        for (&losses[which]) |*loss| {
            const did = try run.step(io, arena, &state.net, state.crew, &state.reader, schedule, mark.step, 1);
            loss.* = did.loss;
        }
        if (which == 0) try out.print("carrying on from step {d}, where the loss was {d:.4}\n\n", .{ mark.step, mark.loss });
    }
    try out.writeAll("step   everything   weights only\n");
    for (losses[0], losses[1], 0..) |whole, bare, i| {
        try out.print("{d:4}    {d:9.4}      {d:9.4}\n", .{ i + 1, whole, bare });
    }
}

fn checkMode(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer) !void {
    var state = Run.init(io, arena, 6, 1) catch |err| {
        if (try missing(out, err)) return;
        return err;
    };
    const mark = run.load(io, arena, "run.net", &state.net, .everything) catch |err| {
        if (err == error.FileNotFound) {
            try out.writeAll("run.net isn't here: `train` writes it.\n");
            return;
        }
        return err;
    };
    const loss = try run.check(arena, &state.net, state.valid, 40);
    try out.print("at step {d}: {d:.4} nats a piece on text it never learned from\n", .{ mark.step, loss });
    try out.print("{d:.4} bits a character, at 3.92 bytes a piece\n", .{run.bitsPerCharacter(loss, 3.92)});
}

test {
    _ = @import("adjectives.zig");
    _ = @import("run.zig");
    _ = @import("kernels.zig");
    _ = @import("speed.zig");
    _ = @import("order.zig");
    _ = @import("stories.zig");
    _ = @import("gpt.zig");
    _ = @import("block.zig");
    _ = @import("places.zig");
    _ = @import("sentences.zig");
    _ = @import("heads.zig");
    _ = @import("attention.zig");
    _ = @import("memory.zig");
    _ = @import("recall.zig");
    _ = @import("agama.zig");
    _ = @import("bayes.zig");
    _ = @import("confidence.zig");
    _ = @import("crew.zig");
    _ = @import("curve.zig");
    _ = @import("deep.zig");
    _ = @import("derivative.zig");
    _ = @import("digits.zig");
    _ = @import("eigen.zig");
    _ = @import("filters.zig");
    _ = @import("functions.zig");
    _ = @import("gradient.zig");
    _ = @import("graph.zig");
    _ = @import("integral.zig");
    _ = @import("likelihood.zig");
    _ = @import("logistic.zig");
    _ = @import("mail.zig");
    _ = @import("matrix.zig");
    _ = @import("mistakes.zig");
    _ = @import("network.zig");
    _ = @import("optimizer.zig");
    _ = @import("own.zig");
    _ = @import("photos.zig");
    _ = @import("plot.zig");
    _ = @import("rare.zig");
    _ = @import("regression.zig");
    _ = @import("sample.zig");
    _ = @import("sight.zig");
    _ = @import("split.zig");
    _ = @import("steady.zig");
    _ = @import("taylor.zig");
    _ = @import("tokens.zig");
    _ = @import("training.zig");
    _ = @import("tree.zig");
    _ = @import("words.zig");
}
