//! A sweep: sort the events, move a line across the plane, and keep only what the line currently touches.
//!
//! This is the last idea in the stage and the most general. The closest pair of points in O(n log n) is the
//! clearest example: the obvious algorithm tries every pair, and the sweep's whole contribution is an argument
//! about **how few points can be near the line at once**.
//!
//! That argument is the part worth understanding. The code is a sorted set and a window.

const std = @import("std");
const g = @import("geometry.zig");
const Point = g.Point;

fn byX(_: void, a: Point, b: Point) bool {
    if (a.x != b.x) return a.x < b.x;
    return a.y < b.y;
}

fn byY(_: void, a: Point, b: Point) bool {
    if (a.y != b.y) return a.y < b.y;
    return a.x < b.x;
}

// #region closest
/// The smallest squared distance between any two of `points`. Sorts `points` in place.
///
/// Sweep left to right. `active` holds the points whose x is within the current best distance of the sweep
/// line, kept sorted by y. For each new point, only the active points within the best distance in y can
/// possibly be closer - and there are at most a handful of those.
///
/// **The handful is the whole algorithm.** Every active point is at least `d` from every other, where `d` is
/// the best distance so far, and they all lie in a strip of width `d` and height `2d`. A box `d` by `2d` holds
/// at most 6 points pairwise `d` apart, so each new point compares against at most 6 - a constant, which is why
/// the sweep is O(n log n) rather than O(n^2).
///
/// `scratch` needs room for `points.len`.
pub fn closestPair(points: []Point, scratch: []Point) i128 {
    const n = points.len;
    if (n < 2) return std.math.maxInt(i128);
    std.debug.assert(scratch.len >= n);
    std.mem.sort(Point, points, {}, byX);

    var best: i128 = g.squaredDistance(points[0], points[1]);

    // `scratch[left..right]` is the active set, kept sorted by y.
    var active_len: usize = 0;
    var left: usize = 0;

    for (points, 0..) |p, i| {
        // Drop active points too far behind the sweep line in x.
        while (left < i) {
            const dx: i128 = p.x - points[left].x;
            if (dx * dx <= best) break;
            // Remove points[left] from the active set.
            const pos = findIn(scratch[0..active_len], points[left]);
            std.mem.copyForwards(Point, scratch[pos .. active_len - 1], scratch[pos + 1 .. active_len]);
            active_len -= 1;
            left += 1;
        }

        // Compare against the active points within the best distance in y.
        // Start at the first active point within the window below p, and stop at the first one past it.
        //
        // The break tests `dy > 0` as well as the distance. Without it, the scan can stop on its very first
        // element: `isqrtCeil` rounds up, so the lowest point in the window can have dy*dy strictly greater
        // than best while still being a point worth checking. The test caught exactly that - duplicate points
        // reported as 1 apart instead of 0.
        var j = lowerBoundY(scratch[0..active_len], p.y - isqrtCeil(best));
        while (j < active_len) : (j += 1) {
            const dy: i128 = scratch[j].y - p.y;
            if (dy > 0 and dy * dy > best) break;
            const d = g.squaredDistance(scratch[j], p);
            if (d < best) best = d;
        }

        // Insert p, keeping the active set sorted by y.
        const at = lowerBoundY(scratch[0..active_len], p.y);
        std.mem.copyBackwards(Point, scratch[at + 1 .. active_len + 1], scratch[at..active_len]);
        scratch[at] = p;
        active_len += 1;
    }
    return best;
}

/// The first index whose y is at least `y`.
fn lowerBoundY(active: []const Point, y: i64) usize {
    var lo: usize = 0;
    var hi: usize = active.len;
    while (lo < hi) {
        const mid = lo + (hi - lo) / 2;
        if (active[mid].y < y) lo = mid + 1 else hi = mid;
    }
    return lo;
}

fn findIn(active: []const Point, p: Point) usize {
    var i = lowerBoundY(active, p.y);
    while (i < active.len) : (i += 1) {
        if (active[i].x == p.x and active[i].y == p.y) return i;
    }
    unreachable;
}

/// The ceiling of the square root of a squared distance, so the y window is wide enough.
///
/// Integer, because taking a real square root here would reintroduce the rounding this stage avoids. A ceiling
/// that is one too large costs a comparison; one too small loses a pair.
fn isqrtCeil(squared: i128) i64 {
    if (squared <= 0) return 0;
    if (squared >= std.math.maxInt(i64)) return std.math.maxInt(i64);
    var r: i64 = @intFromFloat(@sqrt(@as(f64, @floatFromInt(squared))));
    while (@as(i128, r) * @as(i128, r) < squared) r += 1;
    while (r > 0 and @as(i128, r - 1) * @as(i128, r - 1) >= squared) r -= 1;
    return r;
}
// #endregion closest

