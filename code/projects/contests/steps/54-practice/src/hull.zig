//! The convex hull: the smallest convex shape containing every point.
//!
//! Picture a rubber band snapped around a set of pins. The hull is which pins it touches, in order.
//!
//! Andrew's monotone chain is the version worth knowing: sort by coordinate, then sweep left to right building
//! the lower boundary and right to left building the upper one. Each sweep keeps a stack and pops whenever the
//! last three points turn the wrong way - which is one cross product, again.

const std = @import("std");
const g = @import("geometry.zig");
const Point = g.Point;

fn lessThan(_: void, a: Point, b: Point) bool {
    if (a.x != b.x) return a.x < b.x;
    return a.y < b.y;
}

// #region chain
/// Build the convex hull of `points`, writing it counter-clockwise into `hull` and returning its size.
///
/// `points` is sorted in place. `hull` needs room for `2 * points.len` while building, though the answer is
/// usually far smaller.
///
/// Collinear points are **excluded**: the `<= 0` pops a point that lies exactly on the edge between its
/// neighbours. Changing it to `< 0` keeps them, and both are right answers to different questions - "the
/// vertices of the hull" against "every point on its boundary". A problem means one of them, and this is the
/// single line that decides which. It is also where most wrong hulls come from.
pub fn build(points: []Point, hull: []Point) usize {
    const n = points.len;
    if (n == 0) return 0;
    std.debug.assert(hull.len >= 2 * n);
    std.mem.sort(Point, points, {}, lessThan);

    // Duplicate points are harmless to the sweep but can leave a degenerate hull, so a single distinct point
    // is answered directly.
    var distinct: usize = 1;
    for (1..n) |i| {
        if (points[i].x != points[i - 1].x or points[i].y != points[i - 1].y) distinct += 1;
    }
    if (distinct == 1) {
        hull[0] = points[0];
        return 1;
    }

    var k: usize = 0;

    // The lower boundary, left to right.
    for (points) |p| {
        while (k >= 2 and g.cross(hull[k - 2], hull[k - 1], p) <= 0) k -= 1;
        hull[k] = p;
        k += 1;
    }

    // The upper boundary, right to left. Starting at `k + 1` leaves the last point of the lower chain in place
    // as this chain's first point.
    const lower = k + 1;
    var i = n - 1;
    while (i > 0) : (i -= 1) {
        const p = points[i - 1];
        while (k >= lower and g.cross(hull[k - 2], hull[k - 1], p) <= 0) k -= 1;
        hull[k] = p;
        k += 1;
    }

    // The first point was written twice, once by each chain.
    return k - 1;
}
/// The same sweep with `< 0` instead of `<= 0`, so points lying exactly on an edge are kept.
///
/// Here so the program can measure the difference rather than assert it. Everything else is identical.
pub fn buildKeepingCollinear(points: []Point, hull: []Point) usize {
    const n = points.len;
    if (n == 0) return 0;
    std.debug.assert(hull.len >= 2 * n);
    std.mem.sort(Point, points, {}, lessThan);

    var distinct: usize = 1;
    for (1..n) |i| {
        if (points[i].x != points[i - 1].x or points[i].y != points[i - 1].y) distinct += 1;
    }
    if (distinct == 1) {
        hull[0] = points[0];
        return 1;
    }

    var k: usize = 0;
    for (points) |p| {
        while (k >= 2 and g.cross(hull[k - 2], hull[k - 1], p) < 0) k -= 1;
        hull[k] = p;
        k += 1;
    }
    const lower = k + 1;
    var i = n - 1;
    while (i > 0) : (i -= 1) {
        const p = points[i - 1];
        while (k >= lower and g.cross(hull[k - 2], hull[k - 1], p) < 0) k -= 1;
        hull[k] = p;
        k += 1;
    }
    return k - 1;
}

/// How long `std.mem.sort` alone takes on the same points, so the program can say what share of a hull build
/// is the sort rather than guessing.
pub fn sortOnly(points: []Point) void {
    std.mem.sort(Point, points, {}, lessThan);
}
// #endregion chain

// #region diameter
/// The largest squared distance between any two of the points.
///
/// The farthest pair is always two hull vertices, so this builds the hull first and then walks it with two
/// pointers - rotating calipers. O(n log n) for the sort against O(n^2) for every pair.
///
/// Squared, so no square root and no float. The comparison that drives the calipers is a cross product, so the
/// whole routine is exact.
pub fn diameterSquared(points: []Point, hull: []Point) i128 {
    const m = build(points, hull);
    if (m == 1) return 0;
    if (m == 2) return g.squaredDistance(hull[0], hull[1]);

    var best: i128 = 0;
    var j: usize = 1;
    for (0..m) |i| {
        const next_i = (i + 1) % m;
        // Advance j while the triangle grows: the area is largest when j is farthest from the edge i -> i+1.
        while (true) {
            const next_j = (j + 1) % m;
            const here = @abs(g.cross(hull[i], hull[next_i], hull[j]));
            const there = @abs(g.cross(hull[i], hull[next_i], hull[next_j]));
            if (there <= here) break;
            j = next_j;
        }
        best = @max(best, g.squaredDistance(hull[i], hull[j]));
        best = @max(best, g.squaredDistance(hull[next_i], hull[j]));
    }
    return best;
}
// #endregion diameter

const testing = std.testing;

