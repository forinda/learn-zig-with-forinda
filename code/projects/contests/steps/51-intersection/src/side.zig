//! Which side of a line a point is on, and what follows from asking it repeatedly.
//!
//! One cross product answers it for one line. A polygon is many lines, and that is where the interesting
//! distinction appears: a **convex** polygon can be tested by checking every edge turns the same way, and an
//! arbitrary one cannot - it needs a ray cast, which is a different idea with different corner cases.

const std = @import("std");
const g = @import("geometry.zig");
const Point = g.Point;

// #region online
/// Is `p` on the segment from `a` to `b`? Both collinear and between.
///
/// The cross product alone says collinear, which includes points beyond either end. The bounding-box check is
/// what adds "between", and since the point is known collinear a box test is exact - no need to compare
/// distances or parameters.
pub fn onSegment(a: Point, b: Point, p: Point) bool {
    if (g.cross(a, b, p) != 0) return false;
    return @min(a.x, b.x) <= p.x and p.x <= @max(a.x, b.x) and
        @min(a.y, b.y) <= p.y and p.y <= @max(a.y, b.y);
}
// #endregion online

pub const Where = enum { inside, boundary, outside };

// #region convex
/// Where `p` lies relative to a convex polygon given in counter-clockwise order.
///
/// Every edge of a counter-clockwise convex polygon has the interior on its left, so a point is inside exactly
/// when every edge turns left towards it. A zero means the point is on that edge's line - and being on the line
/// of an edge is only on the boundary if it is also between the endpoints, which is why `onSegment` is needed
/// rather than just the sign.
///
/// O(n), and the test below checks it against the ray cast, which handles any polygon at all.
pub fn inConvex(polygon: []const Point, p: Point) Where {
    var on_boundary = false;
    for (polygon, 0..) |a, i| {
        const b = polygon[(i + 1) % polygon.len];
        const c = g.cross(a, b, p);
        if (c < 0) return .outside;
        if (c == 0 and onSegment(a, b, p)) on_boundary = true;
    }
    return if (on_boundary) .boundary else .inside;
}
// #endregion convex

// #region ray
/// Where `p` lies relative to **any** polygon, convex or not, by casting a ray.
///
/// Count how many edges a ray going right from `p` crosses: odd means inside. The whole difficulty is vertices
/// the ray passes exactly through, which would otherwise be counted twice or zero times.
///
/// The fix is the half-open rule: an edge counts only if exactly one endpoint is strictly above `p.y`. That
/// treats each edge as containing its lower endpoint and not its upper one, so a vertex shared by two edges is
/// counted once when the edges go opposite ways and never when they go the same way - which is exactly right.
///
/// The crossing test itself is a cross product: whether `p` is left or right of the edge, with the sign flipped
/// according to the edge's direction. No division, so no floating point.
pub fn inPolygon(polygon: []const Point, p: Point) Where {
    var inside = false;
    for (polygon, 0..) |a, i| {
        const b = polygon[(i + 1) % polygon.len];
        if (onSegment(a, b, p)) return .boundary;

        const a_above = a.y > p.y;
        const b_above = b.y > p.y;
        if (a_above == b_above) continue; // the half-open rule

        // Which side of the edge p falls on; the edge's direction decides which sign means "to the right of p".
        const c = g.cross(a, b, p);
        if ((c > 0) == b_above) inside = !inside;
    }
    return if (inside) .inside else .outside;
}
// #endregion ray

const testing = std.testing;

test "on a segment, including the ends and the points beyond them" {
    const a = Point{ .x = 0, .y = 0 };
    const b = Point{ .x = 4, .y = 4 };
    try testing.expect(onSegment(a, b, .{ .x = 2, .y = 2 }));
    try testing.expect(onSegment(a, b, .{ .x = 0, .y = 0 })); // an endpoint counts
    try testing.expect(onSegment(a, b, .{ .x = 4, .y = 4 }));
    try testing.expect(!onSegment(a, b, .{ .x = 5, .y = 5 })); // collinear but beyond
    try testing.expect(!onSegment(a, b, .{ .x = -1, .y = -1 }));
    try testing.expect(!onSegment(a, b, .{ .x = 2, .y = 3 })); // not collinear
}

// #region squaretest
test "a point against a square, including every boundary case" {
    const square = [_]Point{
        .{ .x = 0, .y = 0 },
        .{ .x = 4, .y = 0 },
        .{ .x = 4, .y = 4 },
        .{ .x = 0, .y = 4 },
    };
    const cases = [_]struct { p: Point, want: Where }{
        .{ .p = .{ .x = 2, .y = 2 }, .want = .inside },
        .{ .p = .{ .x = 0, .y = 0 }, .want = .boundary }, // a corner
        .{ .p = .{ .x = 2, .y = 0 }, .want = .boundary }, // an edge
        .{ .p = .{ .x = 4, .y = 2 }, .want = .boundary },
        .{ .p = .{ .x = 5, .y = 2 }, .want = .outside },
        .{ .p = .{ .x = 2, .y = -1 }, .want = .outside },
        .{ .p = .{ .x = -1, .y = -1 }, .want = .outside },
    };
    for (cases) |c| {
        try testing.expectEqual(c.want, inConvex(&square, c.p));
        try testing.expectEqual(c.want, inPolygon(&square, c.p));
    }
}
// #endregion squaretest

