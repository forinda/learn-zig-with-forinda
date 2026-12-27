//! What a network gets wrong, and why: who it mixes up, where it looks, and what its filters like best.

const std = @import("std");
const Allocator = std.mem.Allocator;
const Graph = @import("graph.zig").Graph;
const Grid = @import("graph.zig").Grid;
const Id = @import("graph.zig").Id;
const Pictures = @import("digits.zig").Pictures;
const sights = @import("sight.zig");
const training = @import("training.zig");

// #region confusion
/// How often each thing was taken for each other one.
pub const Confusion = struct {
    /// The row is what it is, the column what the network said.
    counts: [10][10]usize = @splat(@splat(0)),

    pub const Pair = struct { a: usize, b: usize, count: usize };

    pub fn add(confusion: *Confusion, is: usize, said: usize) void {
        confusion.counts[is][said] += 1;
    }

    /// Of all photos that show this thing, which part did it find?
    pub fn recall(confusion: Confusion, thing: usize) f64 {
        var all: usize = 0;
        for (confusion.counts[thing]) |count| all += count;
        return part(confusion.counts[thing][thing], all);
    }

    /// And if it says this thing, how often is that right?
    pub fn precision(confusion: Confusion, thing: usize) f64 {
        var all: usize = 0;
        for (confusion.counts) |row| all += row[thing];
        return part(confusion.counts[thing][thing], all);
    }

    fn part(some: usize, all: usize) f64 {
        return if (all == 0) 0 else @as(f64, @floatFromInt(some)) / @as(f64, @floatFromInt(all));
    }

    /// All pairs, those that are mixed up most often first. It counts both ways: a for b, and b for a.
    pub fn pairs(confusion: Confusion) [45]Pair {
        var out: [45]Pair = undefined;
        var n: usize = 0;
        for (0..10) |a| for (a + 1..10) |b| {
            out[n] = .{ .a = a, .b = b, .count = confusion.counts[a][b] + confusion.counts[b][a] };
            n += 1;
        };
        std.mem.sort(Pair, &out, {}, struct {
            fn more(_: void, x: Pair, y: Pair) bool {
                return x.count > y.count;
            }
        }.more);
        return out;
    }
};
// #endregion confusion

// #region worst
pub const Guess = struct { photo: usize, is: usize, said: usize, sure: f64 };

/// What the network says to the first `many` photos.
pub fn ask(arena: Allocator, scratch: *std.heap.ArenaAllocator, net: anytype, photos: Pictures, many: usize) ![]Guess {
    const guesses = try arena.alloc(Guess, many);
    for (guesses, 0..) |*guess, i| {
        const chances = try training.chances(scratch, net, photos.one(i));
        const said = std.mem.findMax(f64, &chances);
        guess.* = .{ .photo = i, .is = photos.answers[i], .said = said, .sure = chances[said] };
    }
    return guesses;
}

/// Only the wrong ones, and first of all those where the network was most sure.
pub fn worst(arena: Allocator, guesses: []const Guess) ![]Guess {
    var out: std.ArrayList(Guess) = .empty;
    for (guesses) |guess| if (guess.said != guess.is) try out.append(arena, guess);
    std.mem.sort(Guess, out.items, {}, struct {
        fn surer(_: void, x: Guess, y: Guess) bool {
            return x.sure > y.sure;
        }
    }.surer);
    return out.toOwnedSlice(arena);
}
// #endregion worst

// #region cover
/// The photo with a grey square over it, 8 pixels wide.
pub fn covered(photo: *const [3072]u8, top: usize, left: usize) [3072]u8 {
    var out = photo.*;
    for (0..3) |colour| {
        for (top..@min(32, top + 8)) |row| {
            for (left..@min(32, left + 8)) |column| out[1024 * colour + 32 * row + column] = 128;
        }
    }
    return out;
}

/// How far the chance of `thing` falls, for each of 7 x 7 places of the square. They're 4 pixels apart.
pub fn matters(scratch: *std.heap.ArenaAllocator, net: anytype, photo: *const [3072]u8, thing: usize) ![49]f64 {
    const before = (try training.chances(scratch, net, photo))[thing];
    var out: [49]f64 = undefined;
    for (&out, 0..) |*fall, i| {
        fall.* = before - (try training.chances(scratch, net, &covered(photo, i / 7 * 4, i % 7 * 4)))[thing];
    }
    return out;
}
// #endregion cover

// #region likes
pub const Liked = struct { photo: usize = 0, row: usize = 0, column: usize = 0, value: f64 = -std.math.inf(f64) };

