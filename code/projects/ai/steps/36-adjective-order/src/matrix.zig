//! Matrices whose shape is part of their type, and what they do to a space.

const std = @import("std");

// #region matrix
/// So many rows and columns. It takes a list of `columns` numbers to one of `rows` numbers.
pub fn Matrix(comptime rows: usize, comptime columns: usize) type {
    return struct {
        numbers: [rows][columns]f64,

        const Self = @This();

        /// First `b`, and then `a`. The middle must fit: `b` has as many rows as `a` has columns.
        pub fn times(a: Self, comptime wide: usize, b: Matrix(columns, wide)) Matrix(rows, wide) {
            var out: Matrix(rows, wide) = undefined;
            for (&out.numbers, a.numbers) |*row, from| {
                for (row, 0..) |*number, c| {
                    number.* = 0;
                    for (from, b.numbers) |weight, other| number.* += weight * other[c];
                }
            }
            return out;
        }

        /// Where a point goes.
        pub fn move(a: Self, point: [columns]f64) [rows]f64 {
            var out: [rows]f64 = @splat(0);
            for (&out, a.numbers) |*sum, row| {
                for (row, point) |weight, number| sum.* += weight * number;
            }
            return out;
        }
    };
}
// #endregion matrix

// #region square
pub const Square = Matrix(2, 2);

pub const same: Square = .{ .numbers = .{ .{ 1, 0 }, .{ 0, 1 } } };

pub fn turn(degrees: f64) Square {
    const angle = std.math.degreesToRadians(degrees);
    return .{ .numbers = .{ .{ @cos(angle), -@sin(angle) }, .{ @sin(angle), @cos(angle) } } };
}

/// How many times larger every area gets. 0: everything ends on a line, or in a point.
pub fn larger(m: Square) f64 {
    const n = m.numbers;
    return n[0][0] * n[1][1] - n[0][1] * n[1][0];
}

/// The matrix that brings every point back. There's none if the space is flat now.
pub fn back(m: Square) ?Square {
    const area = larger(m);
    if (@abs(area) < 1e-12) return null;
    const n = m.numbers;
    return .{ .numbers = .{ .{ n[1][1] / area, -n[0][1] / area }, .{ -n[1][0] / area, n[0][0] / area } } };
}

/// Part of the way from doing nothing to `m`: 0 is nothing, 1 is all of it.
pub fn part(m: Square, much: f64) Square {
    var out = same;
    for (&out.numbers, m.numbers) |*row, goals| {
        for (row, goals) |*number, goal| number.* += (goal - number.*) * much;
    }
    return out;
}
// #endregion square

// #region camera
/// From space to a flat picture: 3 numbers in, 2 out. The camera goes round by `degrees` and looks down a little.
pub fn camera(degrees: f64) Matrix(2, 3) {
    const round = std.math.degreesToRadians(degrees);
    const down = std.math.degreesToRadians(25.0);
    return .{ .numbers = .{
        .{ @cos(round), 0, @sin(round) },
        .{ @sin(round) * @sin(down), @cos(down), -@cos(round) * @sin(down) },
    } };
}
// #endregion camera

// #region test
fn expectClose(expected: anytype, actual: @TypeOf(expected)) !void {
    for (expected.numbers, actual.numbers) |e, a| {
        for (e, a) |x, y| try std.testing.expectApproxEqAbs(x, y, 1e-12);
    }
}

test "a turn by 30 degrees, three times, is one by 90" {
    try expectClose(turn(90), turn(30).times(2, turn(30)).times(2, turn(30)));
}

test "multiplying first and moving first give the same point" {
    const a: Matrix(3, 2) = .{ .numbers = .{ .{ 1, 3 }, .{ 2, 1 }, .{ 0, 2 } } };
    const b: Matrix(2, 4) = .{ .numbers = .{ .{ 1, 0, -2, 5 }, .{ 0.5, 1, 3, -1 } } };
    const point = [_]f64{ 1, -2, 3, 0.25 };
    const both = a.times(4, b).move(point);
    for (both, a.move(b.move(point))) |x, y| try std.testing.expectApproxEqAbs(x, y, 1e-12);
}

test "there and back" {
    const slant: Square = .{ .numbers = .{ .{ 1, 0.5 }, .{ 0, 2 } } };
    for ([_]Square{ turn(77), slant, turn(20).times(2, slant) }) |m| try expectClose(same, back(m).?.times(2, m));
}

test "flat: two points in one place, and no way back" {
    const flat: Square = .{ .numbers = .{ .{ 1, 2 }, .{ 0.5, 1 } } };
    try std.testing.expectEqual(0, larger(flat));
    try std.testing.expectEqual(flat.move(.{ 2, 0 }), flat.move(.{ 0, 1 }));
    try std.testing.expectEqual(null, back(flat));
}

test "the middle stays, and halfway stays halfway" {
    const m = turn(33).times(2, .{ .numbers = .{ .{ 2, 1 }, .{ 0, 1 } } });
    try std.testing.expectEqual([_]f64{ 0, 0 }, m.move(.{ 0, 0 }));
    const a = m.move(.{ 1, 3 });
    const b = m.move(.{ 5, -1 });
    for (m.move(.{ 3, 1 }), a, b) |middle, x, y| try std.testing.expectApproxEqAbs((x + y) / 2, middle, 1e-12);
}
// #endregion test
