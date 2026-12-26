//! Filters: each new pixel is a sum of the old one and its neighbours, each with a weight.

const std = @import("std");
const Color = @import("color.zig").Color;
const light = @import("light.zig");
const Picture = @import("picture.zig").Picture;

// #region plane
/// A picture with a single number for each pixel, which may also be a fraction or less than 0.
pub const Plane = struct {
    width: usize,
    height: usize,
    values: []f32,

    pub fn init(gpa: std.mem.Allocator, width: usize, height: usize) !Plane {
        return .{ .width = width, .height = height, .values = try gpa.alloc(f32, width * height) };
    }

    pub fn deinit(plane: Plane, gpa: std.mem.Allocator) void {
        gpa.free(plane.values);
    }

    /// Outside of the plane, you get the value at its edge.
    pub fn at(plane: Plane, x: i32, y: i32) f32 {
        const column: usize = @intCast(std.math.clamp(x, 0, @as(i32, @intCast(plane.width)) - 1));
        const row: usize = @intCast(std.math.clamp(y, 0, @as(i32, @intCast(plane.height)) - 1));
        return plane.values[row * plane.width + column];
    }
};
// #endregion plane

// #region filter
/// Weights for a pixel and its neighbours, row after row. The one in the middle is for the pixel itself.
pub const Weights = struct { width: usize, height: usize, all: []const f32 };

pub const blur3: Weights = .{ .width = 3, .height = 3, .all = &.{
    1.0 / 9.0, 1.0 / 9.0, 1.0 / 9.0,
    1.0 / 9.0, 1.0 / 9.0, 1.0 / 9.0,
    1.0 / 9.0, 1.0 / 9.0, 1.0 / 9.0,
} };

pub const sharpen3: Weights = .{ .width = 3, .height = 3, .all = &.{
    0,  -1, 0,
    -1, 5,  -1,
    0,  -1, 0,
} };

pub fn filter(gpa: std.mem.Allocator, old: Plane, weights: Weights) !Plane {
    const new: Plane = try .init(gpa, old.width, old.height);
    for (new.values, 0..) |*value, i| {
        const x: i32 = @intCast(i % old.width);
        const y: i32 = @intCast(i / old.width);
        value.* = one(old, weights, x, y);
    }
    return new;
}

/// The sum for a single pixel.
fn one(old: Plane, weights: Weights, x: i32, y: i32) f32 {
    const left = x - @as(i32, @intCast(weights.width / 2));
    const top = y - @as(i32, @intCast(weights.height / 2));
    var sum: f32 = 0;
    for (weights.all, 0..) |weight, k| {
        const dx: i32 = @intCast(k % weights.width);
        const dy: i32 = @intCast(k / weights.width);
        sum += weight * old.at(left + dx, top + dy);
    }
    return sum;
}
// #endregion filter

// #region bell
/// Weights in a row that fall off like a bell: `radius` to each side, and together they're 1.
pub fn bell(gpa: std.mem.Allocator, radius: usize) ![]f32 {
    const weights = try gpa.alloc(f32, 2 * radius + 1);
    // Two and a half times this wide, there's hardly anything left.
    const wide = @max(@as(f32, @floatFromInt(radius)) / 2.5, 0.01);
    var sum: f32 = 0;
    for (weights, 0..) |*weight, i| {
        const far = (@as(f32, @floatFromInt(i)) - @as(f32, @floatFromInt(radius))) / wide;
        weight.* = @exp(-far * far / 2);
        sum += weight.*;
    }
    for (weights) |*weight| weight.* /= sum;
    return weights;
}

/// First each row, and then each column of the result.
pub fn blur(gpa: std.mem.Allocator, old: Plane, radius: usize) !Plane {
    const weights = try bell(gpa, radius);
    defer gpa.free(weights);
    const rows = try filter(gpa, old, .{ .width = weights.len, .height = 1, .all = weights });
    defer rows.deinit(gpa);
    return filter(gpa, rows, .{ .width = 1, .height = weights.len, .all = weights });
}
// #endregion bell

