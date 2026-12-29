//! Reference solutions for the practice problems of stage 9.
//!
//! Every one is a cross product read differently. That is the claim stage 9 opened with, and these are the
//! evidence for it.

const std = @import("std");
const g = @import("geometry.zig");
const side = @import("side.zig");
const intersect = @import("intersect.zig");
const hull_mod = @import("hull.zig");
const sweep = @import("sweep.zig");
const Point = g.Point;

// #region area
/// Problem 1. The area of a polygon, as an exact value: the numerator over 2.
///
/// Returning the doubled area and letting the caller decide how to present it keeps the whole computation in
/// integers. A function returning f64 here has thrown away exactness for the convenience of one division.
pub fn polygonArea(points: []const Point) struct { doubled: i128, whole: bool } {
    const d = @abs(g.doubleArea(points));
    return .{ .doubled = @intCast(d), .whole = @mod(d, 2) == 0 };
}
// #endregion area

// #region lattice
/// Problem 2. How many integer points lie strictly inside a polygon, and how many on its boundary?
///
/// Pick's theorem: A = I + B/2 - 1, so I = A - B/2 + 1. The boundary count is the sum over edges of
/// gcd(|dx|, |dy|), because an edge from one lattice point to another passes through exactly that many.
///
/// Both answers come from the doubled area and a gcd, with no searching at all - which is the point. Counting
/// the points directly is O(area), and an area of 10^18 is one line of input.
pub fn latticePoints(points: []const Point) struct { inside: i128, boundary: i128 } {
    var boundary: i128 = 0;
    for (points, 0..) |p, i| {
        const q = points[(i + 1) % points.len];
        const dx: u64 = @intCast(@abs(p.x - q.x));
        const dy: u64 = @intCast(@abs(p.y - q.y));
        boundary += gcd(dx, dy);
    }
    const doubled: i128 = @intCast(@abs(g.doubleArea(points)));
    // I = A - B/2 + 1, and 2A = doubled, so 2I = doubled - B + 2.
    const inside = @divExact(doubled - boundary + 2, 2);
    return .{ .inside = inside, .boundary = boundary };
}

fn gcd(a: u64, b: u64) u64 {
    var x = a;
    var y = b;
    while (y != 0) {
        const t = x % y;
        x = y;
        y = t;
    }
    return x;
}
// #endregion lattice

/// Problem 3. Is the point inside the polygon?
pub fn pointInPolygon(points: []const Point, p: Point) side.Where {
    return side.inPolygon(points, p);
}

/// Problem 4. Do any two of these segments touch?
pub fn anyTouching(segments: []const [2]Point) bool {
    for (segments, 0..) |a, i| {
        for (segments[i + 1 ..]) |b| {
            if (intersect.intersects(a[0], a[1], b[0], b[1])) return true;
        }
    }
    return false;
}

// #region perimeter
/// Problem 5. The squared diameter of a set of points, and the hull's perimeter as a sum of squared edge
/// lengths.
///
/// The perimeter itself needs square roots and is therefore not exact. Returning the squared edge lengths lets
/// the caller add roots at the end if a problem really wants a length - and most do not, because comparing
/// perimeters does not need them either.
pub fn hullStats(points: []Point, hull: []Point) struct { vertices: usize, diameter_squared: i128, doubled_area: i128 } {
    var copy_buffer: [4096]Point = undefined;
    const n = points.len;
    std.debug.assert(n <= copy_buffer.len);
    @memcpy(copy_buffer[0..n], points);

    const m = hull_mod.build(points, hull);
    const diameter = hull_mod.diameterSquared(copy_buffer[0..n], hull[m..]);
    return .{
        .vertices = m,
        .diameter_squared = diameter,
        .doubled_area = @intCast(@abs(g.doubleArea(hull[0..m]))),
    };
}
// #endregion perimeter

/// Problem 6. The closest pair.
pub fn closest(points: []Point, scratch: []Point) i128 {
    return sweep.closestPair(points, scratch);
}

const testing = std.testing;

test "problem 1: areas, including one that is not a whole number" {
    const square = [_]Point{ .{ .x = 0, .y = 0 }, .{ .x = 4, .y = 0 }, .{ .x = 4, .y = 4 }, .{ .x = 0, .y = 4 } };
    const sq = polygonArea(&square);
    try testing.expectEqual(@as(i128, 32), sq.doubled);
    try testing.expect(sq.whole);

    const triangle = [_]Point{ .{ .x = 0, .y = 0 }, .{ .x = 1, .y = 0 }, .{ .x = 0, .y = 1 } };
    const tri = polygonArea(&triangle);
    try testing.expectEqual(@as(i128, 1), tri.doubled); // area 1/2
    try testing.expect(!tri.whole);
}

