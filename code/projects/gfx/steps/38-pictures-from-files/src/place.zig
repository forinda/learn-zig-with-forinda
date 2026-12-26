//! Moving, scaling and turning in one 3 × 3 matrix. Every point gets an extra 1.

const std = @import("std");
const angle = @import("angle.zig");
const matrix = @import("matrix.zig");
const Point = @import("geometry.zig").Point;
const Table = @import("table.zig").Table;

// #region place
/// A 2 × 2 matrix with a third column that says how far to move. The last row is always 0, 0, 1.
pub const Place = Table(3, 3);

/// `x` to the right and `y` up.
pub fn move(x: f32, y: f32) Place {
    return .{ .cells = .{ .{ 1, 0, x }, .{ 0, 1, y }, .{ 0, 0, 1 } } };
}

/// The same change as `m`, as a 3 × 3 matrix. It moves nothing.
pub fn from(m: matrix.Matrix) Place {
    return .{ .cells = .{ .{ m.across.x, m.up.x, 0 }, .{ m.across.y, m.up.y, 0 }, .{ 0, 0, 1 } } };
}

/// Where `place` puts the point.
pub fn put(place: Place, p: Point) Point {
    const at = place.apply(.{ p.x, p.y, 1 });
    return .{ .x = at[0], .y = at[1] };
}
// #endregion place

// #region chain
/// All the changes in one matrix, in the order you do them: the first one first.
pub fn chain(changes: []const Place) Place {
    var all = from(matrix.same);
    for (changes) |next| all = next.times(3, all);
    return all;
}

/// Does `m` round the point `p`, which stays where it is.
pub fn around(p: Point, m: matrix.Matrix) Place {
    return chain(&.{ move(-p.x, -p.y), from(m), move(p.x, p.y) });
}

/// What a camera at `at` sees: the world moves the other way, and then it gets `zoom` times as large.
pub fn camera(at: Point, zoom: f32) Place {
    return chain(&.{ move(-at.x, -at.y), from(matrix.scale(zoom, zoom)) });
}
// #endregion chain

// #region test
fn expectPoint(expected: Point, actual: Point) !void {
    try std.testing.expectApproxEqAbs(expected.x, actual.x, 0.0001);
    try std.testing.expectApproxEqAbs(expected.y, actual.y, 0.0001);
}

test "a move is a matrix now, and two moves add up" {
    try expectPoint(.{ .x = 5, .y = 1 }, put(move(3, -1), .{ .x = 2, .y = 2 }));
    try std.testing.expectEqual(move(4, 6).cells, chain(&.{ move(1, 2), move(3, 4) }).cells);
}

test "the order matters: move and turn, or turn and move" {
    const quarter = from(matrix.rotation(angle.radians(90)));
    const p: Point = .{ .x = 1, .y = 0 };
    try expectPoint(.{ .x = 0, .y = 4 }, put(chain(&.{ move(3, 0), quarter }), p));
    try expectPoint(.{ .x = 3, .y = 1 }, put(chain(&.{ quarter, move(3, 0) }), p));
}

test "turning round a point leaves that point alone" {
    const p: Point = .{ .x = 2, .y = 1 };
    const round = around(p, matrix.rotation(angle.radians(90)));
    try expectPoint(p, put(round, p));
    try expectPoint(.{ .x = 2, .y = 2 }, put(round, .{ .x = 3, .y = 1 }));
}

test "a camera has what it looks at in the middle" {
    const at: Point = .{ .x = 3, .y = 1 };
    try expectPoint(.{ .x = 0, .y = 0 }, put(camera(at, 2), at));
    try expectPoint(.{ .x = 2, .y = 0 }, put(camera(at, 2), .{ .x = 4, .y = 1 }));
}

test "undoing every change, the last one first, gives the point back" {
    const there = chain(&.{ from(matrix.scale(2, 0.5)), from(matrix.rotation(0.7)), move(3, -1) });
    const back = chain(&.{ move(-3, 1), from(matrix.rotation(-0.7)), from(matrix.scale(0.5, 2)) });
    for (0..24) |i| {
        const p: Point = .{ .x = @floatFromInt(i % 5), .y = @floatFromInt(i % 7) };
        try expectPoint(p, put(back, put(there, p)));
    }
}
// #endregion test
