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
    // long it is left. So each start is tried in turn.
    //
    // A start that settles has found a direction the matrix only stretches, which is not the same as having found
    // the strongest one: an 8 by 8 matrix holding [[1, -2], [-2, 4]] in two of its rows and four times that in two
    // others settles at 5 from the first axis while 20 is sitting elsewhere in it. So every start is tried, the
    // strongest settled answer is kept, and `least` records the largest stretch any start showed to exist, settled
    // or not. An answer weaker than that is returned with `settled = false`, because the matrix itself has already
    // shown it is not the strongest.
    //
    // The first start is the one this has always used, and a matrix it settles on returns there and then, so a
    // matrix that worked before gives the same answer to the last digit.
    var best: ?Pair(size) = null;
    var least: f64 = 0;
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
            // `v` is one long, so the length of where it lands is a stretch the matrix really manages somewhere.
            // Whatever the strongest is, it is at least this, and that holds even when this start never settles.
            least = @max(least, @sqrt(dot(moved, moved)));
            const next = unit(moved);
            // Twice in a row the same, or exactly turned round: it has arrived.
            const same = 1 - @abs(dot(next, v)) < 1e-15;
            const stretch = dot(moved, v);
            v = next;
            if (same) {
                const found: Pair(size) = .{ .stretch = stretch, .direction = v, .rounds = round };
                if (attempt == 0) return found;
                if (best == null or @abs(stretch) > @abs(best.?.stretch)) best = found;
                break;
            }
        }
    }
    if (best) |found| {
        // A little room for the arithmetic: `least` is measured from the same rounds that produced the answer.
        if (@abs(found.stretch) >= least * (1 - 1e-9)) return found;
        var weaker = found;
        weaker.settled = false; // settled on an eigenpair, but one the matrix has shown is not its strongest
        return weaker;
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

test "a settled answer that is not the strongest is not passed off as one" {
    // Eight by eight, empty but for [[1, -2], [-2, 4]] across two of its rows and four times that across two
    // others. The usual start is sent to zero by the first block, and the first axis then settles at 5 — a real
    // eigenpair, and not this matrix's strongest, which is 20.
    var numbers: [8][8]f64 = @splat(@splat(0));
    numbers[0][0] = 1;
    numbers[0][1] = -2;
    numbers[1][0] = -2;
    numbers[1][1] = 4;
    numbers[3][3] = 4;
    numbers[3][7] = -8;
    numbers[7][3] = -8;
    numbers[7][7] = 16;
    const m: Matrix(8, 8) = .{ .numbers = numbers };
    const pair = strongest(8, m);
    try std.testing.expect(pair.settled);
    try std.testing.expectApproxEqAbs(@as(f64, 20), pair.stretch, 1e-9);
}

test "a matrix whose strongest direction is out of reach says so" {
    // Stretches of 2 and -2 with a 1 beside them. No start here settles on the pair of size 2, and the one that
    // does settle finds the 1. Returning that as the strongest would be wrong, and the matrix has already shown
    // it is wrong: a unit arrow lands 2 away during the rounds that did not settle.
    const m: Matrix(3, 3) = .{ .numbers = .{ .{ 1, 0, 0 }, .{ 0, 0, 2 }, .{ 0, 2, 0 } } };
    const pair = strongest(3, m);
    if (pair.settled) {
        // If a start does reach it, it has to be the strong one.
        try std.testing.expectApproxEqAbs(@as(f64, 2), @abs(pair.stretch), 1e-9);
    } else {
        // And if not, the answer is flagged rather than quietly weaker.
        try std.testing.expect(@abs(pair.stretch) < 2);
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
