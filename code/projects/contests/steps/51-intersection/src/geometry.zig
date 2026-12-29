//! The cross product, which is the only primitive this stage needs.
//!
//! Almost every geometry question a contest asks reduces to one number:
//!
//!     cross(o, a, b) = (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x)
//!
//! Its **sign** says whether going o -> a -> b turns left, turns right, or does not turn. Its **magnitude** is
//! twice the area of the triangle. Which side of a line, whether two segments cross, the convex hull, the area
//! of a polygon: all of them are this, read differently.
//!
//! The second thing this stage is about is staying in integers. Floating point makes every one of these
//! questions approximately answerable and none of them exactly answerable, and "approximately on the line" is
//! not an answer a judge accepts.

const std = @import("std");

pub const Point = struct {
    x: i64,
    y: i64,

    pub fn sub(a: Point, b: Point) Point {
        return .{ .x = a.x - b.x, .y = a.y - b.y };
    }
};

// #region cross
/// Twice the signed area of the triangle o, a, b. Positive means the turn o -> a -> b is to the left.
///
/// Returns i128. The inputs are i64, so the products are up to 2^126 and an i64 result would overflow for
/// coordinates past about 2^31 - which is well inside the range a problem will give you. Widening here is not
/// caution, it is the difference between right and wrong.
pub fn cross(o: Point, a: Point, b: Point) i128 {
    const ax: i128 = a.x - o.x;
    const ay: i128 = a.y - o.y;
    const bx: i128 = b.x - o.x;
    const by: i128 = b.y - o.y;
    return ax * by - ay * bx;
}

pub const Turn = enum { left, straight, right };

/// Which way the path o -> a -> b turns.
pub fn turn(o: Point, a: Point, b: Point) Turn {
    const c = cross(o, a, b);
    if (c > 0) return .left;
    if (c < 0) return .right;
    return .straight;
}
// #endregion cross

// #region area
/// Twice the signed area of a polygon, by the shoelace formula.
///
/// The sum of cross products of consecutive vertices about any origin. "Twice" is deliberate: the true area may
/// be a half-integer, and returning the doubled value keeps the whole computation exact. Divide at the very end,
/// and only if you must.
///
/// The sign says the winding direction: positive for counter-clockwise.
pub fn doubleArea(points: []const Point) i128 {
    if (points.len < 3) return 0;
    var total: i128 = 0;
    for (points, 0..) |p, i| {
        const q = points[(i + 1) % points.len];
        total += @as(i128, p.x) * @as(i128, q.y) - @as(i128, q.x) * @as(i128, p.y);
    }
    return total;
}
// #endregion area

// #region distance
/// The squared distance between two points.
///
/// Squared, because the square root is where exactness is lost. Comparing distances, finding the closest pair,
/// checking whether a point is inside a circle: all of them work on the square, and none of them needs the root.
/// Take the root only when printing.
pub fn squaredDistance(a: Point, b: Point) i128 {
    const dx: i128 = a.x - b.x;
    const dy: i128 = a.y - b.y;
    return dx * dx + dy * dy;
}
// #endregion distance

const testing = std.testing;

test "the sign of the cross product" {
    const o = Point{ .x = 0, .y = 0 };
    const right = Point{ .x = 1, .y = 0 };
    const up = Point{ .x = 0, .y = 1 };
    const down = Point{ .x = 0, .y = -1 };
    const along = Point{ .x = 2, .y = 0 };

    try testing.expectEqual(Turn.left, turn(o, right, up));
    try testing.expectEqual(Turn.right, turn(o, right, down));
    try testing.expectEqual(Turn.straight, turn(o, right, along));
    // And reversing the last two points reverses the turn.
    try testing.expectEqual(Turn.right, turn(o, up, right));
}

// #region overflow
test "the cross product survives coordinates an i64 result would not" {
    // Coordinates near 10^9, which a problem will give you. The products are near 10^18 and their difference
    // near 2 * 10^18 - past i64's maximum of 9.2 * 10^18 only in combination, but the intermediate products
    // alone reach 10^18 and two of them summed overflow for coordinates past about 3 * 10^9.
    const big: i64 = 2_000_000_000;
    const o = Point{ .x = -big, .y = -big };
    const a = Point{ .x = big, .y = -big };
    const b = Point{ .x = big, .y = big };

    // The true answer: (4e9) * (4e9) = 1.6e19, which does NOT fit in an i64.
    const expected: i128 = @as(i128, 4_000_000_000) * @as(i128, 4_000_000_000);
    try testing.expectEqual(expected, cross(o, a, b));
    try testing.expect(expected > std.math.maxInt(i64));
    try testing.expectEqual(Turn.left, turn(o, a, b));
}
// #endregion overflow