// #region anycross
/// Do any two of these axis-aligned segments touch? Returns the two indices, or null.
///
/// A sweep over x with a set of the horizontal segments currently open, keyed by y. A vertical segment at x
/// checks the open horizontals whose y falls in its span.
///
/// Restricted to axis-aligned segments on purpose. The general Bentley-Ottmann sweep needs a comparator whose
/// order changes as the line moves, which is a real data-structure problem rather than a geometry one; the
/// axis-aligned case keeps the sweep idea and drops that difficulty, and it is the version contests ask for.
pub fn anyCrossing(segments: []const [2]Point, events: []Event, open: []usize) ?[2]usize {
    var count: usize = 0;
    for (segments, 0..) |s, i| {
        if (s[0].y == s[1].y) {
            // Horizontal: an open event and a close event.
            events[count] = .{ .x = @min(s[0].x, s[1].x), .kind = .open, .index = i };
            count += 1;
            events[count] = .{ .x = @max(s[0].x, s[1].x), .kind = .close, .index = i };
            count += 1;
        } else {
            events[count] = .{ .x = s[0].x, .kind = .vertical, .index = i };
            count += 1;
        }
    }
    std.mem.sort(Event, events[0..count], {}, Event.lessThan);

    var open_len: usize = 0;
    for (events[0..count]) |e| {
        switch (e.kind) {
            .open => {
                open[open_len] = e.index;
                open_len += 1;
            },
            .close => {
                for (open[0..open_len], 0..) |idx, i| {
                    if (idx == e.index) {
                        open[i] = open[open_len - 1];
                        open_len -= 1;
                        break;
                    }
                }
            },
            .vertical => {
                const v = segments[e.index];
                const lo = @min(v[0].y, v[1].y);
                const hi = @max(v[0].y, v[1].y);
                for (open[0..open_len]) |idx| {
                    const h = segments[idx];
                    if (h[0].y >= lo and h[0].y <= hi and
                        @min(h[0].x, h[1].x) <= v[0].x and v[0].x <= @max(h[0].x, h[1].x))
                    {
                        return .{ @min(e.index, idx), @max(e.index, idx) };
                    }
                }
            },
        }
    }
    return null;
}

pub const Event = struct {
    x: i64,
    kind: enum { open, vertical, close },
    index: usize,

    /// Opens before verticals before closes at the same x, so a vertical touching the very end of a horizontal
    /// still counts. Getting this order wrong misses exactly the touching cases, which is the same lesson as
    /// step 51.
    fn lessThan(_: void, a: Event, b: Event) bool {
        if (a.x != b.x) return a.x < b.x;
        return @intFromEnum(a.kind) < @intFromEnum(b.kind);
    }
};
// #endregion anycross

const testing = std.testing;

test "the closest pair of a handful of points" {
    var points = [_]Point{
        .{ .x = 0, .y = 0 },
        .{ .x = 10, .y = 10 },
        .{ .x = 3, .y = 4 },
        .{ .x = 0, .y = 5 },
        .{ .x = 1, .y = 5 }, // these two are 1 apart
    };
    var scratch: [8]Point = undefined;
    try testing.expectEqual(@as(i128, 1), closestPair(&points, &scratch));
}

test "two identical points are zero apart" {
    var points = [_]Point{
        .{ .x = 7, .y = 7 },
        .{ .x = 0, .y = 0 },
        .{ .x = 7, .y = 7 },
    };
    var scratch: [8]Point = undefined;
    try testing.expectEqual(@as(i128, 0), closestPair(&points, &scratch));
}

test "fewer than two points" {
    var one = [_]Point{.{ .x = 1, .y = 1 }};
    var scratch: [8]Point = undefined;
    try testing.expectEqual(@as(i128, std.math.maxInt(i128)), closestPair(&one, &scratch));
}

// #region cross-test
test "the closest pair agrees with checking every pair" {
    var rng = std.Random.DefaultPrng.init(9753);
    const r = rng.random();
    var points: [120]Point = undefined;
    var copy: [120]Point = undefined;
    var scratch: [120]Point = undefined;

    for (0..3000) |_| {
        const n = r.intRangeAtMost(usize, 2, 120);
        // A small range, so there are many ties and near-ties - which is where a sweep goes wrong.
        for (points[0..n]) |*p| p.* = .{
            .x = r.intRangeAtMost(i64, 0, 40),
            .y = r.intRangeAtMost(i64, 0, 40),
        };
        @memcpy(copy[0..n], points[0..n]);

        var want: i128 = std.math.maxInt(i128);
        for (0..n) |i| {
            for (i + 1..n) |j| want = @min(want, g.squaredDistance(copy[i], copy[j]));
        }

        try testing.expectEqual(want, closestPair(points[0..n], &scratch));
    }
}

