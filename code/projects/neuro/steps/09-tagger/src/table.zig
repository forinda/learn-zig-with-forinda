//! A table with named columns, and the operations pandas is used for most: read CSV, look, keep some rows, sort, and
//! summarise by group.

const std = @import("std");
const Allocator = std.mem.Allocator;

pub const Error = error{ NoSuchColumn, WrongType, UnevenRow, Empty };

// #region table
/// One column's values, all of one type.
pub const Column = union(enum) {
    numbers: []f64,
    text: [][]const u8,
};

pub const Table = struct {
    names: []const []const u8,
    columns: []Column, // one for each name, all `rows` long
    rows: usize,
    // #endregion table

    // #region parse
    /// Reads CSV with a header line. A column whose every value is a number becomes numbers, any other stays text.
    /// The text is not copied: `csv` must live as long as the table. Values can't hold commas or quotes.
    pub fn parse(arena: Allocator, csv: []const u8) !Table {
        var lines = std.mem.tokenizeAny(u8, csv, "\r\n");
        var names: std.ArrayList([]const u8) = .empty;
        var header = std.mem.splitScalar(u8, lines.next() orelse return error.Empty, ',');
        while (header.next()) |name| try names.append(arena, name);

        const cells = try arena.alloc(std.ArrayList([]const u8), names.items.len);
        @memset(cells, .empty);
        var rows: usize = 0;
        while (lines.next()) |line| : (rows += 1) {
            var values = std.mem.splitScalar(u8, line, ',');
            for (cells) |*cell| try cell.append(arena, values.next() orelse return error.UnevenRow);
            if (values.next() != null) return error.UnevenRow;
        }
        const columns = try arena.alloc(Column, cells.len);
        for (columns, cells) |*column, cell| column.* = try infer(arena, cell.items);
        return .{ .names = names.items, .columns = columns, .rows = rows };
    }

    fn infer(arena: Allocator, cells: [][]const u8) !Column {
        const parsed = try arena.alloc(f64, cells.len);
        for (parsed, cells) |*v, cell| v.* = std.fmt.parseFloat(f64, cell) catch return .{ .text = cells };
        return .{ .numbers = parsed };
    }
    // #endregion parse

    // #region column
    pub fn numbers(t: Table, name: []const u8) Error![]f64 {
        return switch (try t.find(name)) {
            .numbers => |values| values,
            .text => error.WrongType,
        };
    }

    pub fn text(t: Table, name: []const u8) Error![][]const u8 {
        return switch (try t.find(name)) {
            .text => |values| values,
            .numbers => error.WrongType,
        };
    }

    fn find(t: Table, name: []const u8) Error!Column {
        for (t.names, t.columns) |n, c| if (std.mem.eql(u8, n, name)) return c;
        return error.NoSuchColumn;
    }
    // #endregion column

    // #region take
    /// The rows with these numbers, in this order. Keeping some rows and sorting are both this.
    pub fn take(t: Table, arena: Allocator, order: []const usize) !Table {
        const columns = try arena.alloc(Column, t.columns.len);
        for (columns, t.columns) |*new, old| new.* = switch (old) {
            .numbers => |values| .{ .numbers = try pick(f64, arena, values, order) },
            .text => |values| .{ .text = try pick([]const u8, arena, values, order) },
        };
        return .{ .names = t.names, .columns = columns, .rows = order.len };
    }

    fn pick(comptime T: type, arena: Allocator, values: []const T, order: []const usize) ![]T {
        const out = try arena.alloc(T, order.len);
        for (out, order) |*v, i| v.* = values[i];
        return out;
    }
    // #endregion take

    // #region format
    /// How `{f}` prints a table: a header, then a line for each row.
    pub fn format(t: Table, w: *std.Io.Writer) !void {
        for (t.names) |name| try w.print("{s:<12}", .{name});
        try w.writeAll("\n");
        for (0..t.rows) |r| {
            for (t.columns) |c| switch (c) {
                .numbers => |values| try w.print("{d:<12.1}", .{values[r]}),
                .text => |values| try w.print("{s:<12}", .{values[r]}),
            };
            try w.writeAll("\n");
        }
    }
    // #endregion format
};

