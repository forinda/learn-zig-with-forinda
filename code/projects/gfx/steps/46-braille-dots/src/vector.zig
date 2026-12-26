//! Arrows: how far and which way, from anywhere.

const std = @import("std");
const Point = @import("geometry.zig").Point;

// #region arrow
/// A vector: so far across and so far up. It says how to go, not where you are.
pub const Arrow = struct {
    x: f32,
    y: f32,

    /// First one, then the other.
    pub fn plus(a: Arrow, b: Arrow) Arrow {
        return .{ .x = a.x + b.x, .y = a.y + b.y };
    }

    /// `k` times as long. A negative `k` turns it round.
    pub fn times(a: Arrow, k: f32) Arrow {
        return .{ .x = a.x * k, .y = a.y * k };
    }

    // #region length
    /// How long it is: Pythagoras again.
    pub fn length(a: Arrow) f32 {
        return @sqrt(a.x * a.x + a.y * a.y);
    }

    /// The same direction, exactly 1 long. An arrow of length 0 has no direction: null.
    pub fn unit(a: Arrow) ?Arrow {
        const len = a.length();
        if (len == 0) return null;
        return a.times(1 / len);
    }
    // #endregion length

    // #region dot
    /// Above 0 if the two point roughly the same way, 0 if they're square to each other, below 0 if they point apart.
    /// If `b` is 1 long, it's how far `a` goes in the direction of `b`.
    pub fn dot(a: Arrow, b: Arrow) f32 {
        return a.x * b.x + a.y * b.y;
    }
    // #endregion dot

    // #region cross
    /// Above 0 if `b` is to the left of `a`, below 0 if it's to the right, and 0 if they're on one line.
    /// Without its sign, it's the area of the slanted box with `a` and `b` as its sides.
    pub fn cross(a: Arrow, b: Arrow) f32 {
        return a.x * b.y - a.y * b.x;
    }
    // #endregion cross
};
// #endregion arrow

// #region way
/// The arrow that takes you from one place to another: `to - from`.
pub fn way(from: Point, to: Point) Arrow {
    return .{ .x = to.x - from.x, .y = to.y - from.y };
}

/// Where you are after you follow an arrow.
pub fn moved(p: Point, by: Arrow) Point {
    return .{ .x = p.x + by.x, .y = p.y + by.y };
}
// #endregion way

// #region step
/// One step from `p` towards `target`, and never past it.
pub fn stepTowards(p: Point, target: Point, step: f32) Point {
    const there = way(p, target);
    const left = there.length();
    if (left <= step) return target;
    return moved(p, there.times(step / left));
}
// #endregion step

// #region sees
/// Does someone at `from` who looks along `facing` (1 long) see `target`? They see `half` radians to each side.
pub fn sees(from: Point, facing: Arrow, half: f32, target: Point) bool {
    const there = way(from, target).unit() orelse return true; // in the same place
    return there.dot(facing) >= @cos(half);
}
// #endregion sees

// #region slide
/// What's left of `speed` at a wall. `out` is 1 long and points straight out of the wall.
pub fn slide(speed: Arrow, out: Arrow) Arrow {
    const outward = speed.dot(out);
    if (outward >= 0) return speed; // already on the way out
    return speed.plus(out.times(-outward));
}
// #endregion slide

// #region test
test "following the way there takes you there, and back again" {
    const here: Point = .{ .x = -4, .y = -2 };
    const there: Point = .{ .x = 2, .y = 1 };
    try std.testing.expectEqual(there, moved(here, way(here, there)));
    try std.testing.expectEqual(here, moved(there, way(here, there).times(-1)));
    try std.testing.expectEqual(Point{ .x = -1, .y = -0.5 }, moved(here, way(here, there).times(0.5)));
}

test "the order of two arrows doesn't matter" {
    const a: Arrow = .{ .x = 3, .y = 1 };
    const b: Arrow = .{ .x = -1, .y = 2 };
    try std.testing.expectEqual(Arrow{ .x = 2, .y = 3 }, a.plus(b));
    try std.testing.expectEqual(a.plus(b), b.plus(a));
}
// #endregion test