// #region square
test "a square with a point inside" {
    var points = [_]Point{
        .{ .x = 0, .y = 0 },
        .{ .x = 4, .y = 0 },
        .{ .x = 4, .y = 4 },
        .{ .x = 0, .y = 4 },
        .{ .x = 2, .y = 2 }, // inside, so not on the hull
    };
    var hull: [16]Point = undefined;
    const m = build(&points, &hull);
    try testing.expectEqual(@as(usize, 4), m);
    try testing.expectEqual(@as(i128, 32), g.doubleArea(hull[0..m])); // 4 x 4 = 16, doubled
}
// #endregion square

// #region collinear
test "collinear points on an edge are excluded" {
    var points = [_]Point{
        .{ .x = 0, .y = 0 },
        .{ .x = 1, .y = 0 },
        .{ .x = 2, .y = 0 }, // exactly on the bottom edge
        .{ .x = 3, .y = 0 },
        .{ .x = 3, .y = 3 },
        .{ .x = 0, .y = 3 },
    };
    var hull: [16]Point = undefined;
    const m = build(&points, &hull);
    // Four corners, not six points: (1,0) and (2,0) lie on the edge from (0,0) to (3,0).
    try testing.expectEqual(@as(usize, 4), m);
}

test "every point collinear, so the hull is a segment" {
    var points = [_]Point{
        .{ .x = 0, .y = 0 },
        .{ .x = 1, .y = 1 },
        .{ .x = 2, .y = 2 },
        .{ .x = 3, .y = 3 },
    };
    var hull: [16]Point = undefined;
    const m = build(&points, &hull);
    try testing.expectEqual(@as(usize, 2), m);
    try testing.expectEqual(@as(i128, 0), g.doubleArea(hull[0..m]));
}
// #endregion collinear

test "the two collinear policies differ by exactly the points on an edge" {
    var a = [_]Point{
        .{ .x = 0, .y = 0 }, .{ .x = 1, .y = 0 }, .{ .x = 2, .y = 0 },
        .{ .x = 3, .y = 0 }, .{ .x = 3, .y = 3 }, .{ .x = 0, .y = 3 },
    };
    var b = a;
    var hull: [32]Point = undefined;
    try testing.expectEqual(@as(usize, 4), build(&a, &hull));
    try testing.expectEqual(@as(usize, 6), buildKeepingCollinear(&b, &hull));
}

test "one point, and repeated points" {
    var one = [_]Point{.{ .x = 5, .y = 5 }};
    var hull: [16]Point = undefined;
    try testing.expectEqual(@as(usize, 1), build(&one, &hull));

    var same = [_]Point{ .{ .x = 5, .y = 5 }, .{ .x = 5, .y = 5 }, .{ .x = 5, .y = 5 } };
    try testing.expectEqual(@as(usize, 1), build(&same, &hull));
}

test "the hull is counter-clockwise" {
    var points = [_]Point{
        .{ .x = 0, .y = 0 },
        .{ .x = 4, .y = 1 },
        .{ .x = 3, .y = 5 },
        .{ .x = -1, .y = 3 },
    };
    var hull: [16]Point = undefined;
    const m = build(&points, &hull);
    try testing.expectEqual(@as(usize, 4), m);
    // Positive doubled area means counter-clockwise, which every later step relies on.
    try testing.expect(g.doubleArea(hull[0..m]) > 0);
}

// #region cross-test
test "every point is inside the hull, and every hull vertex is extreme" {
    var rng = std.Random.DefaultPrng.init(1212);
    const r = rng.random();
    var points: [60]Point = undefined;
    var copy: [60]Point = undefined;
    var hull: [120]Point = undefined;

    for (0..1500) |_| {
        const n = r.intRangeAtMost(usize, 1, 60);
        for (points[0..n]) |*p| p.* = .{
            .x = r.intRangeAtMost(i64, -15, 15),
            .y = r.intRangeAtMost(i64, -15, 15),
        };
        @memcpy(copy[0..n], points[0..n]);

        const m = build(points[0..n], &hull);

        // Claim 1: no point is outside the hull. For a hull of 3 or more, that means no point is to the right
        // of any hull edge.
        if (m >= 3) {
            for (copy[0..n]) |p| {
                for (0..m) |i| {
                    const a = hull[i];
                    const b = hull[(i + 1) % m];
                    try testing.expect(g.cross(a, b, p) >= 0);
                }
            }
        }

        // Claim 2: every hull vertex is a real point of the input. A hull that invents a vertex satisfies
        // claim 1 perfectly, so this is a separate check rather than a formality.
        for (hull[0..m]) |h| {
            var present = false;
            for (copy[0..n]) |p| {
                if (p.x == h.x and p.y == h.y) present = true;
            }
            try testing.expect(present);
        }

        // Claim 3: no three consecutive hull vertices are collinear, which is what excluding them means.
        if (m >= 3) {
            for (0..m) |i| {
                try testing.expect(g.cross(hull[i], hull[(i + 1) % m], hull[(i + 2) % m]) > 0);
            }
        }
    }
}

test "the diameter agrees with checking every pair" {
    var rng = std.Random.DefaultPrng.init(3434);
    const r = rng.random();
    var points: [80]Point = undefined;
    var copy: [80]Point = undefined;
    var hull: [160]Point = undefined;

    for (0..1500) |_| {
        const n = r.intRangeAtMost(usize, 1, 80);
        for (points[0..n]) |*p| p.* = .{
            .x = r.intRangeAtMost(i64, -1000, 1000),
            .y = r.intRangeAtMost(i64, -1000, 1000),
        };
        @memcpy(copy[0..n], points[0..n]);

        var want: i128 = 0;
        for (0..n) |i| {
            for (i + 1..n) |j| {
                want = @max(want, g.squaredDistance(copy[i], copy[j]));
            }
        }

        try testing.expectEqual(want, diameterSquared(points[0..n], &hull));
    }
}
// #endregion cross-test
