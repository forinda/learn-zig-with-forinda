//! A matrix, with the operations NumPy is used for most: element by element, along an axis, and multiplied.

const std = @import("std");
const Allocator = std.mem.Allocator;

pub const Error = error{ShapeMismatch};

// #region matrix
pub const Matrix = struct {
    rows: usize,
    cols: usize,
    data: []f32, // row after row, in one slice

    /// A matrix of zeros. Its memory lives as long as the arena's.
    pub fn init(arena: Allocator, rows: usize, cols: usize) !Matrix {
        const data = try arena.alloc(f32, rows * cols);
        @memset(data, 0);
        return .{ .rows = rows, .cols = cols, .data = data };
    }

    /// Row `r`, as a slice of the matrix itself: writing to it changes the matrix.
    pub fn row(m: Matrix, r: usize) []f32 {
        return m.data[r * m.cols ..][0..m.cols];
    }

    pub fn at(m: Matrix, r: usize, c: usize) f32 {
        return m.row(r)[c];
    }
    // #endregion matrix

    /// A matrix with these numbers, row after row.
    pub fn from(arena: Allocator, rows: usize, cols: usize, values: []const f32) !Matrix {
        if (values.len != rows * cols) return error.ShapeMismatch;
        return .{ .rows = rows, .cols = cols, .data = try arena.dupe(f32, values) };
    }

    // #region transpose
    /// Rows become columns.
    pub fn transpose(m: Matrix, arena: Allocator) !Matrix {
        const t: Matrix = try .init(arena, m.cols, m.rows);
        for (0..m.rows) |r| for (m.row(r), 0..) |v, c| {
            t.row(c)[r] = v;
        };
        return t;
    }
    // #endregion transpose

    // #region format
    /// How `{f}` prints a matrix.
    pub fn format(m: Matrix, w: *std.Io.Writer) !void {
        for (0..m.rows) |r| {
            for (m.row(r)) |v| try w.print("{d:>8.2}", .{v});
            try w.writeAll("\n");
        }
    }
    // #endregion format
};

// #region zip
/// `op` on each pair of numbers, as `a + b` in NumPy. A side with one row or one column is repeated to fit the other
/// (broadcasting).
pub fn zip(arena: Allocator, a: Matrix, b: Matrix, comptime op: fn (f32, f32) f32) !Matrix {
    const out: Matrix = try .init(arena, try fit(a.rows, b.rows), try fit(a.cols, b.cols));
    for (0..out.rows) |r| for (out.row(r), 0..) |*v, c| {
        const x = a.at(if (a.rows == 1) 0 else r, if (a.cols == 1) 0 else c);
        const y = b.at(if (b.rows == 1) 0 else r, if (b.cols == 1) 0 else c);
        v.* = op(x, y);
    };
    return out;
}

/// The size two sizes give together: the same, or whichever isn't 1.
fn fit(a: usize, b: usize) Error!usize {
    if (a == b or b == 1) return a;
    return if (a == 1) b else error.ShapeMismatch;
}
// #endregion zip

pub fn add(x: f32, y: f32) f32 {
    return x + y;
}
pub fn sub(x: f32, y: f32) f32 {
    return x - y;
}
pub fn div(x: f32, y: f32) f32 {
    return x / y;
}

// #region mean
pub const Axis = enum { down, across };

/// The mean of each column (`down`, NumPy's axis=0) or of each row (`across`, axis=1).
pub fn mean(arena: Allocator, m: Matrix, axis: Axis) !Matrix {
    const out: Matrix = switch (axis) {
        .down => try .init(arena, 1, m.cols),
        .across => try .init(arena, m.rows, 1),
    };
    const n: f32 = @floatFromInt(if (axis == .down) m.rows else m.cols);
    for (0..m.rows) |r| for (m.row(r), 0..) |v, c| {
        out.data[if (axis == .down) c else r] += v / n;
    };
    return out;
}
// #endregion mean

// #region argmax
/// Where the largest number is.
pub fn argMax(values: []const f32) usize {
    var best: usize = 0;
    for (values, 0..) |v, i| {
        if (v > values[best]) best = i;
    }
    return best;
}
// #endregion argmax

// #region mul
/// `a` × `b`: each number of the answer is the dot product of a row of `a` and a column of `b`.
pub fn mul(arena: Allocator, a: Matrix, b: Matrix) !Matrix {
    if (a.cols != b.rows) return error.ShapeMismatch;
    const out: Matrix = try .init(arena, a.rows, b.cols);
    for (0..a.rows) |r| {
        for (a.row(r), 0..) |x, k| {
            for (out.row(r), b.row(k)) |*sum, y| sum.* += x * y; // along rows only: memory in order
        }
    }
    return out;
}
// #endregion mul

// #region mul-by-definition
/// The same, written the way the definition reads: one dot product at a time, down `b`'s columns.
pub fn mulByDefinition(arena: Allocator, a: Matrix, b: Matrix) !Matrix {
    if (a.cols != b.rows) return error.ShapeMismatch;
    const out: Matrix = try .init(arena, a.rows, b.cols);
    for (0..a.rows) |r| for (0..b.cols) |c| {
        var sum: f32 = 0;
        for (0..a.cols) |k| sum += a.at(r, k) * b.at(k, c); // jumps a whole row of b each time
        out.row(r)[c] = sum;
    };
    return out;
}
// #endregion mul-by-definition

// #region test
test "a row is a view into the matrix" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const m: Matrix = try .init(arena.allocator(), 2, 3);
    m.row(1)[2] = 7;
    try std.testing.expectEqualSlices(f32, &.{ 0, 0, 0, 0, 0, 7 }, m.data);
}

test "broadcasting repeats one row or one column" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const m: Matrix = try .from(a, 2, 3, &.{ 1, 2, 3, 4, 5, 6 });
    const row: Matrix = try .from(a, 1, 3, &.{ 10, 20, 30 });
    const col: Matrix = try .from(a, 2, 1, &.{ 100, 200 });
    try std.testing.expectEqualSlices(f32, &.{ 11, 22, 33, 14, 25, 36 }, (try zip(a, m, row, add)).data);
    try std.testing.expectEqualSlices(f32, &.{ 101, 102, 103, 204, 205, 206 }, (try zip(a, m, col, add)).data);
    const two: Matrix = try .from(a, 1, 2, &.{ 1, 2 });
    try std.testing.expectError(error.ShapeMismatch, zip(a, m, two, add));
}

test "both ways of multiplying agree, and shapes are checked" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const x: Matrix = try .from(a, 1, 2, &.{ 1, 2 });
    const w: Matrix = try .from(a, 2, 3, &.{ 0.5, 1, 0, -1, 0, 2 });
    try std.testing.expectEqualSlices(f32, &.{ -1.5, 1, 4 }, (try mul(a, x, w)).data);
    try std.testing.expectEqualSlices(f32, &.{ -1.5, 1, 4 }, (try mulByDefinition(a, x, w)).data);
    try std.testing.expectError(error.ShapeMismatch, mul(a, w, x));
}

test "means, transpose and argMax" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const m: Matrix = try .from(a, 2, 3, &.{ 1, 2, 3, 5, 6, 7 });
    try std.testing.expectEqualSlices(f32, &.{ 3, 4, 5 }, (try mean(a, m, .down)).data);
    try std.testing.expectEqualSlices(f32, &.{ 2, 6 }, (try mean(a, m, .across)).data);
    try std.testing.expectEqualSlices(f32, &.{ 1, 5, 2, 6, 3, 7 }, (try m.transpose(a)).data);
    try std.testing.expectEqual(2, argMax(m.row(1)));
}
// #endregion test
