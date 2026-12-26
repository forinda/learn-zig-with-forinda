//! ai: artificial intelligence from the ground up. Step 37: where the training time goes, and what each way of going
//! faster gives back. `zig build run` measures it all. `time`, `wide` and `threads` move until you press Ctrl+C.

const std = @import("std");
const crews = @import("crew.zig");
const graphs = @import("graph.zig");
const kernels = @import("kernels.zig");
const speed = @import("speed.zig");
const Gpt = @import("gpt.zig").Gpt;

pub fn main(init: std.process.Init) !void {
    var buffer: [8192]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const arena = init.arena.allocator();
    const args = try init.minimal.args.toSlice(arena);
    const Mode = enum { all, time, wide, threads };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("time, wide or threads\n");
    switch (mode) {
        .all => try all(init.io, arena, out),
        .time => try timeMode(init.io, arena, out),
        .wide => try wideMode(init.io, out),
        .threads => try threadsMode(init.io, arena, out),
    }
}

fn pause(io: std.Io, out: *std.Io.Writer, milliseconds: i64) !void {
    try out.flush();
    try io.sleep(.fromMilliseconds(milliseconds), .awake);
}

/// A network of the size stage 8 trains, and a batch of make-believe text to put through it.
const Bench = struct {
    net: Gpt,
    texts: [][]const u8,
    answers: [][]const usize,
    scratch: std.heap.ArenaAllocator,

    fn init(arena: std.mem.Allocator) !Bench {
        var prng: std.Random.DefaultPrng = .init(37);
        const net: Gpt = try .init(arena, prng.random(), speed.options);
        const texts, const answers = try speed.invent(arena, prng.random(), speed.batch);
        return .{ .net = net, .texts = texts, .answers = answers, .scratch = .init(std.heap.page_allocator) };
    }

    /// One batch, with the fastest first one thrown away so the measurement isn't about cold memory.
    fn run(bench: *Bench, io: std.Io, rounds: usize) !speed.Split {
        _ = try speed.once(io, &bench.scratch, &bench.net, bench.texts, bench.answers);
        var total: speed.Split = .{ .forward = 0, .backward = 0, .step = 0 };
        for (0..rounds) |_| {
            const one = try speed.once(io, &bench.scratch, &bench.net, bench.texts, bench.answers);
            total.forward += one.forward;
            total.backward += one.backward;
            total.step += one.step;
        }
        const many: f64 = @floatFromInt(rounds);
        return .{ .forward = total.forward / many, .backward = total.backward / many, .step = total.step / many };
    }
};

// #region all
fn all(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer) !void {
    var bench: Bench = try .init(arena);
    defer bench.scratch.deinit();
    var weights: usize = 0;
    for (bench.net.params) |param| weights += param.values.len;
    const adds = try speed.mulAdds(&bench.net, &bench.scratch, bench.texts, bench.answers);
    try out.print(
        "{d} words, {d} numbers a word, {d} blocks: {d} weights\na batch of {d} pieces of writing, {d} words each, asks for {d:.0} million multiply-adds\n\n",
        .{ speed.options.words, speed.options.size, speed.options.depth, weights, speed.batch, speed.length, @as(f64, @floatFromInt(adds)) / 1e6 },
    );

    try out.writeAll("one batch, in one thread, in milliseconds\n\nsoftmax  inner loops  forward  backward   step   batch\n");
    for ([_]bool{ false, true }) |once| for ([_]@TypeOf(kernels.way){ .plain, .wide }) |way| {
        graphs.softmax_once = once;
        kernels.way = way;
        const split = try bench.run(io, if (once) 3 else 1);
        try out.print("{s:>7}  {t:>11} {d:>8.0} {d:>9.0} {d:>6.0} {d:>7.0}\n", .{
            if (once) "once" else "per word",
            way,
            split.forward,
            split.backward,
            split.step,
            split.forward + split.backward + split.step,
        });
    };
    graphs.softmax_once = true;
    kernels.way = .wide;

    const cores = std.Thread.getCpuCount() catch 1;
    const alone = try bench.run(io, 3);
    const one = alone.forward + alone.backward + alone.step;
    try out.print(
        "\nthe same batch over several threads, each with its own graph and its own slopes ({d} threads on this machine)\n\nthreads   batch   speed-up   per thread   spawning and adding up alone\n{d:>7} {d:>7.0} {d:>10.2} {d:>12.0}% {d:>29.1} ms\n",
        .{ cores, 1, one, 1.0, 100.0, try speed.overhead(io, arena, &bench.net, 1) },
    );
    for ([_]usize{ 2, 3, 4, 6, 12 }) |many| {
        if (many > cores or speed.batch % many != 0) continue;
        const crew: crews.Crew(speed.Writing) = try .init(arena, many, bench.net.params);
        defer crew.deinit();
        _ = try speed.together(io, crew, &bench.net, bench.texts, bench.answers);
        var sum: f64 = 0;
        for (0..3) |_| sum += try speed.together(io, crew, &bench.net, bench.texts, bench.answers);
        const took = sum / 3;
        try out.print("{d:>7} {d:>7.0} {d:>10.2} {d:>12.0}% {d:>29.1} ms\n", .{
            many,
            took,
            one / took,
            100 * (one / took) / @as(f64, @floatFromInt(many)),
            try speed.overhead(io, arena, &bench.net, many),
        });
    }
}
// #endregion all

