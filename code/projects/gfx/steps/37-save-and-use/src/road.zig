//! A smooth, closed road through any points, and driving along it at an even speed.

const std = @import("std");
const ease = @import("ease.zig");
const geometry = @import("geometry.zig");
const vector = @import("vector.zig");
const Arrow = vector.Arrow;
const Point = geometry.Point;

// #region road
/// Where the road is at `t`. At 0 it's at the first point, at 1 at the second, and after the last one it's at the first
/// again.
pub fn at(points: []const Point, t: f32) Point {
    const whole = @floor(t);
    const i: usize = @intFromFloat(whole);
    const a = points[i % points.len];
    const b = points[(i + 1) % points.len];
    // Two handles: straight ahead after `a`, and straight back before `b`.
    const after = vector.moved(a, ahead(points, i).times(1.0 / 3.0));
    const before = vector.moved(b, ahead(points, i + 1).times(-1.0 / 3.0));
    return bend4(a, after, before, b, t - whole);
}

/// Which way the road goes at a point: as from the point before it to the point after it, and half as long.
fn ahead(points: []const Point, i: usize) Arrow {
    const before = points[(i + points.len - 1) % points.len];
    const after = points[(i + 1) % points.len];
    return vector.way(before, after).times(0.5);
}

/// A bent path with two handles: one more mix than with one.
fn bend4(a: Point, h: Point, k: Point, b: Point, t: f32) Point {
    return ease.mixPoints(ease.bend(a, h, k, t), ease.bend(h, k, b, t), t);
}
// #endregion road

// #region ruler
/// How long the road is up to each of many places along it.
pub const Ruler = struct {
    const count = 512;
    points: []const Point,
    /// `lengths[i]` is the way from the start to the place i / count of the way round.
    lengths: [count + 1]f32,

    pub fn of(points: []const Point) Ruler {
        var ruler: Ruler = .{ .points = points, .lengths = undefined };
        ruler.lengths[0] = 0;
        var last = points[0];
        for (1..count + 1) |i| {
            const here = at(points, ruler.time(@floatFromInt(i)));
            ruler.lengths[i] = ruler.lengths[i - 1] + geometry.distance(last, here);
            last = here;
        }
        return ruler;
    }

    pub fn length(ruler: *const Ruler) f32 {
        return ruler.lengths[count];
    }

    /// Where you are after driving so far from the start. It goes round as often as you like.
    pub fn after(ruler: *const Ruler, driven: f32) Point {
        const way = @mod(driven, ruler.length());
        // The first mark that isn't before this place, and how far we are between it and the one before.
        const next = @max(1, std.sort.lowerBound(f32, &ruler.lengths, way, order));
        const low = ruler.lengths[next - 1];
        const part = (way - low) / (ruler.lengths[next] - low);
        return at(ruler.points, ruler.time(@as(f32, @floatFromInt(next - 1)) + part));
    }

    fn time(ruler: *const Ruler, mark: f32) f32 {
        return mark / count * @as(f32, @floatFromInt(ruler.points.len));
    }

    fn order(way: f32, mark: f32) std.math.Order {
        return std.math.order(way, mark);
    }
};
// #endregion ruler

// #region test
const some = [_]Point{ .{ .x = -4, .y = -3 }, .{ .x = -3, .y = 3 }, .{ .x = 1, .y = 0 }, .{ .x = 4, .y = 3 }, .{ .x = 4.5, .y = -4 } };

test "the road goes through every point, and round to the first" {
    for (some, 0..) |p, i| {
        const here = at(&some, @floatFromInt(i));
        try std.testing.expectApproxEqAbs(0, geometry.distance(p, here), 0.0001);
    }
    try std.testing.expectApproxEqAbs(0, geometry.distance(some[0], at(&some, 5)), 0.0001);
}

test "there's no corner: it leaves a point as it came" {
    for (1..some.len) |i| {
        const t: f32 = @floatFromInt(i);
        const came = vector.way(at(&some, t - 0.01), some[i]).unit().?;
        const leaves = vector.way(some[i], at(&some, t + 0.01)).unit().?;
        try std.testing.expect(came.dot(leaves) > 0.99);
    }
}

test "twelve points on a circle give a circle" {
    var points: [12]Point = undefined;
    for (&points, 0..) |*p, i| {
        const a = @as(f32, @floatFromInt(i)) * std.math.pi / 6.0;
        p.* = .{ .x = 2 * @cos(a), .y = 2 * @sin(a) };
    }
    try std.testing.expectApproxEqAbs(4 * std.math.pi, Ruler.of(&points).length(), 0.05);
}

test "equal ways are equally long, and equal times aren't" {
    const ruler: Ruler = .of(&some);
    try std.testing.expect(gaps(ruler, .even) < 1.02);
    try std.testing.expect(gaps(ruler, .by_time) > 1.5);
}

/// How many times longer the longest of 400 parts of the road is than the shortest. They're
/// measured straight, so with fewer parts, tight bends would look shorter than they are.
fn gaps(ruler: Ruler, way: enum { even, by_time }) f32 {
    var shortest: f32 = std.math.inf(f32);
    var longest: f32 = 0;
    var last = ruler.points[0];
    for (1..401) |i| {
        const part = @as(f32, @floatFromInt(i)) / 400;
        const here = switch (way) {
            .even => ruler.after(part * ruler.length()),
            .by_time => at(ruler.points, part * @as(f32, @floatFromInt(ruler.points.len))),
        };
        shortest = @min(shortest, geometry.distance(last, here));
        longest = @max(longest, geometry.distance(last, here));
        last = here;
    }
    return longest / shortest;
}
// #endregion test
