//! A training run that lasts hours: where each batch comes from, how fast to learn at each step, and how to stop it
//! and start it again without the loss noticing.

const std = @import("std");
const Allocator = std.mem.Allocator;
const crews = @import("crew.zig");
const graphs = @import("graph.zig");
const sentences = @import("sentences.zig");
const stories = @import("stories.zig");
const Gpt = @import("gpt.zig").Gpt;
const Graph = graphs.Graph;
const Grid = graphs.Grid;
const Id = graphs.Id;
const clip = @import("recall.zig").clip;

/// The shape of the model: 2,048 pieces, 64 numbers a word, five blocks of eight heads. The same shape as the 260K
/// model this run is aimed at, over the vocabulary stage 8 cut the stories into.
pub const options: Gpt.Options = .{ .words = 2048, .size = 64, .heads = 8, .depth = 5 };
/// How many words the model reads at once, and how many windows one step learns from.
pub const length = 128;
pub const batch = 24;

// #region windows
/// A piece of the stories: `length` words to read, and for each one the word that came next.
pub const Window = struct {
    text: []const u16,
    answers: []const usize,

    /// A window starting anywhere in `pieces`. `arena` holds only the answers; the text is the file itself.
    pub fn at(arena: Allocator, pieces: []const u16, from: usize) !Window {
        const text = pieces[from..][0..length];
        const answers = try arena.alloc(usize, length);
        for (answers, pieces[from + 1 ..][0..length]) |*answer, next| answer.* = next;
        return .{ .text = text, .answers = answers };
    }
};

/// Windows taken at random from the file. The same seed gives the same windows in the same order, which is what lets a
/// run that stopped carry on where it was.
pub const Reader = struct {
    pieces: []const u16,
    rolls: std.Random.DefaultPrng,

    pub fn init(pieces: []const u16, seed: u64) Reader {
        // A window needs `length` pieces and the one after the last, so the shortest file that holds even one
        // window is `length + 1` pieces long.
        std.debug.assert(pieces.len > length);
        return .{ .pieces = pieces, .rolls = .init(seed) };
    }

    pub fn next(reader: *Reader, arena: Allocator) !Window {
        // A window may start anywhere that leaves `length` pieces and one more after them, so there are
        // `pieces.len - length` places it can start, not one fewer: the old bound never used the last place, and
        // on a file of exactly `length + 1` pieces it left no places at all.
        const places = reader.pieces.len - length;
        return Window.at(arena, reader.pieces, reader.rolls.random().uintLessThan(usize, places));
    }
};

/// One helper's share of a step: a few windows, each read and guessed word by word.
pub const Share = struct {
    net: *const Gpt,
    windows: []const Window,

    pub fn rows(job: Share) usize {
        return job.windows.len;
    }

    pub fn run(job: Share, graph: *Graph, params: []Grid) !Id {
        const own = try sentences.leaves(graph, params);
        var sum = try graph.number(0);
        for (job.windows) |window| {
            sum = try graph.add(sum, try graph.cost(try job.net.scores(graph, own, window.text), window.answers));
        }
        return graph.times(sum, try graph.number(1 / @as(f64, @floatFromInt(job.windows.len))));
    }
};
// #endregion windows

// #region schedule
/// How fast to learn at each step. Nothing moves far at the start, while the averages Adam keeps are still empty, and
/// the last steps are small enough to settle into a dip rather than bounce around it.
pub const Schedule = struct {
    top: f64 = 1e-3,
    floor: f64 = 1e-4,
    warm: usize = 200,
    steps: usize,

    pub fn rate(schedule: Schedule, at: usize) f64 {
        const warm: f64 = @floatFromInt(schedule.warm);
        if (at < schedule.warm) return schedule.top * (@as(f64, @floatFromInt(at)) + 1) / warm;
        const left: f64 = @floatFromInt(schedule.steps - schedule.warm);
        const through = @min(1, (@as(f64, @floatFromInt(at)) - warm) / left);
        return schedule.floor + 0.5 * (schedule.top - schedule.floor) * (1 + @cos(std.math.pi * through));
    }
};
// #endregion schedule

