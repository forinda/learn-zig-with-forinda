//! ai: artificial intelligence from the ground up. Step 39: choosing the next word well. `zig build run` shows the
//! whole step. `rate`, `train` and `resume` move until you press Ctrl+C.

const std = @import("std");
const crews = @import("crew.zig");
const graphs = @import("graph.zig");
const run = @import("run.zig");
const cache = @import("cache.zig");
const confidence = @import("confidence.zig");
const lora = @import("lora.zig");
const prefer = @import("prefer.zig");
const quant = @import("quant.zig");
const judge = @import("judge.zig");
const serve = @import("serve.zig");
const streams = @import("stream.zig");
const instruct = @import("instruct.zig");
const stories = @import("stories.zig");
const choose = @import("choose.zig");
const tell = @import("tell.zig");
const tokens = @import("tokens.zig");
const speed = @import("speed.zig");
const sentences = @import("sentences.zig");
const Graph = @import("graph.zig").Graph;
const Gpt = @import("gpt.zig").Gpt;

pub fn main(init: std.process.Init) !void {
    var buffer: [8192]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const arena = init.arena.allocator();
    const args = try init.minimal.args.toSlice(arena);
    const Mode = enum { all, time, rate, same, train, @"resume", jolt, check, write, heat, field, steady, row, kept, speed, grow, pairs, tune, obey, adapters, lift, choosing, teach, levels, squash, parts, shrunk, guide, judges, best, listen, waiting };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("time, rate, same, train, resume, jolt, check, write, heat, field, steady, row, kept, speed, grow, pairs, tune, obey, adapters, lift, choosing or teach\n");
    switch (mode) {
        .all => try all(init.io, arena, out),
        .time => try timeMode(init.io, arena, out),
        .rate => try rateMode(init.io, out),
        .same => try sameMode(init.io, out),
        .train => try trainMode(init.io, arena, out, args),
        .@"resume" => try resumeMode(init.io, arena, out, args),
        .jolt => try joltMode(init.io, arena, out),
        .check => try checkMode(init.io, arena, out),
        .write => try writeMode(init.io, arena, out),
        .heat => try heatMode(init.io, arena, out),
        .field => try fieldMode(init.io, arena, out),
        .steady => try steadyMode(init.io, arena, out),
        .row => try rowMode(init.io, arena, out),
        .kept => try keptMode(init.io, arena, out),
        .speed => try speedMode(init.io, arena, out),
        .grow => try growMode(init.io, arena, out),
        .pairs => try pairsMode(init.io, arena, out),
        .tune => try tuneMode(init.io, arena, out, args),
        .obey => try obeyMode(init.io, arena, out),
        .adapters => try adaptersMode(init.io, arena, out, args),
        .lift => try liftMode(init.io, arena, out, args),
        .choosing => try choosingMode(init.io, arena, out),
        .teach => try teachMode(init.io, arena, out, args),
        .levels => try levelsMode(out),
        .squash => try squashMode(init.io, arena, out, args),
        .parts => try partsMode(init.io, arena, out),
        .shrunk => try shrunkMode(init.io, arena, out),
        .guide => try guideMode(out),
        .judges => try judgesMode(init.io, arena, out),
        .best => try bestMode(init.io, arena, out),
        .listen => try listenMode(init.io, arena, out, args),
        .waiting => try waitingMode(init.io, arena, out, args),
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

/// The model and its tokenizer, loaded from the checkpoint: every writing mode below starts here.
const Teller = struct {
    state: Run,
    tokenizer: tokens.Tokenizer,
    scratch: std.heap.ArenaAllocator,
    start: []const u16,
    step: usize,

    fn init(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer, from: []const u8) !?Teller {
        var state = Run.init(io, arena, 6, 1) catch |err| {
            if (try missing(out, err)) return null;
            return err;
        };
        const mark = run.load(io, arena, "run.net", &state.net, .everything) catch |err| {
            if (err == error.FileNotFound) {
                try out.writeAll("run.net isn't here: `train` writes it.\n");
                return null;
            }
            return err;
        };
        const tokenizer = try stories.loadTokenizer(io, arena, "data/pieces.bin");
        return .{
            .state = state,
            .tokenizer = tokenizer,
            .scratch = .init(arena),
            .start = try tokenizer.encode(arena, from),
            .step = mark.step,
        };
    }

    fn say(teller: *Teller, arena: std.mem.Allocator, out: *std.Io.Writer, seed: u64, how: choose.How, pieces: usize) ![]const u16 {
        var rolls: std.Random.DefaultPrng = .init(seed);
        const story = try tell.tell(arena, &teller.scratch, &teller.state.net, rolls.random(), .{
            .how = how,
            .pieces = pieces,
            .start = teller.start,
        });
        try out.print("{s}\n", .{try tell.text(arena, teller.tokenizer, story)});
        try out.flush();
        return story;
    }
};

const opening = "Once upon a time";

/// One story each way, side by side.
fn writeMode(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer) !void {
    var teller = (try Teller.init(io, arena, out, opening)) orelse return;
    try out.print("the model at step {d}, writing from \"{s}\"\n\n", .{ teller.step, opening });
    const ways = [_]struct { name: []const u8, how: choose.How }{
        .{ .name = "every word (what we had)", .how = .plain },
        .{ .name = "heat 0.8", .how = .{ .heat = 0.8 } },
        .{ .name = "top-k, k = 40", .how = .{ .top = 40 } },
        .{ .name = "top-p, p = 0.9", .how = .{ .nucleus = 0.9 } },
    };
    for (ways) |way| {
        try out.print("--- {s}\n", .{way.name});
        _ = try teller.say(arena, out, 11, way.how, 60);
        try out.writeAll("\n");
    }
}

/// The knob, turned from cold to hot.
fn heatMode(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer) !void {
    var teller = (try Teller.init(io, arena, out, opening)) orelse return;
    try out.print("the model at step {d}: the same seed, the heat turned up\n\n", .{teller.step});
    for ([_]f64{ 0.1, 0.5, 0.8, 1.0, 1.5, 2.0 }) |heat| {
        try out.print("--- heat {d:.1}\n", .{heat});
        _ = try teller.say(arena, out, 11, .{ .heat = heat }, 48);
        try out.writeAll("\n");
    }
}

/// How many words each way leaves standing, and how much of the chance the crumbs hold.
fn fieldMode(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer) !void {
    var teller = (try Teller.init(io, arena, out, opening)) orelse return;
    var rolls: std.Random.DefaultPrng = .init(11);
    const story = try tell.tell(arena, &teller.scratch, &teller.state.net, rolls.random(), .{
        .how = .{ .nucleus = 0.9 },
        .pieces = 40,
        .start = teller.start,
    });

    // Walk the finished story again and measure the field the model offered at each place.
    // One chance for each word: `shares` writes as many as it is given scores, and walks the two together, so a
    // row twice the size is a length it refuses. Only `choose.pick` needs the doubled workspace.
    const room = try arena.alloc(f64, run.options.words);
    try out.print("the model at step {d}, over {d} places\n\n", .{ teller.step, story.len - teller.start.len });
    try out.writeAll("  place  top word   top-p 0.9 keeps   the tail (2,048 - 40) holds\n");
    var tail_total: f64 = 0;
    var kept_total: f64 = 0;
    var places: f64 = 0;
    for (teller.start.len..story.len) |at| {
        defer _ = teller.scratch.reset(.retain_capacity);
        var graph: Graph = .{ .arena = teller.scratch.allocator() };
        const own = try sentences.leaves(&graph, teller.state.net.params);
        const seen = story[0..at][story[0..at].len -| run.length ..];
        const row = graph.at(try teller.state.net.scores(&graph, own, seen));
        const last = row.values[(seen.len - 1) * row.cols ..][0..row.cols];

        graphs.shares(last, room);
        var sorted = try arena.dupe(f64, room);
        std.mem.sort(f64, sorted, {}, std.sort.desc(f64));
        var kept: usize = 0;
        var mass: f64 = 0;
        while (kept < sorted.len and mass < 0.9) : (kept += 1) mass += sorted[kept];
        var tail: f64 = 0;
        for (sorted[40..]) |chance| tail += chance;

        if (places < 8) try out.print("  {d:5}  {d:.3}      {d:5} words      {d:.3}\n", .{ at, sorted[0], kept, tail });
        tail_total += tail;
        kept_total += @floatFromInt(kept);
        places += 1;
    }
    try out.print("\nover all {d:.0} places: top-p 0.9 keeps {d:.1} words on average,\n", .{ places, kept_total / places });
    try out.print("and the 2,008 words outside the top 40 hold {d:.3} of the chance between them\n", .{tail_total / places});
}

/// The check from the plan: heat near 0 writes the same story every time, whatever the roll.
fn steadyMode(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer) !void {
    var teller = (try Teller.init(io, arena, out, opening)) orelse return;
    try out.print("the model at step {d}: six seeds, heat 0.01\n\n", .{teller.step});
    var first: []const u16 = &.{};
    var all_same = true;
    for ([_]u64{ 1, 2, 3, 4, 5, 6 }) |seed| {
        var rolls: std.Random.DefaultPrng = .init(seed);
        const story = try tell.tell(arena, &teller.scratch, &teller.state.net, rolls.random(), .{
            .how = .{ .heat = 0.01 },
            .pieces = 40,
            .start = teller.start,
        });
        if (seed == 1) first = story else all_same = all_same and tell.same(first, story);
        try out.print("  seed {d}: {s}\n", .{ seed, if (seed == 1) "the story below" else if (tell.same(first, story)) "the same, piece for piece" else "DIFFERENT" });
    }
    try out.print("\n{s}\n\n", .{try tell.text(arena, teller.tokenizer, first)});
    try out.print("all six the same: {}\n\n", .{all_same});

    try out.writeAll("and at heat 1, for contrast:\n");
    var differ: usize = 0;
    var warm_first: []const u16 = &.{};
    for ([_]u64{ 1, 2, 3, 4, 5, 6 }) |seed| {
        var rolls: std.Random.DefaultPrng = .init(seed);
        const story = try tell.tell(arena, &teller.scratch, &teller.state.net, rolls.random(), .{
            .how = .{ .heat = 1 },
            .pieces = 40,
            .start = teller.start,
        });
        if (seed == 1) warm_first = story else differ += @intFromBool(!tell.same(warm_first, story));
    }
    try out.print("  {d} of the other 5 differ from the first\n", .{differ});
}

/// One place's scores: the pieces the model offers after "Once upon a time there was a little", for the drawings.
fn rowMode(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer) !void {
    var teller = (try Teller.init(io, arena, out, "Once upon a time there was a little")) orelse return;
    var graph: Graph = .{ .arena = teller.scratch.allocator() };
    const own = try sentences.leaves(&graph, teller.state.net.params);
    const row = graph.at(try teller.state.net.scores(&graph, own, teller.start));
    const last = row.values[(teller.start.len - 1) * row.cols ..][0..row.cols];

    const chances = try arena.alloc(f64, last.len);
    graphs.shares(last, chances);
    const order = try arena.alloc(usize, last.len);
    for (order, 0..) |*at, i| at.* = i;
    const By = struct {
        fn less(c: []const f64, a: usize, b: usize) bool { return c[a] > c[b]; }
    };
    std.mem.sort(usize, order, @as([]const f64, chances), By.less);

    try out.print("after \"Once upon a time there was a little\", at step {d}\n\n", .{teller.step});
    try out.writeAll("  piece                 score     share\n");
    var running: f64 = 0;
    for (order[0..14]) |at| {
        running += chances[at];
        const word = try tell.text(arena, teller.tokenizer, &.{@intCast(at)});
        try out.print("  {s:<20} {d:7.3}   {d:.4}   (running {d:.4})\n", .{ word, last[at], chances[at], running });
    }
    var tail: f64 = 0;
    for (order[40..]) |at| tail += chances[at];
    try out.print("\n  the 2,008 pieces past the top 40 hold {d:.4} between them\n", .{tail});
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

/// The check from the plan: the store must give back the very same story, or it is not a cache but a different model.
fn keptMode(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer) !void {
    var teller = (try Teller.init(io, arena, out, opening)) orelse return;
    var store = try teller.state.net.store(arena, run.length);
    try out.print("the model at step {d}: the same seed, told both ways\n\n", .{teller.step});

    var all_same = true;
    for ([_]choose.How{ .plain, .{ .heat = 0.8 }, .{ .top = 40 }, .{ .nucleus = 0.9 } }) |how| {
        var slow_rolls: std.Random.DefaultPrng = .init(7);
        const slow = try tell.tell(arena, &teller.scratch, &teller.state.net, slow_rolls.random(), .{
            .how = how, .pieces = 50, .start = teller.start,
        });
        var fast_rolls: std.Random.DefaultPrng = .init(7);
        const fast = try tell.fast(arena, &teller.scratch, &teller.state.net, fast_rolls.random(), .{
            .how = how, .pieces = 50, .start = teller.start,
        }, &store);
        const match = tell.same(slow, fast);
        all_same = all_same and match;
        try out.print("  {s:<14} {s}\n", .{ name(how), if (match) "the same, piece for piece" else "DIFFERENT" });
    }
    try out.print("\nevery way the same: {}\n\n", .{all_same});

    var rolls: std.Random.DefaultPrng = .init(7);
    const story = try tell.fast(arena, &teller.scratch, &teller.state.net, rolls.random(), .{
        .how = .{ .nucleus = 0.9 }, .pieces = 50, .start = teller.start,
    }, &store);
    try out.print("{s}\n", .{try tell.text(arena, teller.tokenizer, story)});
}

/// The same story both ways, timed.
fn speedMode(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer) !void {
    var teller = (try Teller.init(io, arena, out, opening)) orelse return;
    var store = try teller.state.net.store(arena, run.length);
    try out.print("the model at step {d}: {d} pieces, nucleus 0.9, the same seed\n\n", .{ teller.step, 50 });

    // A warm-up, so the first story timed is not also the first one read.
    {
        var warm: std.Random.DefaultPrng = .init(1);
        _ = try tell.fast(arena, &teller.scratch, &teller.state.net, warm.random(), .{
            .how = .{ .nucleus = 0.9 }, .pieces = 10, .start = teller.start,
        }, &store);
    }

    var slow_rolls: std.Random.DefaultPrng = .init(7);
    var clock: std.Io.Timestamp = .now(io, .awake);
    const slow = try tell.tell(arena, &teller.scratch, &teller.state.net, slow_rolls.random(), .{
        .how = .{ .nucleus = 0.9 }, .pieces = 50, .start = teller.start,
    });
    const without = speed.since(io, clock);

    var fast_rolls: std.Random.DefaultPrng = .init(7);
    clock = .now(io, .awake);
    const fast = try tell.fast(arena, &teller.scratch, &teller.state.net, fast_rolls.random(), .{
        .how = .{ .nucleus = 0.9 }, .pieces = 50, .start = teller.start,
    }, &store);
    const with = speed.since(io, clock);

    try out.print("  reading it all again   {d:>8.1} ms\n", .{without});
    try out.print("  from the store         {d:>8.1} ms\n", .{with});
    try out.print("  faster by              {d:>8.2}x\n\n", .{without / with});
    try out.print("  the same story: {}\n", .{tell.same(slow, fast)});
    const held = store.numbers();
    try out.print("  the store holds {d} numbers, {d:.1} KB\n\n", .{ held, @as(f64, @floatFromInt(held * @sizeOf(f64))) / 1024 });

    // A whole story gains less than one piece does, so where does the rest of the time go? Measured, not guessed.
    var leaves: f64 = 0;
    var model: f64 = 0;
    var picking: f64 = 0;
    {
        store.clear();
        var rolls: std.Random.DefaultPrng = .init(7);
        const room = try arena.alloc(f64, 2 * run.options.words); // the chances, and room to put them in order
        var next: usize = teller.start[teller.start.len - 1];
        for (teller.start[0 .. teller.start.len - 1]) |piece| {
            defer _ = teller.scratch.reset(.retain_capacity);
            var graph: graphs.Graph = .{ .arena = teller.scratch.allocator() };
            _ = try teller.state.net.scoresOne(&graph, try sentences.leaves(&graph, teller.state.net.params), piece, &store);
        }
        for (0..50) |_| {
            defer _ = teller.scratch.reset(.retain_capacity);
            var graph: graphs.Graph = .{ .arena = teller.scratch.allocator() };

            var part: std.Io.Timestamp = .now(io, .awake);
            const own = try sentences.leaves(&graph, teller.state.net.params);
            leaves += speed.since(io, part);

            part = .now(io, .awake);
            const scores = graph.at(try teller.state.net.scoresOne(&graph, own, next, &store));
            model += speed.since(io, part);

            part = .now(io, .awake);
            next = choose.pick(scores.values[0..scores.cols], .{ .nucleus = 0.9 }, rolls.random(), room);
            picking += speed.since(io, part);
        }
    }
    try out.writeAll("  where the 50 pieces from the store went:\n");
    try out.print("    wrapping the weights   {d:>8.1} ms\n", .{leaves});
    try out.print("    the model itself       {d:>8.1} ms\n", .{model});
    try out.print("    choosing the piece     {d:>8.1} ms\n", .{picking});
}

/// Where the saving comes from: the cost of one more piece, as the story gets longer.
///
/// One measurement of this is worth nothing: the first is always slow, and any of them can be interrupted. So each
/// length is measured `tries` times and the fastest is kept, which is the one least disturbed by everything else on
/// the machine.
fn growMode(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer) !void {
    var teller = (try Teller.init(io, arena, out, opening)) orelse return;
    var store = try teller.state.net.store(arena, run.length);
    const tries = 5;
    try out.print("the model at step {d}: how long one more piece takes, best of {d}\n\n", .{ teller.step, tries });

    // A warm-up, so the first length measured is not also the first time anything is read.
    {
        var rolls: std.Random.DefaultPrng = .init(7);
        _ = try tell.fast(arena, &teller.scratch, &teller.state.net, rolls.random(), .{
            .how = .{ .nucleus = 0.9 }, .pieces = 10, .start = teller.start,
        }, &store);
    }

    try out.writeAll("  story so far   reading it all again   from the store   faster by\n");
    for ([_]usize{ 10, 20, 40, 80, 120 }) |sofar| {
        var rolls: std.Random.DefaultPrng = .init(7);
        const built = try tell.fast(arena, &teller.scratch, &teller.state.net, rolls.random(), .{
            .how = .{ .nucleus = 0.9 }, .pieces = sofar - teller.start.len, .start = teller.start,
        }, &store);

        var again: f64 = std.math.inf(f64);
        var one: f64 = std.math.inf(f64);
        for (0..tries) |_| {
            // One more piece the old way: the whole story read again.
            var clock: std.Io.Timestamp = .now(io, .awake);
            {
                defer _ = teller.scratch.reset(.retain_capacity);
                var graph: graphs.Graph = .{ .arena = teller.scratch.allocator() };
                const own = try sentences.leaves(&graph, teller.state.net.params);
                _ = try teller.state.net.scores(&graph, own, built);
            }
            again = @min(again, speed.since(io, clock));

            // One more piece from the store, which already holds the story. `used` goes back, so each try is the same.
            const was = store.used;
            clock = .now(io, .awake);
            {
                defer _ = teller.scratch.reset(.retain_capacity);
                var graph: graphs.Graph = .{ .arena = teller.scratch.allocator() };
                const own = try sentences.leaves(&graph, teller.state.net.params);
                _ = try teller.state.net.scoresOne(&graph, own, built[built.len - 1], &store);
            }
            one = @min(one, speed.since(io, clock));
            store.used = was;
        }
        try out.print("  {d:>10}   {d:>18.2} ms   {d:>12.2} ms   {d:>8.1}x\n", .{ sofar, again, one, again / one });
    }
    try out.writeAll("\n  the left column grows with the story; the right one barely moves\n");
}

/// What a way of choosing is called, for a table.
fn name(how: choose.How) []const u8 {
    return switch (how) {
        .plain => "every word",
        .heat => "heat 0.8",
        .top => "top-k 40",
        .nucleus => "top-p 0.9",
    };
}

/// The piece of each thing an instruction can ask for, and the examples made from the stories.
const Lessons = struct {
    pairs: []const instruct.Pair,
    held: []const instruct.Pair,
    wanted: []u16,
    tokenizer: tokens.Tokenizer,

    fn init(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer, most: usize) !?Lessons {
        const pieces = stories.load(io, arena, "data/train.bin") catch |err| {
            if (try missing(out, err)) return null;
            return err;
        };
        const tokenizer = try stories.loadTokenizer(io, arena, "data/pieces.bin");
        const wanted = try arena.alloc(u16, instruct.things.len);
        try instruct.pieceOf(arena, tokenizer, wanted);

        const split = try instruct.split(arena, pieces, most);
        const made = try instruct.make(arena, tokenizer, split, wanted, 40);
        if (made.len < 20) {
            try out.print("only {d} examples from {d} stories: too few to tune on.\n", .{ made.len, split.len });
            return null;
        }
        // The last tenth is held back, so the loss can be read on examples the tuning never learned from.
        const keep = made.len - made.len / 10;
        return .{ .pairs = made[0..keep], .held = made[keep..], .wanted = wanted, .tokenizer = tokenizer };
    }
};

/// What the examples look like: the instruction, where the scoring starts, and the answer.
fn pairsMode(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer) !void {
    const lessons = (try Lessons.init(io, arena, out, 20_000)) orelse return;
    try out.print("{d} examples from 20,000 stories, {d} held back\n", .{ lessons.pairs.len, lessons.held.len });
    try out.flush();

    var counts: [instruct.things.len]usize = @splat(0);
    for (lessons.pairs) |pair| {
        for (lessons.wanted, 0..) |piece, which| {
            if (std.mem.indexOfScalar(u16, pair.text, piece) != null) counts[which] += 1;
        }
    }
    try out.writeAll("\n  what they ask for:\n");
    for (instruct.things, counts) |thing, count| try out.print("    {s:<8} {d:>5}\n", .{ thing, count });

    try out.writeAll("\n  two of them, with | where the scoring starts:\n\n");
    for (lessons.pairs[0..2]) |pair| {
        try out.writeAll("    ");
        try lessons.tokenizer.decode(out, pair.text[0..pair.from]);
        try out.writeAll(" | ");
        try lessons.tokenizer.decode(out, pair.text[pair.from..@min(pair.from + 40, pair.text.len)]);
        try out.writeAll("\n\n");
    }
    try out.print("  every example is {d} pieces; the instruction is read, and {d} to {d} pieces are scored\n", .{
        run.length, run.length - lessons.pairs[0].from, run.length,
    });
}

/// Going on training, with the instruction read and the answer scored.
fn tuneMode(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer, args: []const []const u8) !void {
    const steps = if (args.len > 2) try std.fmt.parseInt(usize, args[2], 10) else 300;
    const lessons = (try Lessons.init(io, arena, out, 60_000)) orelse return;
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
    try out.print("tuning the model from step {d} on {d} examples, {d} steps\n", .{ mark.step, lessons.pairs.len, steps });

    const crew = try crews.Crew(instruct.Share).init(arena, 6, state.net.params);

    const before = try instruct.checkPairs(arena, &state.net, lessons.held, 40);
    const stories_before = try run.check(arena, &state.net, state.valid, 40);
    try out.print("\n  before: {d:.4} on held-back instructions, {d:.4} on plain stories\n\n", .{ before, stories_before });

    // A tenth of the training rate, warmed up and brought down: the model already knows the language, and this is
    // a nudge, not a new start. A full-sized rate here would undo stage 8 rather than build on it.
    const schedule: run.Schedule = .{ .top = 1e-4, .floor = 1e-5, .warm = @min(50, steps / 4 + 1), .steps = steps };
    var loss: f64 = 0;
    for (0..steps) |at| {
        loss = try instruct.tune(arena, &state.net, crew, lessons.pairs, at, schedule.rate(at), 1);
        if (at % 25 == 0 or at + 1 == steps) try out.print("  step {d:>4}  {d:.4}\n", .{ at, loss });
        // A loss at zero means the model already prefers the better answer by more than the loss can ask for, and
        // from there nothing holds it. Say so rather than letting the run quietly come apart.
        if (loss == 0) {
            try out.print("\n  the loss reached 0 at step {d}: beta {d} is not holding the model\n", .{ at, prefer.beta });
            break;
        }
        if (at % 100 == 0 and at > 0) {
            try out.print("          plain stories {d:.4}\n", .{try run.check(arena, &state.net, state.valid, 20)});
            try out.flush();
        }
        try out.flush();
    }

    const after = try instruct.checkPairs(arena, &state.net, lessons.held, 40);
    const stories_after = try run.check(arena, &state.net, state.valid, 40);
    try out.print("\n  after:  {d:.4} on held-back instructions, {d:.4} on plain stories\n", .{ after, stories_after });
    try out.print("  the instructions got {d:.1}% better; the stories got {d:.1}% worse\n", .{
        100 * (before - after) / before, 100 * (stories_after - stories_before) / stories_before,
    });

    try run.save(io, "tuned.net", state.net, .{
        .step = mark.step + steps,
        .seed = 1,
        .count = state.net.optimizer.count,
        .loss = loss,
    });
    try out.writeAll("\n  written to tuned.net\n");
}

/// The check: ask for each thing, and count how often the story actually contains it.
///
/// Both models answer the same instruction with the same seed, so the two runs are paired and the difference can be
/// tested for luck the way step 29 does it: if the tuning changed nothing, each trial's difference could just as
/// easily have gone the other way.
fn obeyMode(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer) !void {
    const lessons = (try Lessons.init(io, arena, out, 2_000)) orelse return;
    const tries = 50;

    var nets: [3]Gpt = undefined;
    const names = [_][]const u8{ "run.net", "tuned.net", "liked.net" };
    for (&nets, names) |*net, file| {
        var state = Run.init(io, arena, 6, 1) catch |err| {
            if (try missing(out, err)) return;
            return err;
        };
        _ = run.load(io, arena, file, &state.net, .everything) catch |err| {
            if (err == error.FileNotFound) {
                // Each checkpoint has its own command: saying `tune` for all three sent people to one that
                // cannot write the file they are missing.
                const writes = if (std.mem.eql(u8, file, "run.net")) "train" else if (std.mem.eql(u8, file, "tuned.net")) "tune" else "teach";
                try out.print("{s} isn't here: run `{s}` first.\n", .{ file, writes });
                return;
            }
            return err;
        };
        net.* = state.net;
    }

    var scratch: std.heap.ArenaAllocator = .init(arena);
    defer scratch.deinit();
    var stores: [3]cache.Cache = .{
        try nets[0].store(arena, run.length),
        try nets[1].store(arena, run.length),
        try nets[2].store(arena, run.length),
    };

    var said: [3]usize = .{ 0, 0, 0 };
    var differences: std.ArrayList(f64) = .empty;
    var againstFull: std.ArrayList(f64) = .empty;
    try out.print("asked for each of {d} things, {d} times each, the same seeds for both\n\n", .{ instruct.things.len, tries });
    try out.writeAll("  thing      base   tuned  liked\n");

    for (instruct.things, lessons.wanted) |thing, piece| {
        const start = try lessons.tokenizer.encode(arena, try instruct.ask(arena, thing));
        var hits: [3]usize = .{ 0, 0, 0 };
        for (0..tries) |seed| {
            var got: [3]f64 = .{ 0, 0, 0 };
            for (&nets, &stores, 0..) |*net, *store, which| {
                var rolls: std.Random.DefaultPrng = .init(@intCast(seed + 1));
                const told = try tell.fast(arena, &scratch, net, rolls.random(), .{
                    .how = .{ .nucleus = 0.9 },
                    .pieces = run.length - start.len - 1,
                    .start = start,
                }, store);
                if (std.mem.indexOfScalar(u16, told[start.len..], piece) != null) {
                    hits[which] += 1;
                    got[which] = 1;
                }
            }
            try differences.append(arena, got[2] - got[0]);
            try againstFull.append(arena, got[2] - got[1]);
        }
        for (&said, hits) |*total, hit| total.* += hit;
        try out.print("  {s:<8} {d:>6}  {d:>6}  {d:>6}\n", .{ thing, hits[0], hits[1], hits[2] });
        try out.flush();
    }

    const asked: f64 = @floatFromInt(instruct.things.len * tries);
    try out.print("\n  {s:<8} {d:>5.1}%  {d:>5.1}%  {d:>5.1}%   of {d:.0} tries each\n", .{
        "all",
        100 * @as(f64, @floatFromInt(said[0])) / asked,
        100 * @as(f64, @floatFromInt(said[1])) / asked,
        100 * @as(f64, @floatFromInt(said[2])) / asked,
        asked,
    });

    var rolls: std.Random.DefaultPrng = .init(20_261_227);
    try out.writeAll("\nif that pair were equally good, a difference this big or bigger would happen:\n");
    try out.print("  preferences against the base model      {d:.4} of the time\n", .{
        confidence.luck(rolls.random(), differences.items, 20_000),
    });
    try out.print("  preferences against the fine-tune       {d:.4} of the time\n", .{
        confidence.luck(rolls.random(), againstFull.items, 20_000),
    });
}


/// Which grids get an adapter, how many numbers that is, and how many the model holds.
fn adaptersMode(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer, args: []const []const u8) !void {
    const rank = if (args.len > 2) try std.fmt.parseInt(usize, args[2], 10) else 4;
    const state = Run.init(io, arena, 1, 1) catch |err| {
        if (try missing(out, err)) return;
        return err;
    };
    var rolls: std.Random.DefaultPrng = .init(5);
    const fitted: lora.Lora = try .init(arena, rolls.random(), state.net, rank);
    const counts = fitted.counts(state.net);

    try out.print("rank {d}\n\n", .{rank});
    try out.writeAll("  grid          numbers   adapter   saving   adapted\n");
    var shapes: std.StringHashMap(void) = .init(arena);
    defer shapes.deinit();
    for (state.net.params) |param| {
        const shape = try std.fmt.allocPrint(arena, "{d} x {d}", .{ param.rows, param.cols });
        if (shapes.contains(shape)) continue;
        try shapes.put(shape, {});
        const held = param.values.len;
        const small = rank * (param.rows + param.cols);
        const yes = lora.worthIt(param, rank);
        try out.print("  {s:<12} {d:>8}  {d:>8}   {d:>5.1}x   {s}\n", .{
            shape, held, small, @as(f64, @floatFromInt(held)) / @as(f64, @floatFromInt(small)), if (yes) "yes" else "no",
        });
    }
    try out.print("\n  {d} of {d} grids are adapted, holding {d} of the model's {d} numbers\n", .{
        fitted.which.len, state.net.params.len, counts.adapted, counts.model,
    });
    try out.print("  the adapters hold {d}: {d:.1}x fewer than tuning the whole model\n", .{
        counts.adapters, @as(f64, @floatFromInt(counts.model)) / @as(f64, @floatFromInt(counts.adapters)),
    });
}

/// The LoRA tuning run, beside the same number of steps of full fine-tuning.
fn liftMode(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer, args: []const []const u8) !void {
    const steps = if (args.len > 2) try std.fmt.parseInt(usize, args[2], 10) else 1500;
    const rank = if (args.len > 3) try std.fmt.parseInt(usize, args[3], 10) else 4;
    // LoRA is usually given a much larger rate than a full fine-tune: `B` starts at zero, so the adapters begin
    // with no say at all, and there are far fewer numbers sharing the work.
    const top = if (args.len > 4) try std.fmt.parseFloat(f64, args[4]) else 1e-3;
    const lessons = (try Lessons.init(io, arena, out, 60_000)) orelse return;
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
    var rolls: std.Random.DefaultPrng = .init(5);
    var fitted: lora.Lora = try .init(arena, rolls.random(), state.net, rank);
    const counts = fitted.counts(state.net);
    try out.print("LoRA from step {d}, rank {d}: {d} numbers move, not {d}\n", .{
        mark.step, rank, counts.adapters, counts.model,
    });
    try out.print("{d} examples, {d} held back, {d} steps\n", .{ lessons.pairs.len, lessons.held.len, steps });

    const crew = try crews.Crew(lora.Share).init(arena, 6, fitted.params);
    const seen = try arena.alloc([]graphs.Grid, 6);
    for (seen) |*one| one.* = try lora.shadow(arena, state.net.params);

    const before = try lora.check(arena, &state.net, fitted, lessons.held, 40);
    try out.print("\n  before: {d:.4} on held-back instructions\n\n", .{before});

    const schedule: run.Schedule = .{ .top = top, .floor = top / 10, .warm = @min(50, steps / 4 + 1), .steps = steps };
    try out.print("  rate {e:.0} at the top\n", .{top});
    for (0..steps) |at| {
        const loss = try lora.tune(arena, &state.net, &fitted, crew, seen, lessons.pairs, at, schedule.rate(at), 1);
        if (at % 100 == 0 or at + 1 == steps) try out.print("  step {d:>4}  {d:.4}\n", .{ at, loss });
        try out.flush();
    }

    const after = try lora.check(arena, &state.net, fitted, lessons.held, 40);
    try out.print("\n  after:  {d:.4} on held-back instructions, {d:.1}% better\n", .{ after, 100 * (before - after) / before });

    // The adapters folded into the weights: one model again, the same size as before, saved for `obey`.
    var graph: Graph = .{ .arena = arena };
    const own = try fitted.leaves(&graph, state.net);
    for (fitted.which) |at| {
        const made = graph.at(own[at]);
        @memcpy(state.net.params[at].values, made.values);
    }
    try run.save(io, "lora.net", state.net, .{
        .step = mark.step + steps,
        .seed = 1,
        .count = state.net.optimizer.count,
        .loss = after,
    });
    try out.writeAll("\n  folded into the weights and written to lora.net\n");
}


/// The preference pairs, and how often the model already picks the better one.
const Choices = struct {
    pairs: []const prefer.Pair,
    held: []const prefer.Pair,

    fn init(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer, most: usize) !?Choices {
        const lessons = (try Lessons.init(io, arena, out, most)) orelse return null;
        const asked = try arena.alloc([]const u16, instruct.things.len);
        for (asked, instruct.things) |*one, thing| {
            one.* = try lessons.tokenizer.encode(arena, try instruct.ask(arena, thing));
        }
        const pieces = try stories.load(io, arena, "data/train.bin");
        const split = try instruct.split(arena, pieces, most);
        const made = try prefer.make(arena, asked, split, lessons.wanted, 40);
        if (made.len < 20) {
            try out.print("only {d} pairs: too few to learn from.\n", .{made.len});
            return null;
        }
        const keep = made.len - made.len / 10;
        return .{ .pairs = made[0..keep], .held = made[keep..] };
    }
};

/// What a pair looks like, and how often the untrained model already prefers the better answer.
fn choosingMode(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer) !void {
    const choices = (try Choices.init(io, arena, out, 20_000)) orelse return;
    try out.print("{d} pairs, {d} held back\n\n", .{ choices.pairs.len, choices.held.len });
    const tokenizer = try stories.loadTokenizer(io, arena, "data/pieces.bin");

    const one = choices.pairs[0];
    try out.writeAll("  the instruction, shared by both answers:\n    ");
    try tokenizer.decode(out, one.better[0 .. one.from + 1]);
    try out.writeAll("\n\n  the better answer:\n    ");
    try tokenizer.decode(out, one.better[one.from + 1 ..][0..40]);
    try out.writeAll("\n\n  the worse answer:\n    ");
    try tokenizer.decode(out, one.worse[one.from + 1 ..][0..40]);
    try out.writeAll("\n\n");

    var state = Run.init(io, arena, 1, 1) catch |err| {
        if (try missing(out, err)) return;
        return err;
    };
    _ = run.load(io, arena, "run.net", &state.net, .everything) catch |err| {
        if (err == error.FileNotFound) {
            try out.writeAll("run.net isn't here: `train` writes it.\n");
            return;
        }
        return err;
    };
    const already = try prefer.prefers(arena, &state.net, choices.held, 200);
    try out.print("  before any preference training, the model picks the better answer {d:.1}% of the time\n", .{100 * already});
    try out.writeAll("  (a coin would get 50%)\n");
}

/// The preference run: DPO against a frozen copy of the model it started as.
fn teachMode(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer, args: []const []const u8) !void {
    const steps = if (args.len > 2) try std.fmt.parseInt(usize, args[2], 10) else 400;
    const top = if (args.len > 3) try std.fmt.parseFloat(f64, args[3]) else 1e-5;
    if (args.len > 4) prefer.beta = try std.fmt.parseFloat(f64, args[4]);
    const choices = (try Choices.init(io, arena, out, 60_000)) orelse return;
    var state = Run.init(io, arena, 6, 1) catch |err| {
        if (try missing(out, err)) return;
        return err;
    };
    // Preferences are for a model that already answers instructions. Step 41's fine-tune is that model, and
    // starting from the base one instead asks preferences to do fine-tuning's job as well as their own.
    const from = "tuned.net";
    const mark = run.load(io, arena, from, &state.net, .everything) catch |err| {
        if (err == error.FileNotFound) {
            try out.print("{s} isn't here: step 41's `tune` writes it.\n", .{from});
            return;
        }
        return err;
    };
    // The frozen copy the loss measures against: the same weights, and nothing ever moves them.
    var fixed = Run.init(io, arena, 1, 1) catch |err| {
        if (try missing(out, err)) return;
        return err;
    };
    _ = try run.load(io, arena, from, &fixed.net, .everything);

    try out.print("preferences from {s}, step {d}: {d} pairs, {d} held back, {d} steps, beta {d}\n", .{
        from, mark.step, choices.pairs.len, choices.held.len, steps, prefer.beta,
    });
    const crew = try crews.Crew(prefer.Share).init(arena, 6, state.net.params);

    const before = try prefer.prefers(arena, &state.net, choices.held, 200);
    // The loss on plain stories, watched throughout. A preference is a comparison between two given answers, and a
    // model can get that right while losing the ability to write anything at all: this is what notices.
    const wroteBefore = try run.check(arena, &state.net, state.valid, 40);
    try out.print("\n  before: picks the better answer {d:.1}% of the time, {d:.4} on plain stories\n\n", .{
        100 * before, wroteBefore,
    });

    const schedule: run.Schedule = .{ .top = top, .floor = top / 10, .warm = @min(40, steps / 4 + 1), .steps = steps };
    try out.print("  rate {e:.0} at the top\n\n", .{top});
    var loss: f64 = 0;
    for (0..steps) |at| {
        loss = try prefer.tune(arena, &state.net, &fixed.net, crew, choices.pairs, at, schedule.rate(at), 1);
        if (at % 25 == 0 or at + 1 == steps) try out.print("  step {d:>4}  {d:.4}\n", .{ at, loss });
        try out.flush();
    }

    const after = try prefer.prefers(arena, &state.net, choices.held, 200);
    const wroteAfter = try run.check(arena, &state.net, state.valid, 40);
    try out.print("\n  after:  picks the better answer {d:.1}% of the time, {d:.4} on plain stories\n", .{
        100 * after, wroteAfter,
    });
    if (wroteAfter > wroteBefore * 1.5) try out.print(
        // What came apart is the writing, which is what this compares. Whether the preference went up is a
        // separate question, and at the rates where the writing breaks worst it goes down as well, so saying it
        // rose here was a claim the numbers beside it could contradict.
        "  the model can no longer write: {d:.4} on plain stories against {d:.4} before, and the preference it was trained for {s}\n",
        .{ wroteAfter, wroteBefore, if (after > before) "did go up" else "fell too" },
    );
    try out.print("  the loss started at log 2 = {d:.4} and ended at {d:.4}\n", .{ @log(2.0), loss });

    try run.save(io, "liked.net", state.net, .{
        .step = mark.step + steps,
        .seed = 1,
        .count = state.net.optimizer.count,
        .loss = loss,
    });
    try out.writeAll("\n  written to liked.net\n");
}


// What four bits per weight would save, before touching the model: the arithmetic alone.
fn levelsMode(out: *std.Io.Writer) !void {
    try out.print("sixteen levels, one scale every {d} weights\n\n", .{quant.size});
    try out.writeAll("  block   bytes a weight   smaller than f64\n");
    for ([_]usize{ 8, 16, 32, 64, 128, 1024 }) |block| {
        const each = quant.perWeight(block);
        try out.print("  {d:>5}   {d:13.3}   {d:14.1}x\n", .{ block, each, 8.0 / each });
    }
    try out.writeAll("\nhalf a byte holds the code; the rest is the block's share of one f32 scale.\n");
}

// The measurement: squash every weight to sixteen levels, and see what the loss does.
fn squashMode(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer, args: []const []const u8) !void {
    const many = if (args.len > 2) try std.fmt.parseInt(usize, args[2], 10) else 60;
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

    // The weights as trained, kept so each block size starts from them rather than from the last squashing.
    const kept = try arena.alloc([]f64, state.net.params.len);
    for (state.net.params, kept) |grid, *copy| copy.* = try arena.dupe(f64, grid.values);

    const before = try run.check(arena, &state.net, state.valid, many);
    const full = quant.sizeOf(state.net.params, quant.size);
    try out.print("the model at step {d}: {d} weights, {d} bytes as f64\n", .{ mark.step, full.weights, full.full_bytes });
    try out.print("as trained, the loss on held-back text is {d:.4}\n\n", .{before});
    try out.writeAll("  block      bytes   smaller     loss    risen by\n");
    for ([_]usize{ 8, 16, 32, 64, 128, 1024 }) |block| {
        for (state.net.params, kept) |grid, copy| {
            @memcpy(grid.values, copy);
            quant.squash(grid.values, block);
        }
        const after = try run.check(arena, &state.net, state.valid, many);
        const how = quant.sizeOf(state.net.params, block);
        try out.print("  {d:>5}  {d:9}  {d:6.1}x  {d:7.4}  {d:9.4}\n", .{
            block, how.packed_bytes, how.smaller(), after, after - before,
        });
        try out.flush();
    }
    for (state.net.params, kept) |grid, copy| @memcpy(grid.values, copy);
}

// Which parts of the model mind being squashed, and which do not.
fn partsMode(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer) !void {
    var state = Run.init(io, arena, 6, 1) catch |err| {
        if (try missing(out, err)) return;
        return err;
    };
    _ = run.load(io, arena, "run.net", &state.net, .everything) catch |err| {
        if (err == error.FileNotFound) {
            try out.writeAll("run.net isn't here: `train` writes it.\n");
            return;
        }
        return err;
    };
    const kept = try arena.alloc([]f64, state.net.params.len);
    for (state.net.params, kept) |grid, *copy| copy.* = try arena.dupe(f64, grid.values);
    const before = try run.check(arena, &state.net, state.valid, 60);

    // The embedding is first and the unembedding last; everything between is the blocks.
    const last = state.net.params.len - 1;
    const named = [_]struct { name: []const u8, from: usize, upto: usize }{
        .{ .name = "the embedding", .from = 0, .upto = 1 },
        .{ .name = "every block", .from = 1, .upto = last },
        .{ .name = "the unembedding", .from = last, .upto = last + 1 },
        .{ .name = "all of it", .from = 0, .upto = last + 1 },
    };
    try out.print("as trained, {d:.4}\n\n", .{before});
    try out.writeAll("  squashed            weights     loss    risen by\n");
    for (named) |part| {
        for (state.net.params, kept) |grid, copy| @memcpy(grid.values, copy);
        var count: usize = 0;
        for (state.net.params[part.from..part.upto]) |grid| {
            quant.squash(grid.values, quant.size);
            count += grid.values.len;
        }
        const after = try run.check(arena, &state.net, state.valid, 60);
        try out.print("  {s:<16}  {d:9}  {d:7.4}  {d:9.4}\n", .{ part.name, count, after, after - before });
        try out.flush();
    }
    for (state.net.params, kept) |grid, copy| @memcpy(grid.values, copy);
}

// The same text, written by the model as trained and by the model at four bits. The loss says it is worse; this
// says whether it is still worth having.
fn shrunkMode(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer) !void {
    const how: choose.How = .{ .top = 40 };
    {
        var teller = (try Teller.init(io, arena, out, opening)) orelse return;
        try out.print("the model at step {d}, f64, writing from \"{s}\"\n\n", .{ teller.step, opening });
        for (0..3) |seed| {
            _ = try teller.say(arena, out, 11 + seed, how, 60);
            try out.writeAll("\n");
        }
    }
    var teller = (try Teller.init(io, arena, out, opening)) orelse return;
    for (teller.state.net.params) |grid| quant.squash(grid.values, quant.size);
    const how_big = quant.sizeOf(teller.state.net.params, quant.size);
    try out.print("\nthe same model at four bits, {d:.1}x smaller ({d} bytes)\n\n", .{ how_big.smaller(), how_big.packed_bytes });
    for (0..3) |seed| {
        _ = try teller.say(arena, out, 11 + seed, how, 60);
        try out.writeAll("\n");
    }
}

// The hand-scored set, as written down: what each answer is and why it got the score it did.
fn guideMode(out: *std.Io.Writer) !void {
    try out.print("{d} answers to {d} instructions, scored by hand\n\n", .{ judge.answers.len, judge.answers.len / 4 });
    var counts: [3]usize = @splat(0);
    for (judge.answers) |one| counts[@intFromEnum(one.mine)] += 1;
    for ([_]judge.Score{ .good, .ok, .bad }) |score| {
        try out.print("  {s:<5} {d:2}\n", .{ score.name(), counts[@intFromEnum(score)] });
    }
    try out.writeAll("\n");
    for (judge.answers) |one| {
        try out.print("  [{s:<4}] a {s}: {s}\n          because {s}\n", .{ one.mine.name(), one.thing, one.text, one.why });
    }
}

// Three judges against those scores.
fn judgesMode(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer) !void {
    var teller = (try Teller.init(io, arena, out, opening)) orelse return;
    const n = judge.answers.len;
    const mine = try arena.alloc(judge.Score, n);
    const rule = try arena.alloc(judge.Score, n);
    const model = try arena.alloc(judge.Score, n);
    const both = try arena.alloc(judge.Score, n);
    const losses = try arena.alloc(f64, n);

    for (judge.answers, 0..) |one, i| {
        losses[i] = try judge.lossOf(arena, &teller.state.net, teller.tokenizer, one.text);
        mine[i] = one.mine;
        rule[i] = judge.byRule(one);
        model[i] = judge.byModel(losses[i]);
        both[i] = judge.byBoth(one, losses[i]);
    }

    try out.print("the model at step {d} judging {d} hand-scored answers\n\n", .{ teller.step, n });
    try out.writeAll("  judge                 agrees    kappa\n");
    const named = [_]struct { name: []const u8, said: []const judge.Score }{
        .{ .name = "the rule alone", .said = rule },
        .{ .name = "the model alone", .said = model },
        .{ .name = "both together", .said = both },
    };
    for (named) |one| {
        const got = judge.agreement(mine, one.said);
        try out.print("  {s:<18}  {d:5.1}%  {d:7.3}\n", .{ one.name, 100 * got.rate(), got.kappa() orelse std.math.nan(f64) });
    }

    try out.writeAll("\nwhere each one goes wrong:\n");
    for (judge.answers, 0..) |one, i| {
        if (rule[i] == one.mine and model[i] == one.mine and both[i] == one.mine) continue;
        try out.print("  mine {s:<4} rule {s:<4} model {s:<4} both {s:<4} loss {d:5.2}  {s}\n", .{
            one.mine.name(), rule[i].name(), model[i].name(), both[i].name(), losses[i], one.text[0..@min(44, one.text.len)],
        });
    }
    try out.flush();
}

// The best the model-as-judge could possibly do, by trying every pair of thresholds.
//
// Tuning thresholds on the same answers they are scored against is overfitting, and that is the point: this is an
// upper bound nobody could beat in practice, so if it is still poor, the thresholds were never the problem.
fn bestMode(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer) !void {
    var teller = (try Teller.init(io, arena, out, opening)) orelse return;
    const n = judge.answers.len;
    const mine = try arena.alloc(judge.Score, n);
    const said = try arena.alloc(judge.Score, n);
    const losses = try arena.alloc(f64, n);
    for (judge.answers, 0..) |one, i| {
        losses[i] = try judge.lossOf(arena, &teller.state.net, teller.tokenizer, one.text);
        mine[i] = one.mine;
    }

    var bestKappa: f64 = -1;
    var bestLow: f64 = 0;
    var bestHigh: f64 = 0;
    var bestBothKappa: f64 = -1;
    var low: f64 = 1.0;
    while (low <= 9.5) : (low += 0.05) {
        var high: f64 = low;
        while (high <= 9.5) : (high += 0.05) {
            for (losses, said) |loss, *score| {
                score.* = if (loss < low) .good else if (loss < high) .ok else .bad;
            }
            const got = judge.agreement(mine, said);
            if ((got.kappa() orelse -2) > bestKappa) {
                bestKappa = got.kappa().?;
                bestLow = low;
                bestHigh = high;
            }
            // And the same thresholds with the rule in front of them.
            for (judge.answers, losses, said) |one, loss, *score| {
                score.* = if (!judge.has(one.text, one.thing)) .bad else if (loss < low) .good else if (loss < high) .ok else .bad;
            }
            bestBothKappa = @max(bestBothKappa, judge.agreement(mine, said).kappa() orelse -2);
        }
    }

    const ruleOnly = blk: {
        for (judge.answers, said) |one, *score| score.* = judge.byRule(one);
        break :blk judge.agreement(mine, said);
    };
    try out.print("the model at step {d}, every pair of thresholds tried on the same {d} answers\n\n", .{ teller.step, n });
    try out.print("  the rule alone, no tuning             kappa {d:6.3}\n", .{ruleOnly.kappa().?});
    try out.print("  the model alone, tuned to this set    kappa {d:6.3}  (good under {d:.2}, ok under {d:.2})\n", .{
        bestKappa, bestLow, bestHigh,
    });
    try out.print("  the rule and the model, tuned         kappa {d:6.3}\n", .{bestBothKappa});
    try out.writeAll("\nthe tuned numbers are the best that could be done knowing the answers, which nobody has.\n");

    // Leave one out: tune on the other 23, then score the one that was held back. Nothing is scored by thresholds
    // that saw it, so this is what the judge would do on an answer it has not met.
    const honest = try arena.alloc(judge.Score, n);
    const honestBoth = try arena.alloc(judge.Score, n);
    for (0..n) |held| {
        var pickKappa: f64 = -2;
        var pickLow: f64 = 3;
        var pickHigh: f64 = 4;
        var bothKappa: f64 = -2;
        var bothLow: f64 = 3;
        var bothHigh: f64 = 4;
        var tryLow: f64 = 1.0;
        while (tryLow <= 9.5) : (tryLow += 0.05) {
            var tryHigh: f64 = tryLow;
            while (tryHigh <= 9.5) : (tryHigh += 0.05) {
                var rest: std.ArrayList(judge.Score) = .empty;
                var restMine: std.ArrayList(judge.Score) = .empty;
                var restBoth: std.ArrayList(judge.Score) = .empty;
                for (judge.answers, losses, 0..) |one, loss, j| {
                    if (j == held) continue;
                    const byLoss: judge.Score = if (loss < tryLow) .good else if (loss < tryHigh) .ok else .bad;
                    try rest.append(arena, byLoss);
                    try restBoth.append(arena, if (!judge.has(one.text, one.thing)) .bad else byLoss);
                    try restMine.append(arena, one.mine);
                }
                const k = judge.agreement(restMine.items, rest.items).kappa() orelse -2;
                if (k > pickKappa) {
                    pickKappa = k;
                    pickLow = tryLow;
                    pickHigh = tryHigh;
                }
                const kb = judge.agreement(restMine.items, restBoth.items).kappa() orelse -2;
                if (kb > bothKappa) {
                    bothKappa = kb;
                    bothLow = tryLow;
                    bothHigh = tryHigh;
                }
            }
        }
        const loss = losses[held];
        honest[held] = if (loss < pickLow) .good else if (loss < pickHigh) .ok else .bad;
        const byLoss: judge.Score = if (loss < bothLow) .good else if (loss < bothHigh) .ok else .bad;
        honestBoth[held] = if (!judge.has(judge.answers[held].text, judge.answers[held].thing)) .bad else byLoss;
    }
    const hm = judge.agreement(mine, honest);
    const hb = judge.agreement(mine, honestBoth);
    try out.writeAll("\nleaving each answer out and tuning on the other 23:\n");
    try out.print("  the model alone                       kappa {d:6.3}  ({d:.1}% agree)\n", .{ hm.kappa().?, 100 * hm.rate() });
    try out.print("  the rule and the model                kappa {d:6.3}  ({d:.1}% agree)\n", .{ hb.kappa().?, 100 * hb.rate() });
}

// The model behind an HTTP server, one word at a time.
fn listenMode(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer, args: []const []const u8) !void {
    const port = if (args.len > 2) try std.fmt.parseInt(u16, args[2], 10) else 8099;
    var teller = (try Teller.init(io, arena, out, opening)) orelse return;
    var seeds: std.atomic.Value(u64) = .init(1);
    const shared: serve.Shared = .{
        .net = &teller.state.net,
        .tokenizer = teller.tokenizer,
        .step = teller.step,
        .seeds = &seeds,
    };

    var listener = try (try std.Io.net.IpAddress.parse("127.0.0.1", port)).listen(io, .{ .reuse_address = true });
    defer listener.deinit(io);
    try out.print("the model at step {d}, {d} weights, on http://127.0.0.1:{d}/\n", .{
        teller.step, weights(teller.state.net), port,
    });
    try out.writeAll("one model in memory; every request brings its own cache. ctrl-c to stop.\n");
    try out.flush();

    // Each connection is served on its own, so a slow reader never holds up the next request.
    var clients: std.Io.Group = .init;
    defer clients.cancel(io);
    while (true) {
        const stream = listener.accept(io) catch continue;
        // Not the process arena: this loop never ends, and freeing to an arena frees nothing, so every request
        // would leave its cache behind for as long as the server ran. A thread-safe general-purpose allocator
        // gives each request's memory back when it finishes. The weights stay on the arena, allocated once.
        clients.concurrent(io, serve.handle, .{ io, std.heap.smp_allocator, &shared, stream, std.Io.Duration.fromSeconds(30) }) catch {
            stream.close(io);
        };
    }
}

// What streaming buys, and what happens when several people ask at once.
fn waitingMode(io: std.Io, arena: std.mem.Allocator, out: *std.Io.Writer, args: []const []const u8) !void {
    const words = if (args.len > 2) try std.fmt.parseInt(usize, args[2], 10) else 60;
    var teller = (try Teller.init(io, arena, out, opening)) orelse return;
    const start = try teller.tokenizer.encode(arena, opening);

    try out.print("the model at step {d}, asked for {d} words\n\n", .{ teller.step, words });

    // One request, timed word by word: when the first word is ready, and when the last one is.
    var scratch: std.heap.ArenaAllocator = .init(arena);
    defer scratch.deinit();
    var kept: cache.Cache = try .init(
        arena,
        run.options.depth * run.options.heads,
        run.length,
        run.options.size / run.options.heads,
    );
    var rolls: std.Random.DefaultPrng = .init(11);
    var stream = try streams.Stream.init(arena, &scratch, &teller.state.net, &kept, rolls.random(), .{ .top = 40 }, start);

    var clock: std.Io.Timestamp = .now(io, .awake);
    var first: f64 = 0;
    const ns = std.time.ns_per_ms;
    // What the model actually wrote, which is fewer than asked for once the story fills the room the model has:
    // dividing by the number asked for would report a speed it never reached.
    var said: usize = 0;
    for (0..words) |at| {
        _ = (try stream.word()) orelse break;
        if (at == 0) first = @as(f64, @floatFromInt(clock.untilNow(io, .awake).toNanoseconds())) / ns;
        said += 1;
    }
    const ms = @as(f64, @floatFromInt(clock.untilNow(io, .awake).toNanoseconds())) / ns;
    const firstMs = first;
    try out.writeAll("  what the reader waits for\n");
    try out.print("    the first word          {d:8.1} ms\n", .{firstMs});
    try out.print("    the whole story         {d:8.1} ms\n", .{ms});
    try out.print("    sent all at once, the first word arrives after {d:.1} ms instead of {d:.1}\n", .{ ms, firstMs });
    try out.print("    {d:.1} words a second\n\n", .{@as(f64, @floatFromInt(said)) * 1000 / ms});

    // The weights are shared; a cache is not. The cache is the part that can be counted from here: a reader also
    // brings a sampling buffer and a scratch arena for the graph it builds word by word, and neither is in this
    // number. What a reader really costs is measured from outside, by watching the server with readers mid-story.
    const held = kept.numbers() * @sizeOf(f64);
    try out.print("  one model  {d:9} weights  {d:9} bytes\n", .{ weights(teller.state.net), weights(teller.state.net) * @sizeOf(f64) });
    try out.print("  one reader {d:9} numbers  {d:9} bytes of cache\n", .{ kept.numbers(), held });
    try out.print("  the cache alone is {d:.1}% of the model; the whole reader is more, and only a running\n", .{
        100 * @as(f64, @floatFromInt(held)) / @as(f64, @floatFromInt(weights(teller.state.net) * @sizeOf(f64))),
    });
    try out.writeAll("  server with several readers at once will say how much\n");
    try out.flush();
}

test {
    _ = @import("adjectives.zig");
    _ = @import("quant.zig");
    _ = @import("judge.zig");
    _ = @import("stream.zig");
    _ = @import("serve.zig");
    _ = @import("run.zig");
    _ = @import("kernels.zig");
    _ = @import("speed.zig");
    _ = @import("order.zig");
    _ = @import("stories.zig");
    _ = @import("cache.zig");
    _ = @import("instruct.zig");
    _ = @import("lora.zig");
    _ = @import("prefer.zig");
    _ = @import("choose.zig");
    _ = @import("tell.zig");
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
