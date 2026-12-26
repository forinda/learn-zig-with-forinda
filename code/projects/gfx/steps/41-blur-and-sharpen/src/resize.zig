//! Pictures in another size.

const std = @import("std");
const Color = @import("color.zig").Color;
const light = @import("light.zig");
const Picture = @import("picture.zig").Picture;

// #region place
/// Where the middle of new pixel `i` lies among the old ones. A whole number is the middle of an old pixel.
fn placeOf(i: usize, old: u31, new: u31) f32 {
    const each = @as(f32, @floatFromInt(old)) / @as(f32, @floatFromInt(new));
    return (@as(f32, @floatFromInt(i)) + 0.5) * each - 0.5;
}
// #endregion place

// #region nearest
/// Each new pixel takes the old one that's nearest.
pub fn nearest(gpa: std.mem.Allocator, old: Picture, width: u31, height: u31) !Picture {
    const new: Picture = try .init(gpa, width, height, black);
    for (new.colors, 0..) |*color, i| {
        // Rounding the middle, without leaving whole numbers.
        const x = (2 * (i % width) + 1) * old.width / (2 * @as(usize, width));
        const y = (2 * (i / width) + 1) * old.height / (2 * @as(usize, height));
        color.* = old.colors[y * old.width + x];
    }
    return new;
}
// #endregion nearest

// #region between
/// Each new pixel mixes the four old ones around it, and the closer one counts more.
pub fn between(gpa: std.mem.Allocator, old: Picture, width: u31, height: u31) !Picture {
    const new: Picture = try .init(gpa, width, height, black);
    for (new.colors, 0..) |*color, i| {
        const x = Pair.at(placeOf(i % width, old.width, width), old.width);
        const y = Pair.at(placeOf(i / width, old.height, height), old.height);
        const above = light.mix(old.colors[y.a * old.width + x.a], old.colors[y.a * old.width + x.b], x.part);
        const below = light.mix(old.colors[y.b * old.width + x.a], old.colors[y.b * old.width + x.b], x.part);
        color.* = light.mix(above, below, y.part);
    }
    return new;
}

/// Two neighbours, and how far it is from the first to the second.
const Pair = struct {
    a: usize,
    b: usize,
    part: f32,

    fn at(place: f32, count: u31) Pair {
        // Outside of the outermost middles, there's only one neighbour.
        const inside = std.math.clamp(place, 0, @as(f32, @floatFromInt(count - 1)));
        const a: usize = @intFromFloat(inside);
        return .{ .a = a, .b = @min(a + 1, count - 1), .part = inside - @floor(inside) };
    }
};
// #endregion between

// #region average
/// Each new pixel is the middle of all the old ones that it covers, and one that's half covered counts half. For making a
/// picture smaller.
pub fn average(gpa: std.mem.Allocator, old: Picture, width: u31, height: u31) !Picture {
    const new: Picture = try .init(gpa, width, height, black);
    const across = @as(f32, @floatFromInt(old.width)) / @as(f32, @floatFromInt(width));
    const down = @as(f32, @floatFromInt(old.height)) / @as(f32, @floatFromInt(height));
    for (new.colors, 0..) |*color, i| {
        const left = @as(f32, @floatFromInt(i % width)) * across;
        const top = @as(f32, @floatFromInt(i / width)) * down;
        var sum: [3]f32 = @splat(0);
        var covered: f32 = 0;
        var y: usize = @intFromFloat(top);
        while (y < old.height and @as(f32, @floatFromInt(y)) < top + down) : (y += 1) {
            var x: usize = @intFromFloat(left);
            while (x < old.width and @as(f32, @floatFromInt(x)) < left + across) : (x += 1) {
                const part = overlap(x, left, across) * overlap(y, top, down);
                const c = old.colors[y * old.width + x];
                for (&sum, [_]u8{ c.r, c.g, c.b }) |*s, n| s.* += part * light.amount(n);
                covered += part;
            }
        }
        color.* = .{
            .r = light.numberFor(sum[0] / covered),
            .g = light.numberFor(sum[1] / covered),
            .b = light.numberFor(sum[2] / covered),
        };
    }
    return new;
}

/// How much of old pixel `i` lies between `start` and `start + long`.
fn overlap(i: usize, start: f32, long: f32) f32 {
    const from: f32 = @floatFromInt(i);
    return @max(@min(from + 1, start + long) - @max(from, start), 0);
}
// #endregion average

const black: Color = .{ .r = 0, .g = 0, .b = 0 };

// #region test
const white: Color = .{ .r = 255, .g = 255, .b = 255 };
const orange: Color = .{ .r = 255, .g = 128, .b = 0 };
const ways = [_]*const fn (std.mem.Allocator, Picture, u31, u31) std.mem.Allocator.Error!Picture{ nearest, between, average };

test "one colour stays one colour, whatever the size" {
    const gpa = std.testing.allocator;
    const old: Picture = try .init(gpa, 7, 5, orange);
    defer old.deinit(gpa);
    for (ways) |way| for ([_][2]u31{ .{ 3, 2 }, .{ 7, 5 }, .{ 20, 31 }, .{ 1, 1 } }) |size| {
        const new = try way(gpa, old, size[0], size[1]);
        defer new.deinit(gpa);
        for (new.colors) |color| try std.testing.expectEqual(orange, color);
    };
}

test "the same size is the same picture" {
    const gpa = std.testing.allocator;
    const old: Picture = try .init(gpa, 4, 3, black);
    defer old.deinit(gpa);
    for (old.colors, 0..) |*color, i| if (i % 3 == 0) {
        color.* = if (i % 2 == 0) white else orange;
    };
    for (ways) |way| {
        const new = try way(gpa, old, 4, 3);
        defer new.deinit(gpa);
        try std.testing.expectEqualSlices(Color, old.colors, new.colors);
    }
}

test "black and white stripes, half as large" {
    const gpa = std.testing.allocator;
    const old: Picture = try .init(gpa, 8, 1, black);
    defer old.deinit(gpa);
    for (old.colors, 0..) |*color, i| if (i % 2 == 1) {
        color.* = white;
    };
    // The nearest ones are all white, so the black stripes are gone.
    const some = try nearest(gpa, old, 4, 1);
    defer some.deinit(gpa);
    for (some.colors) |color| try std.testing.expectEqual(white, color);
    // The average has half of the light.
    const all = try average(gpa, old, 4, 1);
    defer all.deinit(gpa);
    for (all.colors) |color| try std.testing.expectEqual(188, color.r);
}

test "between black and white there are steps" {
    const gpa = std.testing.allocator;
    var colors = [_]Color{ black, white };
    const new = try between(gpa, .{ .width = 2, .height = 1, .colors = &colors }, 8, 1);
    defer new.deinit(gpa);
    try std.testing.expectEqual(black, new.colors[0]);
    try std.testing.expectEqual(white, new.colors[7]);
    for (new.colors[0..7], new.colors[1..]) |a, b| try std.testing.expect(a.r <= b.r);
    try std.testing.expect(new.colors[3].r > 0 and new.colors[3].r < new.colors[4].r);
}
// #endregion test