// #region checkpoint
/// Everything a run needs to carry on: which step it had reached, which windows it had read, and how large Adam's
/// averages had grown. The weights alone are not enough, as the step shows.
pub const Mark = struct {
    step: usize,
    seed: u64,
    count: f64,
    loss: f64,
};

const magic = "zigrun1\n";

/// The weights, Adam's two averages, and the mark, in one file.
pub fn save(io: std.Io, name: []const u8, net: Gpt, mark: Mark) !void {
    // Written beside the checkpoint and moved over it only once it is whole. Creating the file truncates it, so
    // writing in place would throw away a good checkpoint before knowing the new one can be written: a full disk
    // or a stopped process in the middle of those megabytes would leave nothing to go back to, and a training run
    // is hours long.
    var buffer: [64 * 1024]u8 = undefined;
    const working = try std.fmt.allocPrint(std.heap.page_allocator, "{s}.writing", .{name});
    defer std.heap.page_allocator.free(working);
    var file = try std.Io.Dir.cwd().createFile(io, working, .{});
    errdefer {
        file.close(io);
        std.Io.Dir.cwd().deleteFile(io, working) catch {};
    }
    var writer = file.writer(io, &buffer);
    const out = &writer.interface;
    try out.writeAll(magic);
    try out.writeInt(u64, mark.step, .little);
    try out.writeInt(u64, mark.seed, .little);
    try out.writeAll(std.mem.asBytes(&mark.count));
    try out.writeAll(std.mem.asBytes(&mark.loss));
    for (net.params) |param| try out.writeAll(std.mem.sliceAsBytes(param.values));
    try out.writeAll(std.mem.sliceAsBytes(net.optimizer.means));
    try out.writeAll(std.mem.sliceAsBytes(net.optimizer.squares));
    try out.flush();
    file.close(io);
    // Only now is there a whole checkpoint to put in place of the old one.
    try std.Io.Dir.cwd().rename(working, std.Io.Dir.cwd(), name, io);
}

/// How much of a checkpoint to read back. `weights_only` is what a run saves if nobody thinks about Adam, and the step
/// measures what it costs.
pub const Keep = enum { everything, weights_only };

/// Reads one back into a model of the same shape.
pub fn load(io: std.Io, arena: Allocator, name: []const u8, net: *Gpt, keep: Keep) !Mark {
    const bytes = try std.Io.Dir.cwd().readFileAlloc(io, name, arena, .limited(4_000_000_000));
    if (bytes.len < 32 + magic.len or !std.mem.eql(u8, bytes[0..magic.len], magic)) return error.NotACheckpoint;
    var at: usize = magic.len;
    const mark: Mark = .{
        .step = std.mem.readInt(u64, bytes[at..][0..8], .little),
        .seed = std.mem.readInt(u64, bytes[at + 8 ..][0..8], .little),
        .count = std.mem.bytesToValue(f64, bytes[at + 16 ..][0..8]),
        .loss = std.mem.bytesToValue(f64, bytes[at + 24 ..][0..8]),
    };
    at += 32;
    for (net.params) |param| {
        const size = param.values.len * @sizeOf(f64);
        if (at + size > bytes.len) return error.CheckpointTooShort;
        @memcpy(std.mem.sliceAsBytes(param.values), bytes[at..][0..size]);
        at += size;
    }
    if (keep == .weights_only) return mark;
    for ([_][]f64{ net.optimizer.means, net.optimizer.squares }) |part| {
        const size = part.len * @sizeOf(f64);
        if (at + size > bytes.len) return error.CheckpointTooShort;
        @memcpy(std.mem.sliceAsBytes(part), bytes[at..][0..size]);
        at += size;
    }
    net.optimizer.count = mark.count;
    return mark;
}
// #endregion checkpoint

// #region loop
/// What one step did, for the line the run prints.
pub const Step = struct { loss: f64, rate: f64, slopes: f64, seconds: f64 };

