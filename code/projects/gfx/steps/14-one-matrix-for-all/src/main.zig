//! gfx: the mathematics of drawing and motion. Step 14: moving fits into the matrix too, and so does a camera.
//! `zig build run` prints an F six ways; `zig build run -- move` spins one that travels in a circle while the camera
//! zooms, until you press Ctrl+C.

const std = @import("std");
const angle = @import("angle.zig");
const Canvas = @import("canvas.zig").Canvas;
const cube = @import("cube.zig");
const matrix = @import("matrix.zig");
const place = @import("place.zig");
const Place = place.Place;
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
    const middle: Point = .{ .x = 3, .y = 1 };
    const there = place.chain(&.{ place.from(matrix.scale(0.7, 0.7)), place.move(middle.x, middle.y) });
    try sideBySide(out, .{ "in its place", "turned", "turned round its middle" }, .{
        there,
        place.chain(&.{ there, place.from(quarter) }),
        place.chain(&.{ there, place.around(middle, quarter) }),
    });

    const tilt = place.from(matrix.rotation(angle.radians(-30)));
    try sideBySide(out, .{ "camera on it", "camera to its left", "camera tilted" }, .{
        place.chain(&.{ there, place.camera(middle, 1.6) }),
        place.chain(&.{ there, place.camera(.{ .x = 1, .y = 1 }, 1.6) }),
        place.chain(&.{ there, place.camera(middle, 1.6), tilt }),
    });
    // #endregion six
}

// #region letter
/// An F, as three upright bars: left, bottom, right, top.
const bars = [_][4]f32{ .{ -1.5, -2.5, -0.5, 2.5 }, .{ -0.5, 1.5, 2, 2.5 }, .{ -0.5, -0.5, 1, 0.5 } };

fn letter(at: Place) Canvas {
    var canvas: Canvas = .{};
    for (bars) |bar| {
        const a = place.put(at, .{ .x = bar[0], .y = bar[1] });
        const b = place.put(at, .{ .x = bar[2], .y = bar[1] });
        const c = place.put(at, .{ .x = bar[2], .y = bar[3] });
        const d = place.put(at, .{ .x = bar[0], .y = bar[3] });
        cube.fill(&canvas, .{ .a = a, .b = b, .c = c }, '#');
        cube.fill(&canvas, .{ .a = a, .b = c, .c = d }, '#');
    }
    return canvas;
}
// #endregion letter

fn sideBySide(out: *std.Io.Writer, names: [3][]const u8, places: [3]Place) !void {
    for (names) |name| try out.print("{s:<25}", .{name});
    try out.writeAll("\n");
    var pictures: [3]Canvas = undefined;
    for (places, &pictures) |at, *p| p.* = letter(at);
    for (0..Canvas.height) |row| {
        for (pictures) |p| try out.print("{s}  ", .{p.cells[row]});
        try out.writeAll("\n");
    }
}

// #region move
/// An F that spins while it travels in a circle, seen by a camera that zooms in and out, until you press Ctrl+C.
fn move(io: std.Io, out: *std.Io.Writer) !void {
    while (true) for (0..180) |frame| {
        const a = angle.radians(@floatFromInt(frame * 2));
        const zoom = 1 + 0.25 * @cos(a);
        const at = place.chain(&.{
            place.from(matrix.scale(0.8, 0.8)),
            place.from(matrix.rotation(-3 * a)), // spins round its own middle
            place.move(2.8, 0),
            place.from(matrix.rotation(a)), // travels round the middle of the world
            place.camera(.{ .x = 0, .y = 0 }, zoom),
        });
        try letter(at).write(out);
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
    _ = place;
    _ = @import("table.zig");
    _ = @import("triangle.zig");
    _ = @import("turn.zig");
    _ = @import("vector.zig");
    _ = @import("wave.zig");
}
