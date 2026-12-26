//! Something to look at: a "photo" of coins on a table, with a lamp at one side and the noise of a cheap camera.

const std = @import("std");
const Color = @import("color.zig").Color;
const light = @import("light.zig");
const Picture = @import("picture.zig").Picture;

// #region coins
pub const Coin = struct { x: f32, y: f32, radius: f32, color: Color };

const gold: Color = .{ .r = 226, .g = 180, .b = 84 };
const copper: Color = .{ .r = 205, .g = 125, .b = 85 };
const silver: Color = .{ .r = 208, .g = 211, .b = 216 };
const table: Color = .{ .r = 70, .g = 88, .b = 82 };

/// For a photo of 80 x 60 pixels.
pub const coins = [_]Coin{
    .{ .x = 14, .y = 14, .radius = 8, .color = gold },
    .{ .x = 38, .y = 11, .radius = 6, .color = copper },
    .{ .x = 61, .y = 15, .radius = 9, .color = silver },
    .{ .x = 27, .y = 30, .radius = 7, .color = silver },
    .{ .x = 50, .y = 34, .radius = 8, .color = gold },
    .{ .x = 71, .y = 40, .radius = 6, .color = copper },
    .{ .x = 12, .y = 47, .radius = 9, .color = gold },
    .{ .x = 68, .y = 54, .radius = 5, .color = silver },
    // These two touch.
    .{ .x = 34, .y = 49, .radius = 6, .color = copper },
    .{ .x = 44.6, .y = 51, .radius = 5, .color = silver },
};

/// `times` as large as 80 x 60. `noise` is how much each pixel is off at most, and 0 is a perfect camera.
pub fn photo(gpa: std.mem.Allocator, times: u31, noise: f32) !Picture {
    const picture: Picture = try .init(gpa, 80 * times, 60 * times, table);
    var random: std.Random.DefaultPrng = .init(38);
    const each = @as(f32, @floatFromInt(times));
    for (picture.colors, 0..) |*color, i| {
        const x = (@as(f32, @floatFromInt(i % picture.width)) + 0.5) / each;
        const y = (@as(f32, @floatFromInt(i / picture.width)) + 0.5) / each;
        // The lamp stands on the left, so it gets darker to the right.
        const lamp = 1 - 0.6 * x / 80;
        const some = at(x, y);
        const off = noise * (2 * random.random().float(f32) - 1);
        color.* = .{ .r = seen(some.r, lamp, off), .g = seen(some.g, lamp, off), .b = seen(some.b, lamp, off) };
    }
    return picture;
}

fn at(x: f32, y: f32) Color {
    for (coins) |coin| {
        const from = std.math.hypot(x - coin.x, y - coin.y);
        if (from > coin.radius) continue;
        // A rim that's a little darker, and a shine on the upper left.
        const rim: f32 = if (from > coin.radius - 1.2) 0.75 else 1;
        const shine = 1 - 0.18 * ((x - coin.x) + (y - coin.y)) / coin.radius;
        return light.mix(.{ .r = 0, .g = 0, .b = 0 }, coin.color, @min(rim * shine, 1));
    }
    return table;
}

fn seen(n: u8, lamp: f32, off: f32) u8 {
    return light.numberFor(light.amount(n) * lamp * (1 + off));
}
// #endregion coins

// #region test
test "the same photo each time, and it's darker on the right" {
    const gpa = std.testing.allocator;
    const one = try photo(gpa, 1, 0.2);
    defer one.deinit(gpa);
    const two = try photo(gpa, 1, 0.2);
    defer two.deinit(gpa);
    try std.testing.expectEqualSlices(Color, one.colors, two.colors);
    const clean = try photo(gpa, 1, 0);
    defer clean.deinit(gpa);
    try std.testing.expect(clean.colors[0].g > clean.colors[79].g);
}
// #endregion test