/// One step: `batch` windows shared out over the helpers, their slopes added up, clipped, and one move.
pub fn step(
    io: std.Io,
    arena: Allocator,
    net: *Gpt,
    crew: crews.Crew(Share),
    reader: *Reader,
    schedule: Schedule,
    at: usize,
    limit: f64,
) !Step {
    var scratch: std.heap.ArenaAllocator = .init(arena);
    defer scratch.deinit();
    // The windows a batch does not divide evenly go one each to the first helpers, rather than off the end: a
    // step is meant to be `batch` windows, and with 24 over 5 helpers it would otherwise be 20.
    const each = batch / crew.helpers.len;
    const over = batch % crew.helpers.len;
    const jobs = try scratch.allocator().alloc(Share, crew.helpers.len);
    for (jobs, 0..) |*job, i| {
        const windows = try scratch.allocator().alloc(Window, each + @intFromBool(i < over));
        for (windows) |*window| window.* = try reader.next(scratch.allocator());
        job.* = .{ .net = net, .windows = windows };
    }
    var clock: std.Io.Timestamp = .now(io, .awake);
    const loss = try crew.slopes(net.params, jobs);
    const length_of_slopes = clip(net.params, limit);
    net.optimizer.rate = schedule.rate(at);
    net.optimizer.step(net.params);
    const nanoseconds: f64 = @floatFromInt(clock.untilNow(io, .awake).toNanoseconds());
    return .{ .loss = loss, .rate = net.optimizer.rate, .slopes = length_of_slopes, .seconds = nanoseconds / 1e9 };
}

/// The loss on text the run never learns from, over `many` windows taken in the same order every time, so two runs can
/// be compared.
pub fn check(arena: Allocator, net: *const Gpt, pieces: []const u16, many: usize) !f64 {
    var scratch: std.heap.ArenaAllocator = .init(arena);
    defer scratch.deinit();
    var reader: Reader = .init(pieces, 20_261_227);
    var sum: f64 = 0;
    for (0..many) |_| {
        var graph: Graph = .{ .arena = scratch.allocator() };
        const window = try reader.next(scratch.allocator());
        const own = try sentences.leaves(&graph, net.params);
        const cost = try graph.cost(try net.scores(&graph, own, window.text), window.answers);
        sum += graph.at(cost).values[0];
        _ = scratch.reset(.retain_capacity);
    }
    return sum / @as(f64, @floatFromInt(many));
}
// #endregion loop

// #region bits
/// A vocabulary, and how long a piece of it is in bytes, measured in step 35 on stories the tokenizer never learned from.
pub const Cutting = struct { size: usize, bytes: f64 };

pub const cuttings = [_]Cutting{
    .{ .size = 256, .bytes = 1.0 },
    .{ .size = 512, .bytes = 2.37 },
    .{ .size = 1024, .bytes = 3.22 },
    .{ .size = 2048, .bytes = 3.92 },
    .{ .size = 4096, .bytes = 4.44 },
    .{ .size = 8192, .bytes = 4.81 },
    .{ .size = 16384, .bytes = 5.0 },
};

/// A loss in nats a piece says nothing on its own: it depends on how the text was cut up. Bits a character is the same
/// quantity with the cutting divided out, so two models over different vocabularies can be compared.
pub fn bitsPerCharacter(nats_per_piece: f64, bytes_per_piece: f64) f64 {
    return nats_per_piece / @log(2.0) / bytes_per_piece;
}

/// And back: the loss a run over `bytes`-long pieces has to reach to be as good as `bits` a character.
pub fn natsPerPiece(bits: f64, bytes_per_piece: f64) f64 {
    return bits * @log(2.0) * bytes_per_piece;
}
// #endregion bits

