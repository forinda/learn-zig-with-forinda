//! Pictures with only a few colours, and how to choose them.

const std = @import("std");
const Color = @import("color.zig").Color;
const light = @import("light.zig");
const Picture = @import("picture.zig").Picture;

// #region nearest
/// How different two colours are: the distance between them, with red, green and blue as three directions. It's squared,
/// which is enough for comparing.
fn apart(a: Color, b: Color) i32 {
    const r = @as(i32, a.r) - b.r;
    const g = @as(i32, a.g) - b.g;
    const c = @as(i32, a.b) - b.b;
    return r * r + g * g + c * c;
}

/// Which colour of the palette is closest.
pub fn nearest(palette: []const Color, color: Color) usize {
    var best: usize = 0;
    for (palette, 0..) |some, i| {
        if (apart(some, color) < apart(palette[best], color)) best = i;
    }
    return best;
}
// #endregion nearest

// #region dither
/// Each pixel gets a colour of the palette. What's then missing or too much is passed on to the neighbours that are still
/// to come, so that from afar the light is right again.
pub fn dither(gpa: std.mem.Allocator, old: Picture, palette: []const Color) !Picture {
    // What each pixel owes, for this row and the next. One more on each side, so that nobody has to ask for the edge.
    const width: usize = old.width;
    const owed = try gpa.alloc([3]f32, 2 * (width + 2));
    defer gpa.free(owed);
    @memset(owed, @splat(0));
    var here = owed[0 .. width + 2];
    var below = owed[width + 2 ..];

    const new: Picture = try .init(gpa, old.width, old.height, .{ .r = 0, .g = 0, .b = 0 });
    for (0..old.height) |y| {
        for (0..width) |x| {
            const color = old.colors[y * width + x];
            var wanted: [3]f32 = undefined;
            for (&wanted, [_]u8{ color.r, color.g, color.b }, here[x + 1]) |*w, n, some| {
                // Below 0 and above 1 is fine, it's only a debt. But it mustn't grow for ever.
                w.* = std.math.clamp(light.amount(n) + some, -1, 2);
            }
            const got = palette[
                nearest(palette, .{
                    .r = light.numberFor(wanted[0]),
                    .g = light.numberFor(wanted[1]),
                    .b = light.numberFor(wanted[2]),
                })
            ];
            new.colors[y * width + x] = got;
            for (wanted, [_]u8{ got.r, got.g, got.b }, 0..) |w, n, k| {
                const rest = w - light.amount(n);
                here[x + 2][k] += rest * 7.0 / 16.0;
                below[x][k] += rest * 3.0 / 16.0;
                below[x + 1][k] += rest * 5.0 / 16.0;
                below[x + 2][k] += rest * 1.0 / 16.0;
            }
        }
        std.mem.swap([][3]f32, &here, &below);
        @memset(below, @splat(0));
    }
    return new;
}
// #endregion dither

// #region means
/// The first guess: the first pixel's colour, and then always the one that's furthest from all that are chosen.
pub fn guess(picture: Picture, palette: []Color) void {
    palette[0] = picture.colors[0];
    for (1..palette.len) |i| {
        var furthest: i32 = -1;
        for (picture.colors) |color| {
            const far = apart(color, palette[nearest(palette[0..i], color)]);
            if (far > furthest) {
                furthest = far;
                palette[i] = color;
            }
        }
    }
}

/// One round: each pixel goes to its nearest colour, and each colour moves to the middle of its pixels. False if nothing
/// moved.
pub fn round(gpa: std.mem.Allocator, picture: Picture, palette: []Color) !bool {
    const Group = struct { r: u64 = 0, g: u64 = 0, b: u64 = 0, count: u64 = 0 };
    const groups = try gpa.alloc(Group, palette.len);
    defer gpa.free(groups);
    @memset(groups, .{});
    for (picture.colors) |color| {
        const group = &groups[nearest(palette, color)];
        group.r += color.r;
        group.g += color.g;
        group.b += color.b;
        group.count += 1;
    }
    var moved = false;
    for (palette, groups) |*color, group| {
        if (group.count == 0) continue; // nobody chose it, so it stays
        const middle: Color = .{
            .r = @intCast(group.r / group.count),
            .g = @intCast(group.g / group.count),
            .b = @intCast(group.b / group.count),
        };
        if (!std.meta.eql(color.*, middle)) moved = true;
        color.* = middle;
    }
    return moved;
}

/// The colours that suit a picture best. Usually ten or twenty rounds are enough.
pub fn choose(gpa: std.mem.Allocator, picture: Picture, palette: []Color) !void {
    guess(picture, palette);
    for (0..50) |_| if (!try round(gpa, picture, palette)) return;
}
// #endregion means

// #region test
const black: Color = .{ .r = 0, .g = 0, .b = 0 };
const white: Color = .{ .r = 255, .g = 255, .b = 255 };
const red: Color = .{ .r = 200, .g = 30, .b = 30 };

test "an even grey of black and white gives the same light" {
    const gpa = std.testing.allocator;
    for ([_]u8{ 60, 128, 188, 230 }) |n| {
        const old: Picture = try .init(gpa, 64, 64, .{ .r = n, .g = n, .b = n });
        defer old.deinit(gpa);
        const new = try dither(gpa, old, &.{ black, white });
        defer new.deinit(gpa);
        var whites: f32 = 0;
        for (new.colors) |color| whites += @floatFromInt(@intFromBool(color.r == 255));
        try std.testing.expectApproxEqAbs(light.amount(n), whites / (64 * 64), 0.02);
    }
}

test "colours that are in the palette stay as they are" {
    const gpa = std.testing.allocator;
    var colors = [_]Color{ black, red, white, red, red, black };
    const old: Picture = .{ .width = 3, .height = 2, .colors = &colors };
    const new = try dither(gpa, old, &.{ white, red, black });
    defer new.deinit(gpa);
    try std.testing.expectEqualSlices(Color, &colors, new.colors);
}

test "three heaps of colours, and the palette finds their middles" {
    const gpa = std.testing.allocator;
    const picture: Picture = try .init(gpa, 30, 10, black);
    defer picture.deinit(gpa);
    var random: std.Random.DefaultPrng = .init(43);
    for (picture.colors, 0..) |*color, i| {
        const middle = ([_]Color{ black, red, white })[i % 3];
        const off = random.random().uintLessThan(u8, 20);
        color.* = .{ .r = @min(middle.r +| off, 235 + off), .g = middle.g -| off, .b = middle.b };
    }
    var palette: [3]Color = undefined;
    try choose(gpa, picture, &palette);
    for ([_]Color{ black, red, white }) |wanted| {
        try std.testing.expect(apart(palette[nearest(&palette, wanted)], wanted) < 600);
    }
}

test "more colours than the picture has" {
    const gpa = std.testing.allocator;
    var colors = [_]Color{ red, red, white };
    var palette: [5]Color = undefined;
    try choose(gpa, .{ .width = 3, .height = 1, .colors = &colors }, &palette);
    try std.testing.expectEqual(red, palette[nearest(&palette, red)]);
    try std.testing.expectEqual(white, palette[nearest(&palette, white)]);
}
// #endregion test
