//! Three corners: how large, which way round, and what's inside.

const std = @import("std");
const Point = @import("geometry.zig").Point;
const way = @import("vector.zig").way;

// #region triangle
pub const Triangle = struct {
    a: Point,
    b: Point,
    c: Point,

    /// Above 0 if the corners go round to the left (counterclockwise), below 0 if to the right.
    pub fn area(t: Triangle) f32 {
        return way(t.a, t.b).cross(way(t.a, t.c)) / 2;
    }

    /// Walk round the edges: a point inside is on the same side of all three. The edges count as inside.
    pub fn contains(t: Triangle, p: Point) bool {
        const ab = way(t.a, t.b).cross(way(t.a, p));
        const bc = way(t.b, t.c).cross(way(t.b, p));
        const ca = way(t.c, t.a).cross(way(t.c, p));
        return (ab >= 0 and bc >= 0 and ca >= 0) or (ab <= 0 and bc <= 0 and ca <= 0);
    }
};
// #endregion triangle

// #region test
const left_round: Triangle = .{ .a = .{ .x = 0, .y = 0 }, .b = .{ .x = 4, .y = 0 }, .c = .{ .x = 0, .y = 3 } };
const right_round: Triangle = .{ .a = left_round.a, .b = left_round.c, .c = left_round.b };

test "half of width times height, with a sign for the way round" {
    try std.testing.expectEqual(6, left_round.area());
    try std.testing.expectEqual(-6, right_round.area());
}

test "inside, outside, and on an edge, whichever way round" {
    for ([_]Triangle{ left_round, right_round }) |tri| {
        try std.testing.expect(tri.contains(.{ .x = 1, .y = 1 }));
        try std.testing.expect(tri.contains(.{ .x = 2, .y = 0 }));
        try std.testing.expect(!tri.contains(.{ .x = 3, .y = 2 }));
        try std.testing.expect(!tri.contains(.{ .x = -1, .y = 1 }));
    }
}
// #endregion test