// #region test
test "the rate warms up, then falls to the floor" {
    const schedule: Schedule = .{ .top = 1e-3, .floor = 1e-4, .warm = 100, .steps = 1100 };
    try std.testing.expectApproxEqAbs(1e-5, schedule.rate(0), 1e-12);
    try std.testing.expectApproxEqAbs(1e-3, schedule.rate(99), 1e-12);
    try std.testing.expectApproxEqAbs(1e-3, schedule.rate(100), 1e-12);
    // Halfway down the curve is halfway between the top and the floor.
    try std.testing.expectApproxEqAbs(5.5e-4, schedule.rate(600), 1e-9);
    try std.testing.expectApproxEqAbs(1e-4, schedule.rate(1100), 1e-12);
    // And it stays there if the run goes on past its length.
    try std.testing.expectApproxEqAbs(1e-4, schedule.rate(2000), 1e-12);
}

test "the same seed reads the same windows" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const pieces = try arena.allocator().alloc(u16, 4 * length);
    for (pieces, 0..) |*piece, i| piece.* = @intCast(i % 2048);
    var one: Reader = .init(pieces, 7);
    var other: Reader = .init(pieces, 7);
    for (0..5) |_| {
        const a = try one.next(arena.allocator());
        const b = try other.next(arena.allocator());
        try std.testing.expectEqualSlices(u16, a.text, b.text);
        try std.testing.expectEqualSlices(usize, a.answers, b.answers);
    }
}

test "the shortest file that holds a window is read, and every place in a file is used" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();

    // Exactly one window's worth plus the piece after it: the only place a window can start is 0. The old bound
    // worked out to zero places here and `uintLessThan` rejects that, so this file could not be read at all.
    const just_one = try arena.allocator().alloc(u16, length + 1);
    for (just_one, 0..) |*piece, i| piece.* = @intCast(i % 2048);
    var tight: Reader = .init(just_one, 3);
    const only = try tight.next(arena.allocator());
    try std.testing.expectEqualSlices(u16, just_one[0..length], only.text);

    // One piece longer, so a window can start at 0 or at 1. The old bound never used the last place, so start 1
    // was never read; over enough draws both have to turn up.
    const two_places = try arena.allocator().alloc(u16, length + 2);
    for (two_places, 0..) |*piece, i| piece.* = @intCast(i % 2048);
    var reader: Reader = .init(two_places, 3);
    var seen: [2]bool = @splat(false);
    for (0..200) |_| {
        const window = try reader.next(arena.allocator());
        seen[window.text[0] - two_places[0]] = true;
    }
    try std.testing.expect(seen[0] and seen[1]);
}

test "a half-written checkpoint never replaces a good one" {
    const io = std.Io.Threaded.global_single_threaded.io();
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const small: Gpt.Options = .{ .words = 32, .size = 8, .heads = 2, .depth = 1 };
    var rolls: std.Random.DefaultPrng = .init(5);
    const net: Gpt = try .init(arena.allocator(), rolls.random(), small);

    const path = ".test-atomic.net";
    defer std.Io.Dir.cwd().deleteFile(io, path) catch {};
    defer std.Io.Dir.cwd().deleteFile(io, path ++ ".writing") catch {};
    try save(io, path, net, .{ .step = 5, .seed = 1, .count = 2, .loss = 0.5 });

    // The checkpoint is written beside itself and moved into place, so nothing is left behind once it is whole.
    // That move is what keeps the previous checkpoint readable until the new one exists: writing in place would
    // empty it first, and a run that stops in the middle of those megabytes would have nothing to go back to.
    try std.testing.expectError(error.FileNotFound, std.Io.Dir.cwd().access(io, path ++ ".writing", .{}));

    var back: Gpt = try .init(arena.allocator(), rolls.random(), small);
    const mark = try load(io, arena.allocator(), path, &back, .everything);
    try std.testing.expectEqual(@as(usize, 5), mark.step);
}

test "every answer is the word after the one read" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const pieces = try arena.allocator().alloc(u16, 3 * length);
    for (pieces, 0..) |*piece, i| piece.* = @intCast(i % 2048);
    const window = try Window.at(arena.allocator(), pieces, 11);
    for (window.text, window.answers, 0..) |word, answer, t| {
        try std.testing.expectEqual(@as(usize, word), pieces[11 + t]);
        try std.testing.expectEqual(answer, pieces[11 + t + 1]);
    }
}