// #region time-mode
/// The three parts of a batch, as a bar each, with the two improvements switched on in turn.
fn timeMode(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer) !void {
    var bench: Bench = try .init(arena);
    defer bench.scratch.deinit();
    const ways = [_]struct { once: bool, way: @TypeOf(kernels.way), name: []const u8 }{
        .{ .once = false, .way = .plain, .name = "as it was" },
        .{ .once = true, .way = .plain, .name = "softmax once a row" },
        .{ .once = true, .way = .wide, .name = "and four numbers at a time" },
    };
    var found: [ways.len]speed.Split = undefined;
    var most: f64 = 1;
    while (true) {
        for (ways, 0..) |one, i| {
            graphs.softmax_once = one.once;
            kernels.way = one.way;
            found[i] = try bench.run(io, if (one.once) 3 else 1);
            most = @max(most, found[i].forward + found[i].backward + found[i].step);
            try out.writeAll("\x1b[2J\x1b[Hone batch, in one thread\n\n");
            for (ways[0 .. i + 1], found[0 .. i + 1]) |which, split| {
                const whole = split.forward + split.backward + split.step;
                try out.print("{s:<28}", .{which.name});
                for (0..@intFromFloat(@round(40 * whole / most))) |_| try out.writeAll("█");
                try out.print(" {d:.0} ms\n", .{whole});
                try out.print("{s:28}  forward {d:.0}, backward {d:.0}, step {d:.0}\n\n", .{ "", split.forward, split.backward, split.step });
            }
            try pause(io, out, 1200);
        }
        try pause(io, out, 2500);
    }
}
// #endregion time-mode

// #region wide-mode
/// One number at a time against four, on the loop that matters most.
fn wideMode(io: std.Io, out: *std.Io.Writer) !void {
    var at: usize = 0;
    while (true) {
        for ([_]usize{ 1, kernels.wide }) |lanes| {
            at = 0;
            while (at < 32) : (at += lanes) {
                try out.print("\x1b[2J\x1b[H{d} number{s} at a time\n\nout += v * in\n\n", .{ lanes, if (lanes == 1) "" else "s" });
                for (0..32) |i| {
                    const inside = i >= at and i < at + lanes;
                    try out.print("{s}{s}\x1b[0m", .{ if (inside) "\x1b[32m" else "", if (i < at) "█" else if (inside) "▓" else "░" });
                }
                try out.print("\n\n{d} of 32 done\n", .{@min(32, at + lanes)});
                try pause(io, out, if (lanes == 1) 90 else 260);
            }
            try pause(io, out, 900);
        }
    }
}
// #endregion wide-mode

// #region threads-mode
/// Helpers taking a share of the batch each, and what the clock says.
fn threadsMode(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer) !void {
    var bench: Bench = try .init(arena);
    defer bench.scratch.deinit();
    const cores = std.Thread.getCpuCount() catch 1;
    const alone = try bench.run(io, 2);
    const one = alone.forward + alone.backward + alone.step;
    while (true) {
        for ([_]usize{ 1, 2, 3, 4, 6, 12 }) |many| {
            if (many > cores or speed.batch % many != 0) continue;
            var took = one;
            if (many > 1) {
                const crew: crews.Crew(speed.Writing) = try .init(arena, many, bench.net.params);
                defer crew.deinit();
                _ = try speed.together(io, crew, &bench.net, bench.texts, bench.answers);
                took = try speed.together(io, crew, &bench.net, bench.texts, bench.answers);
            }
            try out.print("\x1b[2J\x1b[H{d} thread{s}, {d} pieces of writing each\n\n", .{ many, if (many == 1) "" else "s", speed.batch / many });
            for (0..many) |_| {
                for (0..speed.batch / many) |_| try out.writeAll("█");
                try out.writeAll("\n");
            }
            try out.print("\n{d:.0} ms, {d:.2} times as fast as one thread, {d:.0}% of ideal\n", .{ took, one / took, 100 * (one / took) / @as(f64, @floatFromInt(many)) });
            try pause(io, out, 1600);
        }
        try pause(io, out, 1500);
    }
}
// #endregion threads-mode

test {
    _ = @import("adjectives.zig");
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
