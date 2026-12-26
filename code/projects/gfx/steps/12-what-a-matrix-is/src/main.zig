//! gfx: the mathematics of drawing and motion. Step 12: what a matrix is, in a café.
//! `zig build run` prints the numbers; `zig build run -- move` multiplies two matrices, one number at a time, until you
//! press Ctrl+C.

const std = @import("std");
const Table = @import("table.zig").Table;

// #region cafe
const ingredients = [_][]const u8{ "milk", "sugar", "chocolate" };
/// A row for each ingredient. The columns are one coffee and one cocoa.
const needs: Table(3, 2) = .{ .cells = .{
    .{ 1, 3 },
    .{ 2, 1 },
    .{ 0, 2 },
} };
/// The rows are coffees and cocoas. The columns are Monday and Tuesday.
const orders: Table(2, 2) = .{ .cells = .{
    .{ 3, 1 },
    .{ 2, 4 },
} };
/// What one spoon of milk, sugar and chocolate costs: a matrix with a single row.
const prices: Table(1, 3) = .{ .cells = .{.{ 2, 1, 3 }} };
// #endregion cafe

pub fn main(init: std.process.Init) !void {
    var buffer: [1024]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len == 2 and std.mem.eql(u8, args[1], "move")) return move(init.io, out);

    // #region print
    try out.writeAll("3 coffees and 2 cocoas need\n");
    for (ingredients, needs.apply(.{ 3, 2 })) |name, spoons| try out.print("{s:>10} {d}\n", .{ name, spoons });

    const total = needs.times(2, orders);
    try out.writeAll("\n           Mon Tue\n");
    for (ingredients, total.cells) |name, row| try out.print("{s:>10} {d:>3} {d:>3}\n", .{ name, row[0], row[1] });

    const cost = prices.times(2, total);
    try out.print("{s:>10} {d:>3} {d:>3}\n", .{ "cost", cost.cells[0][0], cost.cells[0][1] });
    // #endregion print
}

// #region move
/// Works out `needs × orders` one number at a time, with the row and the column that meet lit up.
fn move(io: std.Io, out: *std.Io.Writer) !void {
    const total = needs.times(2, orders);
    while (true) for (0..6) |step| {
        const r = step / 2;
        const c = step % 2;
        for (0..3) |row| {
            for (0..2) |k| try cell(out, needs.cells[row][k], row == r);
            try out.writeAll(if (row == 1) "  x " else "    ");
            for (0..2) |k| if (row < 2) try cell(out, orders.cells[row][k], k == c) else try out.writeAll("   ");
            try out.writeAll(if (row == 1) "  = " else "    ");
            for (0..2) |k| if (row * 2 + k <= step) try cell(out, total.cells[row][k], row == r and k == c) else try out.writeAll("  .");
            try out.writeAll("\n");
        }
        const a = needs.cells[r];
        try out.print("\n{d} x {d} + {d} x {d} = {d}\n", .{ a[0], orders.cells[0][c], a[1], orders.cells[1][c], total.cells[r][c] });
        try out.flush();
        try io.sleep(.fromMilliseconds(1500), .awake);
        try out.writeAll("\x1b[5A\x1b[J");
    };
}

/// A number, three columns wide, in reverse colours if it's lit.
fn cell(out: *std.Io.Writer, value: f32, is_lit: bool) !void {
    if (is_lit) try out.print("\x1b[7m{d:>3}\x1b[0m", .{value}) else try out.print("{d:>3}", .{value});
}
// #endregion move

test {
    _ = @import("angle.zig");
    _ = @import("ball.zig");
    _ = @import("canvas.zig");
    _ = @import("circle.zig");
    _ = @import("cube.zig");
    _ = @import("direction.zig");
    _ = @import("geometry.zig");
    _ = @import("hit.zig");
    _ = @import("table.zig");
    _ = @import("triangle.zig");
    _ = @import("turn.zig");
    _ = @import("vector.zig");
    _ = @import("wave.zig");
}
