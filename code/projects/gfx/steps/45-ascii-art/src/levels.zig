//! Dark and bright: how the numbers of a grey picture are spread, and how to spread them better.

const std = @import("std");
const Color = @import("color.zig").Color;
const photo = @import("photo.zig");
const Picture = @import("picture.zig").Picture;

// #region count
/// The picture as grey numbers, one for each pixel.
pub fn numbers(gpa: std.mem.Allocator, picture: Picture) ![]u8 {
    const all = try gpa.alloc(u8, picture.colors.len);
    for (all, picture.colors) |*n, color| n.* = photo.gray(color).r;
    return all;
}

/// How often there's each number from 0 to 255: a **histogram**.
pub const Counts = [256]u32;

pub fn count(all: []const u8) Counts {
    var counts: Counts = @splat(0);
    for (all) |n| counts[n] += 1;
    return counts;
}
// #endregion count

// #region change
/// For each of the 256 numbers, the one that takes its place.
pub const Change = [256]u8;

pub fn apply(change: Change, picture: Picture) void {
    for (picture.colors) |*c| c.* = .{ .r = change[c.r], .g = change[c.g], .b = change[c.b] };
}

/// The darkest number becomes 0, the brightest 255, and the rest goes along. The outermost pixels, one in 200 at each
/// end, don't count. So a single speck can't spoil it.
pub fn stretch(counts: Counts) Change {
    const few = total(counts) / 200;
    var low: usize = 0;
    var below: u32 = counts[0];
    while (low < 255 and below <= few) {
        low += 1;
        below += counts[low];
    }
    var high: usize = 255;
    var above: u32 = counts[255];
    while (high > 0 and above <= few) {
        high -= 1;
        above += counts[high];
    }
    var change: Change = undefined;
    for (&change, 0..) |*to, n| {
        // Only one number in the whole picture: there's nothing to stretch.
        to.* = if (high <= low) @intCast(n) else @intCast((std.math.clamp(n, low, high) - low) * 255 / (high - low));
    }
    return change;
}

/// Each number becomes the share of pixels that are darker or as dark. Afterwards, all numbers are used about equally.
pub fn evenOut(counts: Counts) Change {
    const all = total(counts);
    var change: Change = undefined;
    var sofar: u64 = 0;
    for (&change, counts) |*to, some| {
        sofar += some;
        to.* = if (all == 0) 0 else @intCast(sofar * 255 / all);
    }
    return change;
}

fn total(counts: Counts) u32 {
    var sum: u32 = 0;
    for (counts) |some| sum += some;
    return sum;
}
// #endregion change

// #region split
/// The best place to cut the picture into dark and bright: everything above it is bright. It's where the two heaps are
/// furthest apart, and a heap counts for more the larger it is.
pub fn split(counts: Counts) u8 {
    var sum: f64 = 0;
    for (counts, 0..) |some, n| sum += @floatFromInt(some * n);
    const all: f64 = @floatFromInt(total(counts));

    var best: f64 = -1;
    var at: u8 = 0;
    var dark: f64 = 0; // how many pixels are in the dark heap
    var dark_sum: f64 = 0; // and what their numbers add up to
    for (counts, 0..) |some, n| {
        dark += @floatFromInt(some);
        dark_sum += @floatFromInt(some * n);
        const bright = all - dark;
        if (dark == 0 or bright == 0) continue;
        const apart = (sum - dark_sum) / bright - dark_sum / dark;
        const good = dark * bright * apart * apart;
        if (good > best) {
            best = good;
            at = @intCast(n);
        }
    }
    return at;
}

/// White above `at`, and black for the rest.
pub fn blackAndWhite(at: u8) Change {
    var change: Change = undefined;
    for (&change, 0..) |*to, n| to.* = if (n > at) 255 else 0;
    return change;
}
// #endregion split

// #region test
test "the counts add up to the number of pixels" {
    const counts = count(&.{ 3, 3, 200, 0, 255, 3 });
    try std.testing.expectEqual(3, counts[3]);
    try std.testing.expectEqual(6, total(counts));
}

test "stretched, a dull picture goes from black to white" {
    const change = stretch(count(&.{ 100, 110, 120, 150 }));
    try std.testing.expectEqual(0, change[100]);
    try std.testing.expectEqual(51, change[110]);
    try std.testing.expectEqual(255, change[150]);
    // Outside of that, nothing goes over.
    try std.testing.expectEqual(0, change[7]);
    try std.testing.expectEqual(255, change[200]);
    // One colour stays as it is.
    try std.testing.expectEqual(90, stretch(count(&.{ 90, 90, 90 }))[90]);
}

test "one white speck in 1000 pixels doesn't matter" {
    var all: [1000]u8 = undefined;
    for (&all, 0..) |*n, i| n.* = if (i % 2 == 0) 40 else 80;
    all[500] = 255;
    const change = stretch(count(&all));
    try std.testing.expectEqual(0, change[40]);
    try std.testing.expectEqual(255, change[80]);
}

test "evened out, brighter stays brighter, and the brightest is white" {
    const change = evenOut(count(&.{ 10, 11, 11, 12, 13, 13, 13, 13 }));
    try std.testing.expectEqual(31, change[10]);
    try std.testing.expectEqual(255, change[13]);
    for (change[0..255], change[1..]) |a, b| try std.testing.expect(a <= b);
}

test "two heaps are cut between them" {
    const at = split(count(&.{ 20, 22, 25, 21, 180, 190, 200 }));
    try std.testing.expect(at >= 25 and at < 180);
    const change = blackAndWhite(at);
    try std.testing.expectEqual(0, change[25]);
    try std.testing.expectEqual(255, change[180]);
}
// #endregion test