// #region where
/// The numbers of the rows whose value compares to `limit` as asked, for `take`.
pub fn where(arena: Allocator, values: []const f64, comptime op: std.math.CompareOperator, limit: f64) ![]usize {
    var keep: std.ArrayList(usize) = .empty;
    for (values, 0..) |v, i| if (std.math.compare(v, op, limit)) try keep.append(arena, i);
    return keep.items;
}

/// The row numbers in the order that puts `values` from largest to smallest; equal ones stay as they were.
pub fn descending(arena: Allocator, values: []const f64) ![]usize {
    const order = try arena.alloc(usize, values.len);
    for (order, 0..) |*o, i| o.* = i;
    std.mem.sort(usize, order, values, struct {
        fn before(v: []const f64, a: usize, b: usize) bool {
            return v[a] > v[b];
        }
    }.before);
    return order;
}
// #endregion where

// #region summary
pub const Summary = struct { count: usize, mean: f64, spread: f64, min: f64, median: f64, max: f64 };

/// What a column of numbers is like. `spread` is the standard deviation, dividing by n - 1 as pandas does.
pub fn summary(arena: Allocator, values: []const f64) !Summary {
    if (values.len == 0) return error.Empty;
    const sorted = try arena.dupe(f64, values);
    std.mem.sort(f64, sorted, {}, std.sort.asc(f64));
    const n: f64 = @floatFromInt(values.len);
    var total: f64 = 0;
    for (values) |v| total += v;
    const mean = total / n;
    var squares: f64 = 0;
    for (values) |v| squares += (v - mean) * (v - mean);
    const middle = values.len / 2;
    return .{
        .count = values.len,
        .mean = mean,
        .spread = if (n > 1) @sqrt(squares / (n - 1)) else 0,
        .min = sorted[0],
        .median = if (values.len % 2 == 1) sorted[middle] else (sorted[middle - 1] + sorted[middle]) / 2,
        .max = sorted[values.len - 1],
    };
}
// #endregion summary

// #region group
pub const Group = struct {
    count: usize = 0,
    total: f64 = 0,

    pub fn mean(g: Group) f64 {
        return g.total / @as(f64, @floatFromInt(g.count));
    }
};

/// Splits the rows by `keys` and adds up `values` within each group. Groups come in the order they first appear.
pub fn groupBy(arena: Allocator, keys: []const []const u8, values: []const f64) !std.array_hash_map.String(Group) {
    var groups: std.array_hash_map.String(Group) = .empty;
    for (keys, values) |key, value| {
        const entry = try groups.getOrPutValue(arena, key, .{});
        entry.value_ptr.count += 1;
        entry.value_ptr.total += value;
    }
    return groups;
}
// #endregion group

// #region test
const sample = "name,team,watts\nA,x,300\nB,y,200\nC,x,100\n";

test "types come from the values" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const t: Table = try .parse(arena.allocator(), sample);
    try std.testing.expectEqual(3, t.rows);
    try std.testing.expectEqualSlices(f64, &.{ 300, 200, 100 }, try t.numbers("watts"));
    try std.testing.expectError(error.WrongType, t.numbers("team"));
    try std.testing.expectError(error.NoSuchColumn, t.text("age"));
    try std.testing.expectError(error.UnevenRow, Table.parse(arena.allocator(), "a,b\n1\n"));
    try std.testing.expectError(error.UnevenRow, Table.parse(arena.allocator(), "a,b\n1,2,3\n"));
}

test "keep, sort and group" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const t: Table = try .parse(a, sample);
    const watts = try t.numbers("watts");
    const weak = try t.take(a, try where(a, watts, .lt, 250));
    try std.testing.expectEqualStrings("B", (try weak.text("name"))[0]);
    try std.testing.expectEqualSlices(usize, &.{ 1, 0 }, try descending(a, &.{ 5, 9 }));
    const groups = try groupBy(a, try t.text("team"), watts);
    try std.testing.expectEqual(200, groups.get("x").?.mean());
    try std.testing.expectEqual(1, groups.get("y").?.count);
}

test "a summary by hand" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const s = try summary(arena.allocator(), &.{ 4, 1, 3, 2 });
    try std.testing.expectEqual(2.5, s.mean);
    try std.testing.expectEqual(2.5, s.median);
    try std.testing.expectApproxEqAbs(1.291, s.spread, 0.001); // the square root of 5/3
}
// #endregion test
