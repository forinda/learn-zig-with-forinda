//! Finds the edges in a picture: where dark meets bright.

const std = @import("std");
const filter_ = @import("filter.zig");
const Plane = filter_.Plane;
const photo = @import("photo.zig");
const Picture = @import("picture.zig").Picture;

/// Grey numbers from 0 to 1, as your eyes count them and not as light. So an edge in the shade counts as well.
pub fn gray(gpa: std.mem.Allocator, picture: Picture) !Plane {
    const plane: Plane = try .init(gpa, picture.width, picture.height);
    for (plane.values, picture.colors) |*value, color| value.* = @as(f32, @floatFromInt(photo.gray(color).r)) / 255;
    return plane;
}

// #region slope
/// How steeply it gets brighter to the right, and downwards.
pub const Slope = struct {
    right: Plane,
    down: Plane,

    /// Right side minus left side, and the middle row counts twice.
    const to_right: filter_.Weights = .{ .width = 3, .height = 3, .all = &.{
        -1, 0, 1,
        -2, 0, 2,
        -1, 0, 1,
    } };
    const to_below: filter_.Weights = .{ .width = 3, .height = 3, .all = &.{
        -1, -2, -1,
        0,  0,  0,
        1,  2,  1,
    } };

    pub fn of(gpa: std.mem.Allocator, plane: Plane) !Slope {
        const right = try filter_.filter(gpa, plane, to_right);
        errdefer right.deinit(gpa);
        return .{ .right = right, .down = try filter_.filter(gpa, plane, to_below) };
    }

    pub fn deinit(slope: Slope, gpa: std.mem.Allocator) void {
        slope.right.deinit(gpa);
        slope.down.deinit(gpa);
    }

    /// Two sides of a triangle, and this is the long one: how steep it is in the steepest direction.
    pub fn steepness(slope: Slope, gpa: std.mem.Allocator) !Plane {
        const steep: Plane = try .init(gpa, slope.right.width, slope.right.height);
        for (steep.values, slope.right.values, slope.down.values) |*value, x, y| value.* = std.math.hypot(x, y);
        return steep;
    }
};
// #endregion slope

// #region thin
/// Keeps only the ridges: a pixel stays if it's steeper than its two neighbours across the edge.
pub fn thin(gpa: std.mem.Allocator, slope: Slope, steep: Plane) !Plane {
    const ridges: Plane = try .init(gpa, steep.width, steep.height);
    for (ridges.values, steep.values, slope.right.values, slope.down.values, 0..) |*value, here, x, y, i| {
        value.* = 0;
        if (here == 0) continue;
        // One step across the edge, to one of the eight neighbours.
        const dx: i32 = @intFromFloat(@round(x / here));
        const dy: i32 = @intFromFloat(@round(y / here));
        const column: i32 = @intCast(i % steep.width);
        const row: i32 = @intCast(i / steep.width);
        const before = steep.at(column - dx, row - dy);
        const after = steep.at(column + dx, row + dy);
        // If two are equally steep, only the first one stays. Rounding mustn't decide that, so a tiny bit doesn't count.
        const tiny = 1e-4;
        if (here > before + tiny and here + tiny >= after) value.* = here;
    }
    return ridges;
}
// #endregion thin

// #region follow
/// A line starts where it's steeper than `high`, and it goes on as long as it's steeper than `low`. True is an edge.
pub fn follow(gpa: std.mem.Allocator, ridges: Plane, low: f32, high: f32) ![]bool {
    const edge = try gpa.alloc(bool, ridges.values.len);
    errdefer gpa.free(edge);
    @memset(edge, false);
    var waiting: std.ArrayList(usize) = .empty;
    defer waiting.deinit(gpa);

    for (ridges.values, 0..) |value, i| {
        if (value <= high or edge[i]) continue;
        edge[i] = true;
        try waiting.append(gpa, i);
        // As with the bucket of paint, only that here the corners count as well.
        while (waiting.pop()) |j| {
            const x = j % ridges.width;
            const y = j / ridges.width;
            for (y -| 1..@min(y + 2, ridges.height)) |q| for (x -| 1..@min(x + 2, ridges.width)) |p| {
                const near = q * ridges.width + p;
                if (edge[near] or ridges.values[near] <= low) continue;
                edge[near] = true;
                try waiting.append(gpa, near);
            };
        }
    }
    return edge;
}
// #endregion follow

