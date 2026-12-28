//! Directions that a matrix only stretches, and the ones in which data differs most.

const std = @import("std");
const Matrix = @import("matrix.zig").Matrix;

// #region strongest
/// A direction that a matrix only stretches, and how much: an eigenvector and its eigenvalue.
pub fn Pair(comptime size: usize) type {
    return struct {
        stretch: f64,
        direction: [size]f64,
        rounds: usize,
        /// False when no starting direction settled: the answer is the last guess, not an eigenpair. A matrix whose
        /// two strongest stretches are the same size apart from their sign has no single strongest direction, and
        /// this method cannot find one however long it runs.
        settled: bool = true,
    };
}

/// The direction that gets stretched most, for a matrix that's its own mirror image (`m[i][j] == m[j][i]`): use it again and
/// again, and make the arrow 1 long each time.
pub fn strongest(comptime size: usize, m: Matrix(size, size)) Pair(size) {
    // One starting direction is not always enough. A start the matrix sends to zero stays zero for ever, and the
    // answer that comes back is a stretch of 0 in no direction at all: the covariance of the rows [1, -2] and
    // [-1, 2] does that to the first start below, and its real answer is 5. And where the two strongest stretches
    // are the same size with opposite signs, the arrow swings between two directions and never settles, however
    // long it is left. So each start is tried in turn, and the first that settles is the answer. The first start
    // is the one this has always used, so a matrix that worked before gives the same answer, to the last digit.
    var attempt: usize = 0;
    while (attempt <= size) : (attempt += 1) {
        var v: [size]f64 = @splat(0);
        if (attempt == 0) {
            for (&v, 1..) |*number, i| number.* = 1 / @as(f64, @floatFromInt(i)); // not in line with any special direction, one hopes
        } else {
            v[attempt - 1] = 1; // along one axis, which no two of these share
        }
        v = unit(v);
        const sent = m.move(v);
        if (dot(sent, sent) == 0) continue; // this start is sent to zero: nothing to iterate on
        for (1..10_000) |round| {
            const moved = m.move(v);
            const next = unit(moved);
            // Twice in a row the same, or exactly turned round: it has arrived.
            const same = 1 - @abs(dot(next, v)) < 1e-15;
            const stretch = dot(moved, v);
            v = next;
            if (same) return .{ .stretch = stretch, .direction = v, .rounds = round };
        }
    }
    // Nothing settled from any start. Saying so is the point: a stretch returned from here has not been checked
    // against the matrix, and treating it as an eigenvalue is how a wrong number gets believed.
    var v: [size]f64 = @splat(0);
    v[0] = 1;
    return .{ .stretch = dot(m.move(v), v), .direction = v, .rounds = 10_000, .settled = false };
}

/// The matrix without what it does in this direction. Then the second strongest is the strongest.
pub fn without(comptime size: usize, m: Matrix(size, size), pair: Pair(size)) Matrix(size, size) {
    var out = m;
    for (&out.numbers, pair.direction) |*row, a| {
        for (row, pair.direction) |*number, b| number.* -= pair.stretch * a * b;
    }
    return out;
}

pub fn dot(a: anytype, b: @TypeOf(a)) f64 {
    var sum: f64 = 0;
    for (a, b) |x, y| sum += x * y;
    return sum;
}

fn unit(v: anytype) @TypeOf(v) {
    const length = @sqrt(dot(v, v));
    if (length == 0) return v;
    var out = v;
    for (&out) |*number| number.* /= length;
    return out;
}
// #endregion strongest

// #region spread
/// The average of each column.
pub fn middle(comptime size: usize, rows: []const [size]f64) [size]f64 {
    var out: [size]f64 = @splat(0);
    for (rows) |row| for (&out, row) |*sum, number| {
        sum.* += number / @as(f64, @floatFromInt(rows.len));
    };
    return out;
}

/// How the columns differ together: for each two of them, the average of both distances from the middle, multiplied.
pub fn covariance(comptime size: usize, rows: []const [size]f64) Matrix(size, size) {
    const centre = middle(size, rows);
    var out: Matrix(size, size) = .{ .numbers = @splat(@splat(0)) };
    for (rows) |row| for (&out.numbers, row, centre) |*sums, a, ca| {
        for (sums, row, centre) |*sum, b, cb| sum.* += (a - ca) * (b - cb) / @as(f64, @floatFromInt(rows.len));
    };
    return out;
}
// #endregion spread