/// For each filter of each stage, the three photos in which it found the most, and where. There are `first`, 2 `first` and
/// 4 `first` filters, one stage after the other.
pub fn likes(arena: Allocator, scratch: *std.heap.ArenaAllocator, sight: sights.Sight, photos: Pictures, many: usize) ![][3]Liked {
    const first = sight.params[0].rows;
    const out = try arena.alloc([3]Liked, 7 * first);
    @memset(out, @splat(.{}));
    for (0..many) |i| {
        defer _ = scratch.reset(.retain_capacity);
        const inputs: Grid = try .fixed(scratch.allocator(), 1, 3072);
        for (inputs.values, photos.one(i)) |*x, pixel| x.* = @as(f64, @floatFromInt(pixel)) / 255;
        var graph: Graph = .{ .arena = scratch.allocator() };
        var seen: [3]Id = undefined;
        _ = try sight.look(&graph, inputs, &seen);
        var filter: usize = 0;
        for (seen, 0..) |id, stage| {
            const side = @as(usize, 16) >> @intCast(stage);
            var layers = std.mem.window(f64, graph.at(id).values, side * side, side * side);
            while (layers.next()) |found| : (filter += 1) {
                const place = std.mem.findMax(f64, found);
                var one: Liked = .{ .photo = i, .row = place / side, .column = place % side, .value = found[place] };
                // It moves up until there's a better one before it.
                for (&out[filter]) |*other| if (one.value > other.value) std.mem.swap(Liked, &one, other);
            }
        }
    }
    return out;
}
// #endregion likes

// #region test
test "who was taken for whom" {
    var confusion: Confusion = .{};
    // Four cats, one of them taken for a dog. Two dogs, one of them taken for a cat.
    for ([_][2]usize{ .{ 3, 3 }, .{ 3, 3 }, .{ 3, 3 }, .{ 3, 5 }, .{ 5, 5 }, .{ 5, 3 } }) |one| confusion.add(one[0], one[1]);
    try std.testing.expectEqual(0.75, confusion.recall(3));
    try std.testing.expectEqual(0.75, confusion.precision(3));
    try std.testing.expectEqual(0.5, confusion.recall(5));
    try std.testing.expectEqual(0, confusion.recall(9)); // no trucks at all
    try std.testing.expectEqual(Confusion.Pair{ .a = 3, .b = 5, .count = 2 }, confusion.pairs()[0]);
}

test "the worst mistakes first, and nothing that's right" {
    const guesses = [_]Guess{
        .{ .photo = 0, .is = 1, .said = 1, .sure = 0.99 },
        .{ .photo = 1, .is = 1, .said = 9, .sure = 0.4 },
        .{ .photo = 2, .is = 3, .said = 5, .sure = 0.9 },
    };
    const wrong = try worst(std.testing.allocator, &guesses);
    defer std.testing.allocator.free(wrong);
    try std.testing.expectEqual(2, wrong.len);
    try std.testing.expectEqual(2, wrong[0].photo);
}

/// It only looks at a single pixel: the red one in row 13, column 9.
const OnePixel = struct {
    params: []Grid = &.{},
    pub fn forward(_: OnePixel, graph: *Graph, inputs: Grid) !Id {
        const scores: Grid = try .fixed(graph.arena, 1, 10);
        @memset(scores.values, 0);
        scores.values[4] = 5 * inputs.values[32 * 13 + 9];
        return graph.leaf(scores);
    }
};

test "covering finds the place that matters" {
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    const photo: [3072]u8 = @splat(255);
    const falls = try matters(&scratch, OnePixel{}, &photo, 4);
    for (falls, 0..) |fall, i| {
        const row = i / 7 * 4;
        const column = i % 7 * 4;
        const over = row <= 13 and 13 < row + 8 and column <= 9 and 9 < column + 8;
        try std.testing.expectEqual(over, fall > 0.1);
    }
}

test "three photos for each filter, the best one first" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    var prng: std.Random.DefaultPrng = .init(26);
    const pixels = try arena.allocator().alloc(u8, 5 * 3072);
    prng.random().bytes(pixels);
    const answers: [5]u8 = @splat(0);
    const sight: sights.Sight = try .init(arena.allocator(), prng.random(), 2);
    const all = try likes(arena.allocator(), &scratch, sight, .{ .high = 96, .wide = 32, .pixels = pixels, .answers = &answers }, 5);
    try std.testing.expectEqual(14, all.len);
    for (all) |three| {
        try std.testing.expect(three[0].value >= three[1].value and three[1].value >= three[2].value);
        try std.testing.expect(three[0].photo != three[1].photo and three[1].photo != three[2].photo);
    }
}
// #endregion test
