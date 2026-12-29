//! Do two segments cross?
//!
//! The clean case is four cross products: the endpoints of each segment must fall on opposite sides of the
//! other segment's line. That is three lines of code and it is wrong, because it answers a slightly different
//! question than the one asked whenever anything is collinear.
//!
//! The collinear cases are the whole step. Touching at an endpoint, overlapping along a stretch, one segment
//! inside the other, meeting at a single shared point: a problem that says "do these cross" has an opinion
//! about every one of them, and the code has to as well.

const std = @import("std");
const g = @import("geometry.zig");
const side = @import("side.zig");
const Point = g.Point;

// #region sign
/// -1, 0 or 1 according to the sign of the cross product.
///
/// Reducing to a sign early is what keeps the rest of the code readable, and it is also where the exactness
/// matters: the sign of an i128 is the answer, and the sign of a float is a guess.
fn sign(o: Point, a: Point, b: Point) i8 {
    const c = g.cross(o, a, b);
    if (c > 0) return 1;
    if (c < 0) return -1;
    return 0;
}
// #endregion sign

// #region proper
/// Do the segments `a1-a2` and `b1-b2` share at least one point?
///
/// The four signs say where each endpoint falls relative to the other segment. When all four are non-zero, the
/// answer is simply that the two pairs disagree - a **proper** crossing, with the segments passing through each
/// other at one interior point.
///
/// Any zero means an endpoint lies on the other segment's line, and then the sign test is not enough: the point
/// could be on the line but beyond the segment's end. That is what the four `onSegment` checks are for, and
/// they are not corner cases bolted on afterwards - they are four more of the five ways two segments can meet.
pub fn intersects(a1: Point, a2: Point, b1: Point, b2: Point) bool {
    const d1 = sign(b1, b2, a1);
    const d2 = sign(b1, b2, a2);
    const d3 = sign(a1, a2, b1);
    const d4 = sign(a1, a2, b2);

    // The clean case: each segment's endpoints straddle the other's line.
    if (((d1 > 0 and d2 < 0) or (d1 < 0 and d2 > 0)) and
        ((d3 > 0 and d4 < 0) or (d3 < 0 and d4 > 0))) return true;

    // Everything else needs an endpoint to actually lie on the other segment, not merely on its line.
    if (d1 == 0 and side.onSegment(b1, b2, a1)) return true;
    if (d2 == 0 and side.onSegment(b1, b2, a2)) return true;
    if (d3 == 0 and side.onSegment(a1, a2, b1)) return true;
    if (d4 == 0 and side.onSegment(a1, a2, b2)) return true;
    return false;
}
// #endregion proper

pub const Kind = enum { none, point, overlap };

// #region kind
/// Not just whether, but how: no shared point, exactly one, or a whole stretch.
///
/// Many problems need the distinction. "How many points do these segments share" has the answers 0, 1 and
/// infinity, and a function returning a bool has thrown away the third.
///
/// Collinear and overlapping is the case to get right, and the test is the bounding boxes: two collinear
/// segments overlap in more than a point exactly when their projections onto both axes overlap in more than a
/// point.
pub fn kindOf(a1: Point, a2: Point, b1: Point, b2: Point) Kind {
    if (!intersects(a1, a2, b1, b2)) return .none;

    const collinear = g.cross(a1, a2, b1) == 0 and g.cross(a1, a2, b2) == 0;
    if (!collinear) return .point;

    // Collinear. They share a stretch unless they touch at exactly one end.
    const lo_x = @max(@min(a1.x, a2.x), @min(b1.x, b2.x));
    const hi_x = @min(@max(a1.x, a2.x), @max(b1.x, b2.x));
    const lo_y = @max(@min(a1.y, a2.y), @min(b1.y, b2.y));
    const hi_y = @min(@max(a1.y, a2.y), @max(b1.y, b2.y));
    if (lo_x == hi_x and lo_y == hi_y) return .point;
    return .overlap;
}
// #endregion kind

const testing = std.testing;

