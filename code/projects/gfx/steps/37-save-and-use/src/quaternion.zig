//! Turning in space, with four numbers for one turn.

const std = @import("std");
const angle = @import("angle.zig");
const ball = @import("ball.zig");
const cube = @import("cube.zig");
const matrix = @import("matrix.zig");
const Arrow3 = ball.Arrow3;
const cross3 = cube.cross3;
const dot3 = ball.dot3;

// #region quaternion
/// One turn round one axis. `w` is the cosine of half the angle, and `v` is the axis times the sine of half the angle.
pub const Quaternion = struct {
    w: f32,
    v: Arrow3,

    /// Turns by `a` radians round `axis`, which is 1 long. Point the thumb of your right hand along the axis, and your
    /// fingers show the way.
    pub fn about(axis: Arrow3, a: f32) Quaternion {
        return .{ .w = @cos(a / 2), .v = axis * @as(Arrow3, @splat(@sin(a / 2))) };
    }

    /// Where the turn takes the point `p`.
    pub fn apply(q: Quaternion, p: Arrow3) Arrow3 {
        const side = cross3(q.v, p) * @as(Arrow3, @splat(2));
        return p + side * @as(Arrow3, @splat(q.w)) + cross3(q.v, side);
    }

    /// Both turns in one: first `first`, and then `q`.
    pub fn after(q: Quaternion, first: Quaternion) Quaternion {
        const a: Arrow3 = @splat(q.w);
        const b: Arrow3 = @splat(first.w);
        return .{ .w = q.w * first.w - dot3(q.v, first.v), .v = a * first.v + b * q.v + cross3(q.v, first.v) };
    }
};
// #endregion quaternion

// #region between
/// The turn that's part `t` of the way from `a` to `b`: 0 is `a` and 1 is `b`.
pub fn between(a: Quaternion, b: Quaternion, t: f32) Quaternion {
    // All four numbers with a minus are the same turn. Take the one that's nearer, or it goes the long way round.
    const near: f32 = if (a.w * b.w + dot3(a.v, b.v) < 0) -t else t;
    const w = a.w * (1 - t) + b.w * near;
    const v = a.v * @as(Arrow3, @splat(1 - t)) + b.v * @as(Arrow3, @splat(near));
    const length = @sqrt(w * w + dot3(v, v));
    return .{ .w = w / length, .v = v / @as(Arrow3, @splat(length)) };
}
// #endregion between

// #region angles
pub const right: Arrow3 = .{ 1, 0, 0 };
pub const up: Arrow3 = .{ 0, 1, 0 };
pub const near_you: Arrow3 = .{ 0, 0, 1 };

/// Three angles in degrees, for something whose nose points at you: first `roll` round the nose, then `pitch` tips the
/// nose down, and then `yaw` turns it round the upright line.
pub fn fromAngles(yaw: f32, pitch: f32, roll: f32) Quaternion {
    const y: Quaternion = .about(up, angle.radians(yaw));
    const p: Quaternion = .about(right, angle.radians(pitch));
    const r: Quaternion = .about(near_you, angle.radians(roll));
    return y.after(p).after(r);
}
// #endregion angles

// #region test
fn expectArrow(expected: Arrow3, actual: Arrow3) !void {
    inline for (0..3) |i| try std.testing.expectApproxEqAbs(expected[i], actual[i], 0.0001);
}

const some: Arrow3 = .{ 3, 2, -1 };

test "a quarter turn round each axis" {
    const quarter = angle.radians(90);
    try expectArrow(.{ 0, 1, 0 }, Quaternion.about(near_you, quarter).apply(right));
    try expectArrow(.{ 0, 0, 1 }, Quaternion.about(right, quarter).apply(up));
    try expectArrow(.{ 1, 0, 0 }, Quaternion.about(up, quarter).apply(near_you));
}

test "round the axis that points at you, it's the turn on paper" {
    for (0..24) |i| {
        const a = angle.radians(@floatFromInt(i * 15));
        const flat = matrix.rotation(a).apply(.{ .x = 3, .y = 2 });
        try expectArrow(.{ flat.x, flat.y, -1 }, Quaternion.about(near_you, a).apply(some));
    }
}

test "after: the same as one turn and then the other, and the length stays" {
    for (0..24) |i| {
        const n: f32 = @floatFromInt(i);
        const first = fromAngles(n * 15, n * 40, n * 7);
        const then = fromAngles(n * 33, n * 5, n * 21);
        const p = then.after(first).apply(some);
        try expectArrow(then.apply(first.apply(some)), p);
        try std.testing.expectApproxEqAbs(dot3(some, some), dot3(p, p), 0.001);
    }
}

test "with the nose straight down, yaw and roll are the same thing" {
    for (0..12) |i| {
        const a: f32 = @floatFromInt(i * 30);
        try expectArrow(fromAngles(a, 90, 0).apply(some), fromAngles(0, 90, -a).apply(some));
    }
}

test "between 10 and 350 degrees lies 0, and not 180" {
    const half = between(.about(up, angle.radians(10)), .about(up, angle.radians(350)), 0.5);
    try expectArrow(some, half.apply(some));
}
// #endregion test