// #region find
/// All of it: blur, slope, thin, follow.
pub fn find(gpa: std.mem.Allocator, picture: Picture, radius: usize, low: f32, high: f32) ![]bool {
    const plane = try gray(gpa, picture);
    defer plane.deinit(gpa);
    const soft = try filter_.blur(gpa, plane, radius);
    defer soft.deinit(gpa);
    const slope: Slope = try .of(gpa, soft);
    defer slope.deinit(gpa);
    const steep = try slope.steepness(gpa);
    defer steep.deinit(gpa);
    const ridges = try thin(gpa, slope, steep);
    defer ridges.deinit(gpa);
    return follow(gpa, ridges, low, high);
}
// #endregion find

// #region test
const Color = @import("color.zig").Color;

/// White right of a line, which goes `lean` pixels to the right with each row.
fn half(gpa: std.mem.Allocator, lean: usize) !Picture {
    const picture: Picture = try .init(gpa, 16, 9, .{ .r = 40, .g = 40, .b = 40 });
    for (picture.colors, 0..) |*color, i| {
        if (i % 16 >= 4 + lean * (i / 16)) color.* = .{ .r = 220, .g = 220, .b = 220 };
    }
    return picture;
}

test "a straight edge gives one line, one pixel wide" {
    // A slanted one is a small staircase, so there it's up to two in each row.
    for ([_]usize{ 0, 1 }) |lean| {
        const gpa = std.testing.allocator;
        const picture = try half(gpa, lean);
        defer picture.deinit(gpa);
        const edge = try find(gpa, picture, 1, 0.3, 0.8);
        defer gpa.free(edge);
        // Away from the border of the picture, where a slanted edge has fewer neighbours.
        for (2..7) |y| {
            var some: usize = 0;
            for (edge[y * 16 ..][0..16]) |is| some += @intFromBool(is);
            try std.testing.expect(some >= 1 and some <= 1 + lean);
        }
    }
}

test "the slope points from dark to bright" {
    const gpa = std.testing.allocator;
    const picture = try half(gpa, 0);
    defer picture.deinit(gpa);
    const plane = try gray(gpa, picture);
    defer plane.deinit(gpa);
    const slope: Slope = try .of(gpa, plane);
    defer slope.deinit(gpa);
    try std.testing.expect(slope.right.at(4, 4) > 2);
    try std.testing.expectApproxEqAbs(0, slope.down.at(4, 4), 1e-5);
    // An even surface has none.
    try std.testing.expectApproxEqAbs(0, slope.right.at(12, 4), 1e-5);
}

test "of two equally steep pixels, one stays" {
    const gpa = std.testing.allocator;
    var values = [_]f32{ 0, 0, 1, 1, 1 };
    const slope: Slope = try .of(gpa, .{ .width = 5, .height = 1, .values = &values });
    defer slope.deinit(gpa);
    const steep = try slope.steepness(gpa);
    defer steep.deinit(gpa);
    try std.testing.expectEqualSlices(f32, &.{ 0, 4, 4, 0, 0 }, steep.values);
    const ridges = try thin(gpa, slope, steep);
    defer ridges.deinit(gpa);
    try std.testing.expectEqualSlices(f32, &.{ 0, 4, 0, 0, 0 }, ridges.values);
}

test "a weak line counts if it hangs on a strong one" {
    const gpa = std.testing.allocator;
    var values = [_]f32{
        0.9, 0.4, 0.4, 0, 0.4, 0.4,
        0,   0,   0,   0, 0,   0,
    };
    const edge = try follow(gpa, .{ .width = 6, .height = 2, .values = &values }, 0.3, 0.8);
    defer gpa.free(edge);
    try std.testing.expectEqualSlices(bool, &.{ true, true, true, false, false, false }, edge[0..6]);
}
// #endregion test