test "a checkpoint carries the weights and Adam's averages" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const small: Gpt.Options = .{ .words = 32, .size = 8, .heads = 2, .depth = 1 };
    var rolls: std.Random.DefaultPrng = .init(3);
    var net: Gpt = try .init(arena.allocator(), rolls.random(), small);
    // Something to save: weights that aren't their starting values, and averages that aren't empty.
    for (net.params) |param| for (param.values, 0..) |*value, i| {
        value.* = @as(f64, @floatFromInt(i % 7)) / 10;
    };
    for (net.optimizer.means, 0..) |*mean, i| mean.* = @as(f64, @floatFromInt(i % 5)) / 100;
    for (net.optimizer.squares, 0..) |*square, i| square.* = @as(f64, @floatFromInt(i % 3)) / 1000;
    net.optimizer.count = 42;

    const path = ".test-checkpoint.net";
    defer std.Io.Dir.cwd().deleteFile(std.Io.Threaded.global_single_threaded.io(), path) catch {};
    try save(std.Io.Threaded.global_single_threaded.io(), path, net, .{ .step = 17, .seed = 99, .count = 42, .loss = 1.234 });

    var back: Gpt = try .init(arena.allocator(), rolls.random(), small);
    const mark = try load(std.Io.Threaded.global_single_threaded.io(), arena.allocator(), path, &back, .everything);
    try std.testing.expectEqual(@as(usize, 17), mark.step);
    try std.testing.expectEqual(@as(u64, 99), mark.seed);
    try std.testing.expectEqual(@as(f64, 1.234), mark.loss);
    try std.testing.expectEqual(@as(f64, 42), back.optimizer.count);
    for (net.params, back.params) |param, same| try std.testing.expectEqualSlices(f64, param.values, same.values);
    try std.testing.expectEqualSlices(f64, net.optimizer.means, back.optimizer.means);
    try std.testing.expectEqualSlices(f64, net.optimizer.squares, back.optimizer.squares);
}

test "weights only leaves Adam's averages empty" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const small: Gpt.Options = .{ .words = 32, .size = 8, .heads = 2, .depth = 1 };
    var rolls: std.Random.DefaultPrng = .init(3);
    var net: Gpt = try .init(arena.allocator(), rolls.random(), small);
    for (net.optimizer.means) |*mean| mean.* = 0.5;
    for (net.optimizer.squares) |*square| square.* = 0.25;
    net.optimizer.count = 900;
    const path = ".test-weights-only.net";
    const io = std.Io.Threaded.global_single_threaded.io();
    defer std.Io.Dir.cwd().deleteFile(io, path) catch {};
    try save(io, path, net, .{ .step = 5, .seed = 1, .count = 900, .loss = 2 });

    var back: Gpt = try .init(arena.allocator(), rolls.random(), small);
    _ = try load(io, arena.allocator(), path, &back, .weights_only);
    for (net.params, back.params) |param, same| try std.testing.expectEqualSlices(f64, param.values, same.values);
    // The weights came back; the averages and the count did not.
    try std.testing.expectEqual(@as(f64, 0), back.optimizer.count);
    for (back.optimizer.means) |mean| try std.testing.expectEqual(@as(f64, 0), mean);
    for (back.optimizer.squares) |square| try std.testing.expectEqual(@as(f64, 0), square);
}

test "bits a character divides the cutting out" {
    // Two models with the same bits a character, cut up differently: 1.297 nats over 3.2-byte pieces is the same
    // reading as 1.590 nats over 3.92-byte pieces.
    const one = bitsPerCharacter(1.297, 3.2);
    const other = bitsPerCharacter(1.590, 3.92);
    try std.testing.expectApproxEqAbs(one, other, 0.001);
}
// #endregion test