// #region fivecases
test "the five ways two segments can meet" {
    const cases = [_]struct {
        name: []const u8,
        a1: Point,
        a2: Point,
        b1: Point,
        b2: Point,
        want: Kind,
    }{
        .{
            .name = "a proper crossing",
            .a1 = .{ .x = 0, .y = 0 },
            .a2 = .{ .x = 4, .y = 4 },
            .b1 = .{ .x = 0, .y = 4 },
            .b2 = .{ .x = 4, .y = 0 },
            .want = .point,
        },
        .{
            .name = "touching at an endpoint",
            .a1 = .{ .x = 0, .y = 0 },
            .a2 = .{ .x = 4, .y = 4 },
            .b1 = .{ .x = 4, .y = 4 },
            .b2 = .{ .x = 8, .y = 0 },
            .want = .point,
        },
        .{
            .name = "an endpoint touching the middle of the other",
            .a1 = .{ .x = 0, .y = 0 },
            .a2 = .{ .x = 4, .y = 4 },
            .b1 = .{ .x = 2, .y = 2 },
            .b2 = .{ .x = 6, .y = 0 },
            .want = .point,
        },
        .{
            .name = "collinear and overlapping",
            .a1 = .{ .x = 0, .y = 0 },
            .a2 = .{ .x = 4, .y = 4 },
            .b1 = .{ .x = 2, .y = 2 },
            .b2 = .{ .x = 6, .y = 6 },
            .want = .overlap,
        },
        .{
            .name = "collinear, meeting at exactly one point",
            .a1 = .{ .x = 0, .y = 0 },
            .a2 = .{ .x = 4, .y = 4 },
            .b1 = .{ .x = 4, .y = 4 },
            .b2 = .{ .x = 8, .y = 8 },
            .want = .point,
        },
        .{
            .name = "collinear and apart",
            .a1 = .{ .x = 0, .y = 0 },
            .a2 = .{ .x = 2, .y = 2 },
            .b1 = .{ .x = 4, .y = 4 },
            .b2 = .{ .x = 6, .y = 6 },
            .want = .none,
        },
        .{
            .name = "parallel and apart",
            .a1 = .{ .x = 0, .y = 0 },
            .a2 = .{ .x = 4, .y = 0 },
            .b1 = .{ .x = 0, .y = 1 },
            .b2 = .{ .x = 4, .y = 1 },
            .want = .none,
        },
        .{
            .name = "crossing lines, segments too short to meet",
            .a1 = .{ .x = 0, .y = 0 },
            .a2 = .{ .x = 1, .y = 1 },
            .b1 = .{ .x = 0, .y = 4 },
            .b2 = .{ .x = 4, .y = 0 },
            .want = .none,
        },
    };

    for (cases) |c| {
        try testing.expectEqual(c.want, kindOf(c.a1, c.a2, c.b1, c.b2));
        try testing.expectEqual(c.want != .none, intersects(c.a1, c.a2, c.b1, c.b2));
        // And the answer must not depend on which segment is named first, or on endpoint order.
        try testing.expectEqual(c.want, kindOf(c.b1, c.b2, c.a1, c.a2));
        try testing.expectEqual(c.want, kindOf(c.a2, c.a1, c.b1, c.b2));
        try testing.expectEqual(c.want, kindOf(c.a1, c.a2, c.b2, c.b1));
    }
}
// #endregion fivecases

test "a degenerate segment, which is a point" {
    const p = Point{ .x = 2, .y = 2 };
    // A point on the segment.
    try testing.expect(intersects(.{ .x = 0, .y = 0 }, .{ .x = 4, .y = 4 }, p, p));
    // A point off it.
    try testing.expect(!intersects(.{ .x = 0, .y = 0 }, .{ .x = 4, .y = 4 }, .{ .x = 2, .y = 3 }, .{ .x = 2, .y = 3 }));
    // Two identical points.
    try testing.expect(intersects(p, p, p, p));
    try testing.expectEqual(Kind.point, kindOf(p, p, p, p));
}

