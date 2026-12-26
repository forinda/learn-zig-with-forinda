//! A 2 × 2 matrix: scaling, turning, mirroring and slanting, all as one kind of thing.

const std = @import("std");
const angle = @import("angle.zig");
const turn = @import("turn.zig");
const Arrow = @import("vector.zig").Arrow;

// #region matrix
/// Where the arrows "one across" and "one up" end. Everything else follows from those two.
pub const Matrix = struct {
    across: Arrow,
    up: Arrow,

    /// Where `a` ends: as many of the new arrows as it had of the old ones.
    pub fn apply(m: Matrix, a: Arrow) Arrow {
        return m.across.times(a.x).plus(m.up.times(a.y));
    }

    /// Both in one matrix: first `first`, and then `m`.
    pub fn after(m: Matrix, first: Matrix) Matrix {
        return .{ .across = m.apply(first.across), .up = m.apply(first.up) };
    }

    /// How many times larger areas get. Below 0, the drawing is mirrored; at 0, it's flat.
    pub fn area(m: Matrix) f32 {
        return m.across.cross(m.up);
    }
};
// #endregion matrix

// #region kinds
/// Changes nothing.
pub const same: Matrix = .{ .across = .{ .x = 1, .y = 0 }, .up = .{ .x = 0, .y = 1 } };

/// `x` times as wide and `y` times as tall. Below 0, it's mirrored too.
pub fn scale(x: f32, y: f32) Matrix {
    return .{ .across = .{ .x = x, .y = 0 }, .up = .{ .x = 0, .y = y } };
}

/// Turned by `a` radians, counterclockwise.
pub fn rotation(a: f32) Matrix {
    return .{ .across = .{ .x = @cos(a), .y = @sin(a) }, .up = .{ .x = -@sin(a), .y = @cos(a) } };
}

/// Pushed sideways, more the higher it is, as italic letters are.
pub fn slant(k: f32) Matrix {
    return .{ .across = .{ .x = 1, .y = 0 }, .up = .{ .x = k, .y = 1 } };
}
// #endregion kinds

// #region test
fn expectArrow(expected: Arrow, actual: Arrow) !void {
    try std.testing.expectApproxEqAbs(expected.x, actual.x, 0.0001);
    try std.testing.expectApproxEqAbs(expected.y, actual.y, 0.0001);
}

test "a matrix does what its two arrows say" {
    const a: Arrow = .{ .x = 3, .y = 2 };
    try expectArrow(a, same.apply(a));
    try expectArrow(.{ .x = 6, .y = 1 }, scale(2, 0.5).apply(a));
    try expectArrow(.{ .x = 4, .y = 2 }, slant(0.5).apply(a));
}

test "a rotation is the turn from step 6" {
    for (0..24) |i| {
        const by = angle.radians(@floatFromInt(i * 15));
        const p = turn.turned(.{ .x = 3, .y = 2 }, by);
        try expectArrow(.{ .x = p.x, .y = p.y }, rotation(by).apply(.{ .x = 3, .y = 2 }));
    }
}

test "one matrix for two steps gives the same as two steps" {
    const a: Arrow = .{ .x = 3, .y = 2 };
    const wide = scale(2, 1);
    const quarter = rotation(angle.radians(90));
    try expectArrow(quarter.apply(wide.apply(a)), quarter.after(wide).apply(a));
    // The order matters: 3, 2 is 6, 2 and then -2, 6; or it's -2, 3 and then -4, 3.
    try expectArrow(.{ .x = -2, .y = 6 }, quarter.after(wide).apply(a));
    try expectArrow(.{ .x = -4, .y = 3 }, wide.after(quarter).apply(a));
}

test "areas: turning and slanting keep them, and a mirror changes the sign" {
    try std.testing.expectEqual(6, scale(2, 3).area());
    try std.testing.expectApproxEqAbs(1, rotation(1).area(), 0.0001);
    try std.testing.expectEqual(1, slant(0.5).area());
    try std.testing.expectEqual(-1, scale(-1, 1).area());
    try std.testing.expectApproxEqAbs(6, rotation(1).after(scale(2, 3)).area(), 0.0001);
}
// #endregion test
