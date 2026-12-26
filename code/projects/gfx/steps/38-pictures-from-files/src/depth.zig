//! A picture that remembers how near everything in it is.

const std = @import("std");
const Arrow3 = @import("ball.zig").Arrow3;
const Camera = @import("camera.zig").Camera;
const Color = @import("color.zig").Color;
const fill = @import("fill.zig");
const picture_ = @import("picture.zig");
const Picture = picture_.Picture;
const Pixel = picture_.Pixel;

// #region depth
pub const DepthPicture = struct {
    picture: Picture,
    /// For each pixel, 1 divided by how far ahead it is: 0.5 for 2 metres, and 0 for nothing there yet.
    nearness: []f32,

    pub fn init(gpa: std.mem.Allocator, width: u31, height: u31) !DepthPicture {
        const picture: Picture = try .init(gpa, width, height, undefined);
        errdefer picture.deinit(gpa);
        return .{ .picture = picture, .nearness = try gpa.alloc(f32, picture.colors.len) };
    }

    pub fn deinit(deep: DepthPicture, gpa: std.mem.Allocator) void {
        gpa.free(deep.nearness);
        deep.picture.deinit(gpa);
    }

    /// Empty again, for the next frame.
    pub fn clear(deep: DepthPicture, color: Color) void {
        @memset(deep.picture.colors, color);
        deep.forget();
    }

    /// Keeps the colours, but not how near they are.
    pub fn forget(deep: DepthPicture) void {
        @memset(deep.nearness, 0);
    }

    /// Paints a pixel, unless something nearer is there already.
    pub fn set(deep: DepthPicture, p: Pixel, nearness: f32, color: Color) void {
        const spot = deep.picture.at(p) orelse return;
        const i = spot - deep.picture.colors.ptr;
        if (nearness <= deep.nearness[i]) return;
        deep.nearness[i] = nearness;
        spot.* = color;
    }

    // #region triangle
    pub const Corner = struct { at: Arrow3, color: Color };

    /// A triangle in space, all in one colour.
    pub fn triangle(deep: DepthPicture, camera: Camera, places: [3]Arrow3, color: Color) void {
        var corners: [3]Corner = undefined;
        for (&corners, places) |*corner, place| corner.* = .{ .at = place, .color = color };
        deep.blended(camera, corners);
    }

    /// A triangle in space, whose corners' colours run into each other. If a corner is behind you, it's left out.
    pub fn blended(deep: DepthPicture, camera: Camera, corners: [3]Corner) void {
        var pixels_at: [3]Pixel = undefined;
        var near: [3]f32 = undefined;
        for (corners, &pixels_at, &near) |corner, *p, *n| {
            p.* = camera.see(corner.at) orelse return;
            n.* = 1 / (corner.at[2] - camera.at[2]);
        }
        var pixels = fill.Pixels.of(deep.picture, pixels_at) orelse return;
        while (pixels.next()) |spot| {
            const s = spot.shares;
            const nearness = near[0] * s[0] + near[1] * s[1] + near[2] * s[2];
            // A near corner counts for more than its share on the screen.
            const shares = [3]f32{ s[0] * near[0] / nearness, s[1] * near[1] / nearness, s[2] * near[2] / nearness };
            deep.set(spot.at, nearness, fill.mixed(.{ corners[0].color, corners[1].color, corners[2].color }, shares));
        }
    }
    // #endregion triangle
};
// #endregion depth

// #region test
const black: Color = .{ .r = 0, .g = 0, .b = 0 };
const red: Color = .{ .r = 255, .g = 0, .b = 0 };
const blue: Color = .{ .r = 0, .g = 0, .b = 255 };
// One metre at a distance of one metre is 50 pixels.
const eye: Camera = .of(100, 100, .{ 0, 0, 0 }, 90);

test "two triangles go through each other, and the order makes no difference" {
    const gpa = std.testing.allocator;
    const one: DepthPicture = try .init(gpa, 100, 100);
    defer one.deinit(gpa);
    const other: DepthPicture = try .init(gpa, 100, 100);
    defer other.deinit(gpa);
    one.clear(black);
    other.clear(black);

    // One is near on the left, the other on the right.
    const falling = [3]Arrow3{ .{ -2, -2, 3 }, .{ -2, 2, 3 }, .{ 4, 0, 6 } };
    const rising = [3]Arrow3{ .{ 2, -2, 3 }, .{ 2, 2, 3 }, .{ -4, 0, 7 } };
    one.triangle(eye, falling, red);
    one.triangle(eye, rising, blue);
    other.triangle(eye, rising, blue);
    other.triangle(eye, falling, red);

    try std.testing.expectEqualSlices(Color, one.picture.colors, other.picture.colors);
    try std.testing.expectEqual(red, one.picture.at(.{ .x = 30, .y = 50 }).?.*);
    try std.testing.expectEqual(blue, one.picture.at(.{ .x = 70, .y = 50 }).?.*);
}

test "halfway on the screen isn't halfway there" {
    const gpa = std.testing.allocator;
    const deep: DepthPicture = try .init(gpa, 100, 100);
    defer deep.deinit(gpa);
    deep.clear(black);
    // A floor that's 1 metre below your eye, from 2 to 10 metres away: from row 75 up to row 55.
    deep.triangle(eye, .{ .{ -2, -1, 2 }, .{ 2, -1, 2 }, .{ 0, -1, 10 } }, red);
    const away = 1 / deep.nearness[65 * 100 + 50];
    try std.testing.expectApproxEqAbs(3.33, away, 0.01);
}

test "a new frame has forgotten the last one" {
    const gpa = std.testing.allocator;
    const deep: DepthPicture = try .init(gpa, 2, 1);
    defer deep.deinit(gpa);
    deep.clear(black);
    deep.set(.{ .x = 0, .y = 0 }, 0.5, red);
    deep.set(.{ .x = 0, .y = 0 }, 0.4, blue);
    try std.testing.expectEqual(red, deep.picture.colors[0]);
    deep.clear(black);
    deep.set(.{ .x = 0, .y = 0 }, 0.4, blue);
    try std.testing.expectEqual(blue, deep.picture.colors[0]);
}
// #endregion test