// #region cross-test
test "intersection agrees with searching the whole integer grid for a shared point" {
    var rng = std.Random.DefaultPrng.init(1234);
    const r = rng.random();

    for (0..4000) |_| {
        // Tiny coordinates, so every shared point is at a half-integer at worst and the search below can find
        // it by scanning doubled coordinates.
        const a1 = Point{ .x = r.intRangeAtMost(i64, 0, 5), .y = r.intRangeAtMost(i64, 0, 5) };
        const a2 = Point{ .x = r.intRangeAtMost(i64, 0, 5), .y = r.intRangeAtMost(i64, 0, 5) };
        const b1 = Point{ .x = r.intRangeAtMost(i64, 0, 5), .y = r.intRangeAtMost(i64, 0, 5) };
        const b2 = Point{ .x = r.intRangeAtMost(i64, 0, 5), .y = r.intRangeAtMost(i64, 0, 5) };

        const got = intersects(a1, a2, b1, b2);

        // The independent answer: look for a point on both segments. Doubling the coordinates means any
        // intersection of two segments with these endpoints lands on a grid point - a shared point of two
        // segments on a small integer grid is rational with a small denominator, and for a 6x6 grid doubling
        // is not always enough, so this searches a 12x refinement to be safe.
        const scale = 12;
        var found = false;
        var x: i64 = 0;
        while (x <= 5 * scale and !found) : (x += 1) {
            var y: i64 = 0;
            while (y <= 5 * scale) : (y += 1) {
                const p = Point{ .x = x, .y = y };
                const sa1 = Point{ .x = a1.x * scale, .y = a1.y * scale };
                const sa2 = Point{ .x = a2.x * scale, .y = a2.y * scale };
                const sb1 = Point{ .x = b1.x * scale, .y = b1.y * scale };
                const sb2 = Point{ .x = b2.x * scale, .y = b2.y * scale };
                if (side.onSegment(sa1, sa2, p) and side.onSegment(sb1, sb2, p)) {
                    found = true;
                    break;
                }
            }
        }

        // The search can miss an intersection whose coordinates need a finer grid, so a found point proves
        // they intersect, while not finding one does not prove they do not. Only the direction that is sound
        // is asserted - which is the honest thing to do with an incomplete reference.
        if (found) try testing.expect(got);
    }
}

test "intersection agrees with solving for the parameters in floating point" {
    var rng = std.Random.DefaultPrng.init(4321);
    const r = rng.random();

    for (0..20_000) |_| {
        const a1 = Point{ .x = r.intRangeAtMost(i64, -20, 20), .y = r.intRangeAtMost(i64, -20, 20) };
        const a2 = Point{ .x = r.intRangeAtMost(i64, -20, 20), .y = r.intRangeAtMost(i64, -20, 20) };
        const b1 = Point{ .x = r.intRangeAtMost(i64, -20, 20), .y = r.intRangeAtMost(i64, -20, 20) };
        const b2 = Point{ .x = r.intRangeAtMost(i64, -20, 20), .y = r.intRangeAtMost(i64, -20, 20) };

        const got = intersects(a1, a2, b1, b2);

        // Solve a1 + t*(a2-a1) = b1 + u*(b2-b1) for t and u. With small integer coordinates the determinant
        // and the numerators are exact in a double, so this is a fair reference for the non-parallel case.
        const rx: f64 = @floatFromInt(a2.x - a1.x);
        const ry: f64 = @floatFromInt(a2.y - a1.y);
        const sx: f64 = @floatFromInt(b2.x - b1.x);
        const sy: f64 = @floatFromInt(b2.y - b1.y);
        const det = rx * sy - ry * sx;
        if (det == 0) continue; // parallel or collinear: the parametric form says nothing, which is its flaw

        const qx: f64 = @floatFromInt(b1.x - a1.x);
        const qy: f64 = @floatFromInt(b1.y - a1.y);
        const t = (qx * sy - qy * sx) / det;
        const u = (qx * ry - qy * rx) / det;
        const want = t >= 0 and t <= 1 and u >= 0 and u <= 1;

        try testing.expectEqual(want, got);
    }
}
// #endregion cross-test
