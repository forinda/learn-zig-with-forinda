//! gfx: the mathematics of drawing and motion. Step 13: scaling, turning, mirroring and slanting with one function.
//! `zig build run` prints an F six ways; `zig build run -- move` flips it like a card until you press Ctrl+C.

const std = @import("std");
const angle = @import("angle.zig");
const Canvas = @import("canvas.zig").Canvas;
const cube = @import("cube.zig");
const matrix = @import("matrix.zig");
const Matrix = matrix.Matrix;
const Point = @import("geometry.zig").Point;

pub fn main(init: std.process.Init) !void {
    var buffer: [1024]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len == 2 and std.mem.eql(u8, args[1], "move")) return move(init.io, out);

    // #region six
    const quarter = matrix.rotation(angle.radians(90));
    const wide = matrix.scale(1.8, 0.8);
    try sideBySide(out, .{ "as drawn", "scaled", "mirrored" }, .{ matrix.same, wide, matrix.scale(-1, 1) });
    try sideBySide(out, .{ "slanted", "scaled, turned", "turned, scaled" }, .{ matrix.slant(0.5), quarter.after(wide), wide.after(quarter) });
    // #endregion six
}

// #region letter
/// An F, as three upright bars: left, bottom, right, top.
const bars = [_][4]f32{ .{ -1.5, -2.5, -0.5, 2.5 }, .{ -0.5, 1.5, 2, 2.5 }, .{ -0.5, -0.5, 1, 0.5 } };

fn letter(m: Matrix) Canvas {
    var canvas: Canvas = .{};
    for (bars) |bar| {
        const a = place(m, bar[0], bar[1]);
        const b = place(m, bar[2], bar[1]);
        const c = place(m, bar[2], bar[3]);
        const d = place(m, bar[0], bar[3]);
        cube.fill(&canvas, .{ .a = a, .b = b, .c = c }, '#');
        cube.fill(&canvas, .{ .a = a, .b = c, .c = d }, '#');
    }
    return canvas;
}

/// Where the matrix puts this corner.
fn place(m: Matrix, x: f32, y: f32) Point {
    const a = m.apply(.{ .x = x, .y = y });
    return .{ .x = a.x, .y = a.y };
}
// #endregion letter

fn sideBySide(out: *std.Io.Writer, names: [3][]const u8, matrices: [3]Matrix) !void {
    for (names) |name| try out.print("{s:<25}", .{name});
    try out.writeAll("\n");
    var pictures: [3]Canvas = undefined;
    for (matrices, &pictures) |m, *p| p.* = letter(m);
    for (0..Canvas.height) |row| {
        for (pictures) |p| try out.print("{s}  ", .{p.cells[row]});
        try out.writeAll("\n");
    }
}

// #region move
/// Flips the F like a card while it slowly turns, until you press Ctrl+C.
fn move(io: std.Io, out: *std.Io.Writer) !void {
    while (true) for (0..180) |frame| {
        const a = angle.radians(@floatFromInt(frame * 2));
        // Seen from the front, a card that flips only gets narrower, and then wider again the other way round.
        const flip = matrix.scale(@cos(2 * a), 1);
        try letter(matrix.rotation(a).after(flip)).write(out);
        try out.flush();
        try io.sleep(.fromMilliseconds(33), .awake);
        try out.print("\x1b[{d}A\x1b[J", .{Canvas.height});
    };
}
// #endregion move

test {
    _ = angle;
    _ = @import("ball.zig");
    _ = @import("canvas.zig");
    _ = @import("circle.zig");
    _ = cube;
    _ = @import("direction.zig");
    _ = @import("geometry.zig");
    _ = @import("hit.zig");
    _ = matrix;
    _ = @import("table.zig");
    _ = @import("triangle.zig");
    _ = @import("turn.zig");
    _ = @import("vector.zig");
    _ = @import("wave.zig");
}