// #region sharpen
/// What the blur takes away is what's fine in a picture. So add it once more, `more` times.
pub fn sharpen(gpa: std.mem.Allocator, old: Plane, radius: usize, more: f32) !Plane {
    const new = try blur(gpa, old, radius);
    for (new.values, old.values) |*value, was| value.* = was + more * (was - value.*);
    return new;
}
// #endregion sharpen

// #region colors
/// The light of red, green and blue, each in a plane of its own.
pub fn planes(gpa: std.mem.Allocator, picture: Picture) ![3]Plane {
    var three: [3]Plane = undefined;
    for (&three) |*plane| plane.* = try .init(gpa, picture.width, picture.height);
    for (picture.colors, 0..) |c, i| {
        for (three, [_]u8{ c.r, c.g, c.b }) |plane, n| plane.values[i] = light.amount(n);
    }
    return three;
}

/// And back. Light below 0 is black, and above 1 it's white.
pub fn together(gpa: std.mem.Allocator, three: [3]Plane) !Picture {
    const picture: Picture = try .init(gpa, @intCast(three[0].width), @intCast(three[0].height), .{ .r = 0, .g = 0, .b = 0 });
    for (picture.colors, 0..) |*color, i| color.* = .{
        .r = light.numberFor(three[0].values[i]),
        .g = light.numberFor(three[1].values[i]),
        .b = light.numberFor(three[2].values[i]),
    };
    return picture;
}
// #endregion colors

// #region test
fn testPlane(gpa: std.mem.Allocator) !Plane {
    const plane: Plane = try .init(gpa, 12, 9);
    var random: std.Random.DefaultPrng = .init(41);
    for (plane.values) |*value| value.* = random.random().float(f32);
    return plane;
}

test "one colour stays one colour, also at the edges" {
    const gpa = std.testing.allocator;
    const old: Plane = try .init(gpa, 6, 4);
    defer old.deinit(gpa);
    @memset(old.values, 0.3);
    const blurred = try blur(gpa, old, 3);
    defer blurred.deinit(gpa);
    const sharp = try filter(gpa, old, sharpen3);
    defer sharp.deinit(gpa);
    for (blurred.values, sharp.values) |a, b| {
        try std.testing.expectApproxEqAbs(0.3, a, 1e-5);
        try std.testing.expectApproxEqAbs(0.3, b, 1e-5);
    }
}

test "a single bright pixel shows the weights" {
    const gpa = std.testing.allocator;
    const old: Plane = try .init(gpa, 5, 5);
    defer old.deinit(gpa);
    @memset(old.values, 0);
    old.values[2 * 5 + 2] = 1;
    const sharp = try filter(gpa, old, sharpen3);
    defer sharp.deinit(gpa);
    try std.testing.expectEqual(5, sharp.at(2, 2));
    try std.testing.expectEqual(-1, sharp.at(1, 2));
    try std.testing.expectEqual(0, sharp.at(1, 1));
}

test "two passes give the same as one with all the weights" {
    const gpa = std.testing.allocator;
    const old = try testPlane(gpa);
    defer old.deinit(gpa);
    const weights = try bell(gpa, 2);
    defer gpa.free(weights);
    var square: [25]f32 = undefined;
    for (&square, 0..) |*weight, i| weight.* = weights[i % 5] * weights[i / 5];

    const one_pass = try filter(gpa, old, .{ .width = 5, .height = 5, .all = &square });
    defer one_pass.deinit(gpa);
    const two_passes = try blur(gpa, old, 2);
    defer two_passes.deinit(gpa);
    for (one_pass.values, two_passes.values) |a, b| try std.testing.expectApproxEqAbs(a, b, 1e-5);
}

test "blurring and then sharpening with nothing is the old picture" {
    const gpa = std.testing.allocator;
    const old = try testPlane(gpa);
    defer old.deinit(gpa);
    const same = try sharpen(gpa, old, 2, 0);
    defer same.deinit(gpa);
    try std.testing.expectEqualSlices(f32, old.values, same.values);
}
// #endregion test