// #region concave
test "a concave polygon, where checking every edge turns the same way is simply wrong" {
    // An L shape. The point (5, 5) is outside it, but it is to the left of several edges.
    const shape = [_]Point{
        .{ .x = 0, .y = 0 },
        .{ .x = 6, .y = 0 },
        .{ .x = 6, .y = 2 },
        .{ .x = 2, .y = 2 },
        .{ .x = 2, .y = 6 },
        .{ .x = 0, .y = 6 },
    };
    try testing.expectEqual(Where.outside, inPolygon(&shape, .{ .x = 5, .y = 5 }));
    try testing.expectEqual(Where.inside, inPolygon(&shape, .{ .x = 1, .y = 5 }));
    try testing.expectEqual(Where.inside, inPolygon(&shape, .{ .x = 5, .y = 1 }));
    try testing.expectEqual(Where.boundary, inPolygon(&shape, .{ .x = 2, .y = 2 })); // the reflex corner
}
// #endregion concave

test "a ray passing exactly through a vertex is counted once" {
    // A diamond whose left and right corners sit at y = 0, so a ray from y = 0 hits both.
    const diamond = [_]Point{
        .{ .x = 0, .y = 0 },
        .{ .x = 2, .y = -2 },
        .{ .x = 4, .y = 0 },
        .{ .x = 2, .y = 2 },
    };
    // Left of the shape: the ray passes through both corners and must come out "outside".
    try testing.expectEqual(Where.outside, inPolygon(&diamond, .{ .x = -1, .y = 0 }));
    try testing.expectEqual(Where.outside, inPolygon(&diamond, .{ .x = 5, .y = 0 }));
    try testing.expectEqual(Where.inside, inPolygon(&diamond, .{ .x = 2, .y = 0 }));
    try testing.expectEqual(Where.boundary, inPolygon(&diamond, .{ .x = 0, .y = 0 }));
}

// #region cross-test
test "the convex test and the ray cast agree on every point of a grid around a convex polygon" {
    var rng = std.Random.DefaultPrng.init(5050);
    const r = rng.random();

    for (0..300) |_| {
        // A convex polygon from points on a circle, which guarantees convexity and counter-clockwise order.
        const n = r.intRangeAtMost(usize, 3, 8);
        var polygon: [8]Point = undefined;
        const radius: f64 = 10;
        for (0..n) |i| {
            const angle = 2 * std.math.pi * @as(f64, @floatFromInt(i)) / @as(f64, @floatFromInt(n));
            polygon[i] = .{
                .x = @intFromFloat(@round(radius * @cos(angle))),
                .y = @intFromFloat(@round(radius * @sin(angle))),
            };
        }
        // Rounding can make three points collinear, which makes the polygon degenerate; skip those.
        var degenerate = false;
        for (0..n) |i| {
            if (g.cross(polygon[i], polygon[(i + 1) % n], polygon[(i + 2) % n]) <= 0) degenerate = true;
        }
        if (degenerate) continue;

        var x: i64 = -12;
        while (x <= 12) : (x += 1) {
            var y: i64 = -12;
            while (y <= 12) : (y += 1) {
                const p = Point{ .x = x, .y = y };
                try testing.expectEqual(inConvex(polygon[0..n], p), inPolygon(polygon[0..n], p));
            }
        }
    }
}

test "the ray cast agrees with the winding number, which is a different method entirely" {
    var rng = std.Random.DefaultPrng.init(7070);
    const r = rng.random();

    // A star-shaped polygon: vertices at alternating radii, so it is genuinely concave.
    for (0..200) |_| {
        const spikes = r.intRangeAtMost(usize, 3, 6);
        var polygon: [12]Point = undefined;
        for (0..spikes * 2) |i| {
            const angle = std.math.pi * @as(f64, @floatFromInt(i)) / @as(f64, @floatFromInt(spikes));
            const radius: f64 = if (i % 2 == 0) 10 else 4;
            polygon[i] = .{
                .x = @intFromFloat(@round(radius * @cos(angle))),
                .y = @intFromFloat(@round(radius * @sin(angle))),
            };
        }
        const n = spikes * 2;

        var x: i64 = -12;
        while (x <= 12) : (x += 1) {
            var y: i64 = -12;
            while (y <= 12) : (y += 1) {
                const p = Point{ .x = x, .y = y };
                const got = inPolygon(polygon[0..n], p);
                if (got == .boundary) continue; // the winding number is undefined on the boundary

                // The independent answer: the winding number, by summing the signed angles subtended by each
                // edge. For a point strictly inside a simple polygon the total is +/- 2*pi; outside it is 0.
                //
                // This is a genuinely different method, which is the point. An earlier version of this test
                // cast a second ray half a unit above p - but that tests a DIFFERENT POINT, not the same point
                // with a shifted ray, so it disagreed wherever p sat just below an edge. The failure was in
                // the test.
                var total: f64 = 0;
                for (0..n) |i| {
                    const a = polygon[i];
                    const b = polygon[(i + 1) % n];
                    const a1 = std.math.atan2(
                        @as(f64, @floatFromInt(a.y - p.y)),
                        @as(f64, @floatFromInt(a.x - p.x)),
                    );
                    const a2 = std.math.atan2(
                        @as(f64, @floatFromInt(b.y - p.y)),
                        @as(f64, @floatFromInt(b.x - p.x)),
                    );
                    var d = a2 - a1;
                    while (d > std.math.pi) d -= 2 * std.math.pi;
                    while (d < -std.math.pi) d += 2 * std.math.pi;
                    total += d;
                }
                const want: Where = if (@abs(total) > std.math.pi) .inside else .outside;
                try testing.expectEqual(want, got);
            }
        }
    }
}

// #endregion cross-test