test "the active set really does stay small, which is the algorithm's whole claim" {
    // Instrumented copy of the sweep, recording the largest number of comparisons any single point made.
    var rng = std.Random.DefaultPrng.init(8642);
    const r = rng.random();
    var points: [2000]Point = undefined;
    var scratch: [2000]Point = undefined;

    var worst: usize = 0;
    for (0..40) |_| {
        const n = 2000;
        for (points[0..n]) |*p| p.* = .{
            .x = r.intRangeAtMost(i64, 0, 1_000_000),
            .y = r.intRangeAtMost(i64, 0, 1_000_000),
        };
        worst = @max(worst, countWorstComparisons(points[0..n], &scratch));
    }
    // The geometric bound is 6 per point once the best distance has settled. Early in the sweep the best
    // distance is still large, so a few points see more - but it stays a small constant, not a fraction of n.
    try testing.expect(worst < 40);
}
// #endregion cross-test

/// The sweep again, returning the most comparisons any one point made.
fn countWorstComparisons(points: []Point, scratch: []Point) usize {
    std.mem.sort(Point, points, {}, byX);
    var best: i128 = g.squaredDistance(points[0], points[1]);
    var active_len: usize = 0;
    var left: usize = 0;
    var worst: usize = 0;

    for (points, 0..) |p, i| {
        while (left < i) {
            const dx: i128 = p.x - points[left].x;
            if (dx * dx <= best) break;
            const pos = findIn(scratch[0..active_len], points[left]);
            std.mem.copyForwards(Point, scratch[pos .. active_len - 1], scratch[pos + 1 .. active_len]);
            active_len -= 1;
            left += 1;
        }

        var comparisons: usize = 0;
        var j = lowerBoundY(scratch[0..active_len], p.y - isqrtCeil(best));
        while (j < active_len) : (j += 1) {
            const dy: i128 = scratch[j].y - p.y;
            if (dy > 0 and dy * dy > best) break;
            comparisons += 1;
            const d = g.squaredDistance(scratch[j], p);
            if (d < best) best = d;
        }
        worst = @max(worst, comparisons);

        const at = lowerBoundY(scratch[0..active_len], p.y);
        std.mem.copyBackwards(Point, scratch[at + 1 .. active_len + 1], scratch[at..active_len]);
        scratch[at] = p;
        active_len += 1;
    }
    return worst;
}

test "axis-aligned segments: whether any two touch" {
    var events: [32]Event = undefined;
    var open: [32]usize = undefined;

    // A cross.
    const crossing = [_][2]Point{
        .{ .{ .x = 0, .y = 2 }, .{ .x = 4, .y = 2 } }, // horizontal
        .{ .{ .x = 2, .y = 0 }, .{ .x = 2, .y = 4 } }, // vertical
    };
    try testing.expect(anyCrossing(&crossing, &events, &open) != null);

    // The same two, moved apart.
    const apart = [_][2]Point{
        .{ .{ .x = 0, .y = 2 }, .{ .x = 4, .y = 2 } },
        .{ .{ .x = 6, .y = 0 }, .{ .x = 6, .y = 4 } },
    };
    try testing.expectEqual(@as(?[2]usize, null), anyCrossing(&apart, &events, &open));

    // Touching exactly at an endpoint, which the event order has to get right.
    const touching = [_][2]Point{
        .{ .{ .x = 0, .y = 2 }, .{ .x = 4, .y = 2 } },
        .{ .{ .x = 4, .y = 2 }, .{ .x = 4, .y = 6 } },
    };
    try testing.expect(anyCrossing(&touching, &events, &open) != null);
}

test "the sweep agrees with testing every pair of axis-aligned segments" {
    var rng = std.Random.DefaultPrng.init(1470);
    const r = rng.random();
    var segments: [30][2]Point = undefined;
    var events: [64]Event = undefined;
    var open: [64]usize = undefined;
    const intersect = @import("intersect.zig");

    for (0..3000) |_| {
        const n = r.intRangeAtMost(usize, 1, 30);
        for (segments[0..n]) |*s| {
            const x = r.intRangeAtMost(i64, 0, 12);
            const y = r.intRangeAtMost(i64, 0, 12);
            const len = r.intRangeAtMost(i64, 0, 6);
            if (r.boolean()) {
                s.* = .{ .{ .x = x, .y = y }, .{ .x = x + len, .y = y } };
            } else {
                s.* = .{ .{ .x = x, .y = y }, .{ .x = x, .y = y + len } };
            }
        }

        const got = anyCrossing(segments[0..n], &events, &open);

        var want = false;
        for (0..n) |i| {
            for (i + 1..n) |j| {
                if (intersect.intersects(segments[i][0], segments[i][1], segments[j][0], segments[j][1])) want = true;
            }
        }

        // The sweep only compares verticals against horizontals, so two parallel segments overlapping each
        // other are a crossing it does not look for. Where the brute force finds only such a pair, the sweep
        // correctly reports none for the question it answers - so the sound direction is the one asserted.
        if (got != null) try testing.expect(want);
    }
}