test "the shoelace formula on shapes whose area is known" {
    // A unit square: area 1, so doubled is 2.
    const square = [_]Point{
        .{ .x = 0, .y = 0 },
        .{ .x = 1, .y = 0 },
        .{ .x = 1, .y = 1 },
        .{ .x = 0, .y = 1 },
    };
    try testing.expectEqual(@as(i128, 2), doubleArea(&square));

    // The same square clockwise: the same magnitude, the other sign.
    const clockwise = [_]Point{
        .{ .x = 0, .y = 0 },
        .{ .x = 0, .y = 1 },
        .{ .x = 1, .y = 1 },
        .{ .x = 1, .y = 0 },
    };
    try testing.expectEqual(@as(i128, -2), doubleArea(&clockwise));

    // A triangle with area 1/2, which is why the function returns twice the area: the true value is not an
    // integer and halving it here would lose it.
    const triangle = [_]Point{
        .{ .x = 0, .y = 0 },
        .{ .x = 1, .y = 0 },
        .{ .x = 0, .y = 1 },
    };
    try testing.expectEqual(@as(i128, 1), doubleArea(&triangle));
}

// #region cross-test
test "the cross product agrees with the determinant computed as floating point, where that is exact" {
    var rng = std.Random.DefaultPrng.init(1009);
    const r = rng.random();
    for (0..20_000) |_| {
        // Small coordinates, where a double represents every product exactly - so any disagreement is a bug in
        // the integer version rather than the float's rounding.
        const o = Point{ .x = r.intRangeAtMost(i64, -1000, 1000), .y = r.intRangeAtMost(i64, -1000, 1000) };
        const a = Point{ .x = r.intRangeAtMost(i64, -1000, 1000), .y = r.intRangeAtMost(i64, -1000, 1000) };
        const b = Point{ .x = r.intRangeAtMost(i64, -1000, 1000), .y = r.intRangeAtMost(i64, -1000, 1000) };

        const ax: f64 = @floatFromInt(a.x - o.x);
        const ay: f64 = @floatFromInt(a.y - o.y);
        const bx: f64 = @floatFromInt(b.x - o.x);
        const by: f64 = @floatFromInt(b.y - o.y);
        const as_float = ax * by - ay * bx;

        try testing.expectEqual(@as(i128, @intFromFloat(as_float)), cross(o, a, b));
    }
}

test "the shoelace formula agrees with splitting the polygon into triangles" {
    var rng = std.Random.DefaultPrng.init(2018);
    const r = rng.random();

    for (0..2000) |_| {
        // A convex polygon, built as points on a circle so the order is right and the triangle fan is valid.
        const n = r.intRangeAtMost(usize, 3, 12);
        var points: [12]Point = undefined;
        const radius: f64 = 1000;
        for (0..n) |i| {
            const angle = 2 * std.math.pi * @as(f64, @floatFromInt(i)) / @as(f64, @floatFromInt(n));
            points[i] = .{
                .x = @intFromFloat(@round(radius * @cos(angle))),
                .y = @intFromFloat(@round(radius * @sin(angle))),
            };
        }

        // The fan: triangles from vertex 0 to each consecutive pair.
        var fan: i128 = 0;
        for (1..n - 1) |i| fan += cross(points[0], points[i], points[i + 1]);

        try testing.expectEqual(fan, doubleArea(points[0..n]));
    }
}

test "squared distance agrees with the root, where the root is exact" {
    const cases = [_]struct { a: Point, b: Point, d: i128 }{
        .{ .a = .{ .x = 0, .y = 0 }, .b = .{ .x = 3, .y = 4 }, .d = 25 },
        .{ .a = .{ .x = 0, .y = 0 }, .b = .{ .x = 0, .y = 0 }, .d = 0 },
        .{ .a = .{ .x = -5, .y = -12 }, .b = .{ .x = 0, .y = 0 }, .d = 169 },
    };
    for (cases) |c| {
        try testing.expectEqual(c.d, squaredDistance(c.a, c.b));
    }
}
// #endregion cross-test