// #region length-test
test "a unit arrow is 1 long and points the same way" {
    const a: Arrow = .{ .x = 3, .y = -4 };
    try std.testing.expectEqual(5, a.length());
    const u = a.unit().?;
    try std.testing.expectApproxEqAbs(1, u.length(), 0.0001);
    try std.testing.expectApproxEqAbs(0.6, u.x, 0.0001);
    try std.testing.expectApproxEqAbs(-0.8, u.y, 0.0001);
}

test "no movement has no direction" {
    const still: Arrow = .{ .x = 0, .y = 0 };
    try std.testing.expectEqual(null, still.unit());
}

test "steps are equally long, and the last one stops at the target" {
    const target: Point = .{ .x = 3, .y = 4 };
    var p: Point = .{ .x = 0, .y = 0 };
    p = stepTowards(p, target, 2);
    try std.testing.expectApproxEqAbs(3, way(p, target).length(), 0.0001);
    p = stepTowards(p, target, 2);
    p = stepTowards(p, target, 2);
    try std.testing.expectEqual(target, p);
    try std.testing.expectEqual(target, stepTowards(p, target, 2));
}
// #endregion length-test

// #region dot-test
test "the same way, square, and apart" {
    const right: Arrow = .{ .x = 1, .y = 0 };
    try std.testing.expectEqual(3, right.dot(.{ .x = 3, .y = 4 }));
    try std.testing.expectEqual(0, right.dot(.{ .x = 0, .y = 4 }));
    try std.testing.expectEqual(-3, right.dot(.{ .x = -3, .y = 4 }));
}

test "for two unit arrows it's the cosine of the angle between them" {
    const angle = @import("angle.zig");
    for (0..24) |i| {
        for (0..24) |j| {
            const a = angle.radians(@floatFromInt(i * 15));
            const b = angle.radians(@floatFromInt(j * 15));
            const u: Arrow = .{ .x = @cos(a), .y = @sin(a) };
            const v: Arrow = .{ .x = @cos(b), .y = @sin(b) };
            try std.testing.expectApproxEqAbs(@cos(a - b), u.dot(v), 0.0001);
        }
    }
}

test "how far away it is doesn't change what's in view" {
    const angle = @import("angle.zig");
    const me: Point = .{ .x = 0, .y = 0 };
    const right: Arrow = .{ .x = 1, .y = 0 };
    for ([_]f32{ 0.1, 1, 10 }) |k| {
        try std.testing.expect(sees(me, right, angle.radians(60), .{ .x = 2 * k, .y = 3 * k })); // 56 degrees
        try std.testing.expect(!sees(me, right, angle.radians(60), .{ .x = 1 * k, .y = 2 * k })); // 63 degrees
        try std.testing.expect(!sees(me, right, angle.radians(60), .{ .x = -1 * k, .y = 0 }));
    }
}

test "at a wall only the part along it is left" {
    const out: Arrow = .{ .x = 0.6, .y = 0.8 };
    const left = slide(.{ .x = 1, .y = -2 }, out);
    try std.testing.expectApproxEqAbs(1.6, left.x, 0.0001);
    try std.testing.expectApproxEqAbs(-1.2, left.y, 0.0001);
    try std.testing.expectApproxEqAbs(0, left.dot(out), 0.0001);
    const leaving: Arrow = .{ .x = 1, .y = 2 };
    try std.testing.expectEqual(leaving, slide(leaving, out));
}
// #endregion dot-test

// #region cross-test
test "left, right, and on one line" {
    const up: Arrow = .{ .x = 0, .y = 2 };
    try std.testing.expect(up.cross(.{ .x = -1, .y = 1 }) > 0);
    try std.testing.expect(up.cross(.{ .x = 1, .y = 1 }) < 0);
    try std.testing.expectEqual(0, up.cross(.{ .x = 0, .y = -3 }));
}

test "the other way round, the sign changes" {
    const a: Arrow = .{ .x = 3, .y = 1 };
    const b: Arrow = .{ .x = 1, .y = 2 };
    try std.testing.expectEqual(5, a.cross(b));
    try std.testing.expectEqual(-5, b.cross(a));
}
// #endregion cross-test