// #region test
const example: Matrix(2, 2) = .{ .numbers = .{ .{ 2, 1 }, .{ 1, 2 } } };

test "the matrix only stretches its own directions" {
    const first = strongest(2, example);
    const second = strongest(2, without(2, example, first));
    try std.testing.expectApproxEqAbs(3, first.stretch, 1e-9);
    try std.testing.expectApproxEqAbs(1, second.stretch, 1e-9);
    for ([_]Pair(2){ first, second }) |pair| {
        for (example.move(pair.direction), pair.direction) |moved, number| try std.testing.expectApproxEqAbs(pair.stretch * number, moved, 1e-6);
    }
    // They stand at right angles to each other.
    try std.testing.expectApproxEqAbs(0, dot(first.direction, second.direction), 1e-6);
}

test "a start the matrix flattens is not the answer" {
    // The covariance of the rows [1, -2] and [-1, 2]. The first start lies in a direction this sends to zero, so
    // every round after it stayed zero and the answer that came back was a stretch of 0 pointing nowhere.
    const m: Matrix(2, 2) = .{ .numbers = .{ .{ 1, -2 }, .{ -2, 4 } } };
    const pair = strongest(2, m);
    try std.testing.expect(pair.settled);
    try std.testing.expectApproxEqAbs(@as(f64, 5), pair.stretch, 1e-9);
    // And it really is a direction the matrix only stretches.
    const moved = m.move(pair.direction);
    for (moved, pair.direction) |after, before| {
        try std.testing.expectApproxEqAbs(pair.stretch * before, after, 1e-9);
    }
}

test "two stretches of the same size, one each way, still give an answer that holds" {
    // Stretches of 1 and -1: the arrow swings between two directions from the usual start and never settles, so
    // what used to come back after ten thousand rounds was 0.6, which the matrix does not stretch anything by.
    const m: Matrix(2, 2) = .{ .numbers = .{ .{ 1, 0 }, .{ 0, -1 } } };
    const pair = strongest(2, m);
    try std.testing.expect(pair.settled);
    try std.testing.expectApproxEqAbs(@as(f64, 1), @abs(pair.stretch), 1e-12);
    const moved = m.move(pair.direction);
    for (moved, pair.direction) |after, before| {
        try std.testing.expectApproxEqAbs(pair.stretch * before, after, 1e-12);
    }
}

test "all stretches together are the sum of the diagonal" {
    const m: Matrix(4, 4) = .{ .numbers = .{ .{ 4, 1, 0, 2 }, .{ 1, 3, 1, 0 }, .{ 0, 1, 5, 1 }, .{ 2, 0, 1, 6 } } };
    var rest = m;
    var sum: f64 = 0;
    for (0..4) |_| {
        const pair = strongest(4, rest);
        sum += pair.stretch;
        rest = without(4, rest, pair);
    }
    try std.testing.expectApproxEqAbs(4 + 3 + 5 + 6, sum, 1e-6);
}

test "points along a slanted line, far from 0, 0" {
    // Along 2, 1 they differ a lot, and across it only a little.
    var rows: [40][2]f64 = undefined;
    for (&rows, 0..) |*row, i| {
        const along = @as(f64, @floatFromInt(i)) - 19.5;
        const across: f64 = if (i % 2 == 0) 0.1 else -0.1;
        row.* = .{ 100 + 2 * along - across, -300 + along + 2 * across };
    }
    const first = strongest(2, covariance(2, &rows));
    try std.testing.expectApproxEqAbs(0.5, first.direction[1] / first.direction[0], 1e-3);
}

test "no direction shows more of the spread than the strongest" {
    const first = strongest(2, example);
    for (0..180) |degrees| {
        const angle = std.math.degreesToRadians(@as(f64, @floatFromInt(degrees)));
        const v = [_]f64{ @cos(angle), @sin(angle) };
        try std.testing.expect(dot(v, example.move(v)) <= first.stretch + 1e-9);
    }
}
// #endregion test
