//! A matrix of any size: numbers in rows and columns.

const std = @import("std");

// #region table
/// A matrix with `rows` rows and `columns` columns. The size is a part of the type, so sizes that don't fit are a
/// compile error.
pub fn Table(comptime rows: usize, comptime columns: usize) type {
    return struct {
        const Self = @This();
        /// Row by row: `cells[row][column]`.
        cells: [rows][columns]f32,

        /// One number for each row: that row times `v`, pair by pair, and added up.
        pub fn apply(m: Self, v: [columns]f32) [rows]f32 {
            var out: [rows]f32 = undefined;
            for (m.cells, &out) |row, *sum| {
                sum.* = 0;
                for (row, v) |a, b| sum.* += a * b;
            }
            return out;
        }

        /// Every column of `other` through this matrix. Each answer becomes a column of the new one.
        pub fn times(m: Self, comptime n: usize, other: Table(columns, n)) Table(rows, n) {
            var out: Table(rows, n) = undefined;
            for (0..rows) |r| for (0..n) |c| {
                out.cells[r][c] = 0;
                for (0..columns) |k| out.cells[r][c] += m.cells[r][k] * other.cells[k][c];
            };
            return out;
        }
    };
}
// #endregion table

// #region test
/// Milk, sugar and chocolate for a cup of coffee and a cup of cocoa.
const needs: Table(3, 2) = .{ .cells = .{ .{ 1, 3 }, .{ 2, 1 }, .{ 0, 2 } } };

test "3 coffees and 2 cocoas" {
    try std.testing.expectEqual([3]f32{ 9, 8, 4 }, needs.apply(.{ 3, 2 }));
}

test "one cup of each gives you the columns back" {
    try std.testing.expectEqual([3]f32{ 1, 2, 0 }, needs.apply(.{ 1, 0 }));
    try std.testing.expectEqual([3]f32{ 3, 1, 2 }, needs.apply(.{ 0, 1 }));
}

test "times: each column is an order of its own" {
    const orders: Table(2, 2) = .{ .cells = .{ .{ 3, 1 }, .{ 2, 4 } } };
    const total = needs.times(2, orders);
    try std.testing.expectEqual([3][2]f32{ .{ 9, 13 }, .{ 8, 6 }, .{ 4, 8 } }, total.cells);
    for (0..2) |day| {
        const alone = needs.apply(.{ orders.cells[0][day], orders.cells[1][day] });
        for (0..3) |r| try std.testing.expectEqual(alone[r], total.cells[r][day]);
    }
}

test "ones on the slant change nothing" {
    const same: Table(2, 2) = .{ .cells = .{ .{ 1, 0 }, .{ 0, 1 } } };
    try std.testing.expectEqual(needs.cells, needs.times(2, same).cells);
}
// #endregion test
