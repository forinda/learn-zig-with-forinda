//! Lets any network learn from pictures, judges it with others, and keeps it in a file.
//! A network needs two things for that: its `params`, and a `forward` that gives the scores.

const std = @import("std");
const Allocator = std.mem.Allocator;
const Pictures = @import("digits.zig").Pictures;
const graphs = @import("graph.zig");
const Graph = graphs.Graph;
const Grid = graphs.Grid;
const Optimizer = @import("optimizer.zig").Optimizer;

// #region fill
/// Copies some of the pictures into a batch, a row for each. Bytes from 0 to 255 become numbers from 0 to 1.
pub fn fill(pictures: Pictures, which: []const usize, inputs: Grid, answers: []usize) void {
    for (which, answers, 0..) |i, *answer, row| {
        answer.* = pictures.answers[i];
        for (inputs.values[row * inputs.cols ..][0..inputs.cols], pictures.one(i)) |*x, pixel| x.* = @as(f64, @floatFromInt(pixel)) / 255;
    }
}
// #endregion fill

// #region round
/// One round: every picture once, in small batches and in a new order. Returns the average loss on the way.
pub fn round(scratch: *std.heap.ArenaAllocator, net: anytype, optimizer: *Optimizer, pictures: Pictures, order: []usize, size: usize, random: std.Random) !f64 {
    std.debug.assert(size > 0);
    random.shuffle(usize, order);
    var sum: f64 = 0;
    // Every picture once, so the last batch is whatever is left over: `order.len / size` would drop it, and
    // would train on nothing at all when there are fewer pictures than one batch.
    var batches: usize = 0;
    var start: usize = 0;
    while (start < order.len) : (start += size) {
        const many = @min(size, order.len - start);
        defer _ = scratch.reset(.retain_capacity);
        const inputs: Grid = try .fixed(scratch.allocator(), many, pictures.high * pictures.wide);
        const answers = try scratch.allocator().alloc(usize, many);
        fill(pictures, order[start..][0..many], inputs, answers);
        var graph: Graph = .{ .arena = scratch.allocator() };
        const loss = try graph.cost(try net.forward(&graph, inputs), answers);
        graph.backward(loss);
        optimizer.step(net.params);
        sum += graph.at(loss).values[0];
        batches += 1;
    }
    return sum / @as(f64, @floatFromInt(batches));
}

/// The numbers from 0 up: the order of the pictures before the first round.
pub fn inOrder(arena: Allocator, many: usize) ![]usize {
    const order = try arena.alloc(usize, many);
    for (order, 0..) |*place, i| place.* = i;
    return order;
}
// #endregion round

// #region judge
/// The probability of each digit, for a single picture.
pub fn chances(scratch: *std.heap.ArenaAllocator, net: anytype, picture: []const u8) ![10]f64 {
    defer _ = scratch.reset(.retain_capacity);
    const inputs: Grid = try .fixed(scratch.allocator(), 1, picture.len);
    for (inputs.values, picture) |*x, pixel| x.* = @as(f64, @floatFromInt(pixel)) / 255;
    var graph: Graph = .{ .arena = scratch.allocator() };
    const scores = graph.at(try net.forward(&graph, inputs)).values;
    var out: [10]f64 = undefined;
    for (&out, 0..) |*chance, digit| chance.* = graphs.share(scores, digit);
    return out;
}

/// The part of the first pictures for which the highest score is the right one.
pub fn judge(scratch: *std.heap.ArenaAllocator, net: anytype, pictures: Pictures, first: usize) !f64 {
    var right: f64 = 0;
    for (0..first) |i| {
        const all = try chances(scratch, net, pictures.one(i));
        if (std.mem.findMax(f64, &all) == pictures.answers[i]) right += 1;
    }
    return right / @as(f64, @floatFromInt(first));
}
// #endregion judge

// #region keep
fn count(params: []const Grid) usize {
    var sum: usize = 0;
    for (params) |param| sum += param.values.len;
    return sum;
}

/// All weights, one after another, with 4 bytes each.
fn pack(params: []const Grid, bytes: []u8) void {
    var at: usize = 0;
    for (params) |param| for (param.values) |value| {
        std.mem.writeInt(u32, bytes[at..][0..4], @bitCast(@as(f32, @floatCast(value))), .little);
        at += 4;
    };
}

pub fn save(io: std.Io, arena: Allocator, name: []const u8, params: []const Grid) !void {
    const bytes = try arena.alloc(u8, 4 * count(params));
    pack(params, bytes);
    try std.Io.Dir.cwd().writeFile(io, .{ .sub_path = name, .data = bytes });
}

