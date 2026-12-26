//! Directions that a matrix only stretches, and the ones in which data differs most.

const std = @import("std");
const Matrix = @import("matrix.zig").Matrix;

// #region strongest
/// A direction that a matrix only stretches, and how much: an eigenvector and its eigenvalue.
pub fn Pair(comptime size: usize) type {
    return struct { stretch: f64, direction: [size]f64, rounds: usize };
}

/// The direction that gets stretched most, for a matrix that's its own mirror image (`m[i][j] == m[j][i]`): use it again and
/// again, and make the arrow 1 long each time.
pub fn strongest(comptime size: usize, m: Matrix(size, size)) Pair(size) {
    var v: [size]f64 = undefined;
    for (&v, 1..) |*number, i| number.* = 1 / @as(f64, @floatFromInt(i)); // not in line with any special direction, one hopes
    v = unit(v);
    for (1..10_000) |round| {
        const moved = m.move(v);
        const next = unit(moved);
        // Twice in a row the same, or exactly turned round: it has arrived.
        const same = 1 - @abs(dot(next, v)) < 1e-15;
        const stretch = dot(moved, v);
        v = next;
        if (same) return .{ .stretch = stretch, .direction = v, .rounds = round };
    }
    return .{ .stretch = dot(m.move(v), v), .direction = v, .rounds = 10_000 };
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