// #region picktest
test "problem 2: Pick's theorem against counting the points one at a time" {
    var rng = std.Random.DefaultPrng.init(1122);
    const r = rng.random();

    for (0..400) |_| {
        // A convex polygon from points on a circle, so the shape is simple and Pick's theorem applies.
        const n = r.intRangeAtMost(usize, 3, 8);
        var polygon: [8]Point = undefined;
        const radius: f64 = @floatFromInt(r.intRangeAtMost(i64, 4, 14));
        for (0..n) |i| {
            const angle = 2 * std.math.pi * @as(f64, @floatFromInt(i)) / @as(f64, @floatFromInt(n));
            polygon[i] = .{
                .x = @intFromFloat(@round(radius * @cos(angle))),
                .y = @intFromFloat(@round(radius * @sin(angle))),
            };
        }
        var degenerate = false;
        for (0..n) |i| {
            if (g.cross(polygon[i], polygon[(i + 1) % n], polygon[(i + 2) % n]) <= 0) degenerate = true;
        }
        if (degenerate) continue;

        const got = latticePoints(polygon[0..n]);

        // The independent answer: test every point in the bounding box.
        var inside: i128 = 0;
        var boundary: i128 = 0;
        var x: i64 = -20;
        while (x <= 20) : (x += 1) {
            var y: i64 = -20;
            while (y <= 20) : (y += 1) {
                switch (side.inPolygon(polygon[0..n], .{ .x = x, .y = y })) {
                    .inside => inside += 1,
                    .boundary => boundary += 1,
                    .outside => {},
                }
            }
        }
        try testing.expectEqual(inside, got.inside);
        try testing.expectEqual(boundary, got.boundary);
    }
}
// #endregion picktest

test "problem 2: Pick's theorem on shapes with a known answer" {
    // A 4x4 square: 9 points strictly inside (1..3 by 1..3), 16 on the boundary.
    const square = [_]Point{ .{ .x = 0, .y = 0 }, .{ .x = 4, .y = 0 }, .{ .x = 4, .y = 4 }, .{ .x = 0, .y = 4 } };
    const sq = latticePoints(&square);
    try testing.expectEqual(@as(i128, 9), sq.inside);
    try testing.expectEqual(@as(i128, 16), sq.boundary);

    // A triangle with legs of 1: no interior points, 3 on the boundary.
    const triangle = [_]Point{ .{ .x = 0, .y = 0 }, .{ .x = 1, .y = 0 }, .{ .x = 0, .y = 1 } };
    const tri = latticePoints(&triangle);
    try testing.expectEqual(@as(i128, 0), tri.inside);
    try testing.expectEqual(@as(i128, 3), tri.boundary);
}

test "problem 5: hull statistics on a square with points inside" {
    var points = [_]Point{
        .{ .x = 0, .y = 0 }, .{ .x = 6, .y = 0 }, .{ .x = 6, .y = 6 },
        .{ .x = 0, .y = 6 }, .{ .x = 3, .y = 3 }, .{ .x = 2, .y = 4 },
    };
    var hull: [32]Point = undefined;
    const stats = hullStats(&points, &hull);
    try testing.expectEqual(@as(usize, 4), stats.vertices);
    try testing.expectEqual(@as(i128, 72), stats.doubled_area); // 36, doubled
    try testing.expectEqual(@as(i128, 72), stats.diameter_squared); // the diagonal: 6^2 + 6^2
}

test "problem 6: the closest pair" {
    var points = [_]Point{
        .{ .x = 0, .y = 0 }, .{ .x = 100, .y = 100 },
        .{ .x = 50, .y = 50 }, .{ .x = 52, .y = 51 },
    };
    var scratch: [8]Point = undefined;
    // (50,50) to (52,51): 4 + 1 = 5.
    try testing.expectEqual(@as(i128, 5), closest(&points, &scratch));
}

test "problem 4: any two segments touching" {
    const crossing = [_][2]Point{
        .{ .{ .x = 0, .y = 0 }, .{ .x = 4, .y = 4 } },
        .{ .{ .x = 0, .y = 4 }, .{ .x = 4, .y = 0 } },
    };
    try testing.expect(anyTouching(&crossing));

    const apart = [_][2]Point{
        .{ .{ .x = 0, .y = 0 }, .{ .x = 1, .y = 1 } },
        .{ .{ .x = 5, .y = 5 }, .{ .x = 6, .y = 6 } },
    };
    try testing.expect(!anyTouching(&apart));
}