/// Puts them back into a network with the same sizes.
pub fn restore(bytes: []const u8, params: []const Grid) !void {
    if (bytes.len != 4 * count(params)) return error.AnotherNetwork;
    var at: usize = 0;
    for (params) |param| for (param.values) |*value| {
        value.* = @as(f32, @bitCast(std.mem.readInt(u32, bytes[at..][0..4], .little)));
        at += 4;
    };
}

pub fn load(io: std.Io, arena: Allocator, name: []const u8, params: []const Grid) !void {
    return restore(try std.Io.Dir.cwd().readFileAlloc(io, name, arena, .limited(100_000_000)), params);
}
// #endregion keep

// #region test
const Network = @import("network.zig").Network;

/// Two kinds of tiny pictures: dark on the left (0), and dark on the right (1). Written into `pixels`.
fn halves(random: std.Random, pixels: []u8, answers: []u8) Pictures {
    for (answers, 0..) |*answer, i| {
        answer.* = @intCast(i % 2);
        for (pixels[4 * i ..][0..4], 0..) |*pixel, c| pixel.* = random.uintLessThan(u8, 100) + @as(u8, if (c % 2 == i % 2) 150 else 0);
    }
    return .{ .high = 2, .wide = 2, .pixels = pixels, .answers = answers };
}

test "a round trains on every picture, even when the batch does not divide" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    var prng: std.Random.DefaultPrng = .init(5);
    var pixels: [400]u8 = undefined;
    var answers: [100]u8 = undefined;
    const pictures = halves(prng.random(), &pixels, &answers);
    const net: Network = try .init(arena.allocator(), prng.random(), &.{ 4, 8, 10 });
    var optimizer: Optimizer = try .init(arena.allocator(), .adam, 0.02, net.params);

    // 100 pictures in batches of 32: the old count, order.len / size, was 3, so the last 4 never trained.
    const order = try inOrder(arena.allocator(), 100);
    const loss = try round(&scratch, net, &optimizer, pictures, order, 32, prng.random());
    try std.testing.expect(std.math.isFinite(loss));

    // Fewer pictures than one batch used to mean no batches at all, and an average of nothing.
    const few = try inOrder(arena.allocator(), 7);
    const small = try round(&scratch, net, &optimizer, pictures, few, 32, prng.random());
    try std.testing.expect(std.math.isFinite(small));
}

test "a network learns to tell two kinds of pictures apart" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    var prng: std.Random.DefaultPrng = .init(23);
    var pixels: [400]u8 = undefined;
    var answers: [100]u8 = undefined;
    const pictures = halves(prng.random(), &pixels, &answers);
    const net: Network = try .init(arena.allocator(), prng.random(), &.{ 4, 8, 10 });
    var optimizer: Optimizer = try .init(arena.allocator(), .adam, 0.02, net.params);
    const order = try inOrder(arena.allocator(), 100);
    const before = try round(&scratch, net, &optimizer, pictures, order, 10, prng.random());
    var after: f64 = 0;
    for (0..10) |_| after = try round(&scratch, net, &optimizer, pictures, order, 10, prng.random());
    try std.testing.expect(after < before / 5);
    try std.testing.expectEqual(1, try judge(&scratch, net, pictures, 100));

    // Kept and restored, it gives the same answers, up to what 4 bytes can hold.
    var bytes: [4 * (4 * 8 + 8 + 8 * 10 + 10)]u8 = undefined;
    pack(net.params, &bytes);
    const again: Network = try .init(arena.allocator(), prng.random(), &.{ 4, 8, 10 });
    try restore(&bytes, again.params);
    const a = try chances(&scratch, net, pictures.one(3));
    const b = try chances(&scratch, again, pictures.one(3));
    for (a, b) |x, y| try std.testing.expectApproxEqAbs(x, y, 1e-5);
    try std.testing.expectError(error.AnotherNetwork, restore(bytes[4..], again.params));
}

test "bytes become numbers from 0 to 1" {
    var values: [4]f64 = undefined;
    var answers: [1]usize = undefined;
    fill(.{ .high = 2, .wide = 2, .pixels = &.{ 9, 9, 9, 9, 0, 51, 102, 255 }, .answers = &.{ 1, 7 } }, &.{1}, .{ .rows = 1, .cols = 4, .values = &values, .slopes = &.{} }, &answers);
    try std.testing.expectEqual(7, answers[0]);
    for (values, [_]f64{ 0, 0.2, 0.4, 1 }) |v, wanted| try std.testing.expectApproxEqAbs(wanted, v, 1e-12);
}
// #endregion test
