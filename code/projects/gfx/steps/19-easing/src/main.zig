//! gfx: the mathematics of drawing and motion. Step 19: easing, or how it feels to go from one place to another.
//! `zig build run` prints the curves; `zig build run -- move` lets five balls race to and fro until you press Ctrl+C.

const std = @import("std");
const Canvas = @import("canvas.zig").Canvas;
const ease = @import("ease.zig");
const Curve = ease.Curve;
const Point = @import("geometry.zig").Point;

pub fn main(init: std.process.Init) !void {
    var buffer: [1024]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len == 2 and std.mem.eql(u8, args[1], "move")) return move(init.io, out);

    // #region print
    try out.writeAll("time             0   0.25    0.5   0.75      1\n");
    for (std.enums.values(Curve)) |curve| {
        try out.print("{t:<13}", .{curve});
        for ([_]f32{ 0, 0.25, 0.5, 0.75, 1 }) |t| try out.print("{d:>5.2}  ", .{curve.at(t)});
        try out.writeAll("\n");
    }

    // Three curves with time across and the way up, and a bent path.
    var pictures: [4]Canvas = @splat(.{});
    const a: Point = .{ .x = -5, .y = -4 };
    const b: Point = .{ .x = 5, .y = -4 };
    for (0..41) |i| {
        const t = @as(f32, @floatFromInt(i)) / 40;
        for (pictures[0..3], [_]Curve{ .gentle_end, .smooth, .overshoot }) |*picture, curve| {
            picture.plot(.{ .x = ease.mix(-5, 5, t), .y = ease.mix(-4, 4, curve.at(t)) }, '*');
        }
        pictures[3].plot(ease.bend(a, .{ .x = -2, .y = 12 }, b, t), 'o');
    }
    try out.print("\n{s:<25}{s:<25}{s:<25}{s}\n", .{ "gentle_end", "smooth", "overshoot", "a bent path" });
    for (0..Canvas.height) |row| {
        for (pictures) |p| try out.print("{s}  ", .{p.cells[row]});
        try out.writeAll("\n");
    }
    // #endregion print
}

// #region move
/// Five balls, one for each curve. They start and arrive together, until you press Ctrl+C.
fn move(io: std.Io, out: *std.Io.Writer) !void {
    const curves = comptime std.enums.values(Curve);
    const track = 40;
    while (true) for ([_]bool{ true, false }) |there| for (0..60) |frame| {
        // They run for 45 frames, and then they rest for 15.
        const t = @min(@as(f32, @floatFromInt(frame)) / 45, 1);
        for (curves) |curve| {
            const from: f32 = if (there) 0 else track;
            const at = ease.mix(from, track - from, curve.at(t));
            var line: [track + 9]u8 = @splat(' ');
            line[4] = '|';
            line[4 + track] = '|';
            line[@intFromFloat(@round(at) + 4)] = 'O';
            try out.print("{t:<13}{s}\n", .{ curve, line });
        }
        try out.flush();
        try io.sleep(.fromMilliseconds(33), .awake);
        try out.print("\x1b[{d}A\x1b[J", .{curves.len});
    };
}
// #endregion move

test {
    _ = @import("angle.zig");
    _ = @import("ball.zig");
    _ = @import("canvas.zig");
    _ = @import("circle.zig");
    _ = @import("cube.zig");
    _ = @import("direction.zig");
    _ = ease;
    _ = @import("geometry.zig");
    _ = @import("hit.zig");
    _ = @import("matrix.zig");
    _ = @import("motion.zig");
    _ = @import("orbit.zig");
    _ = @import("part.zig");
    _ = @import("place.zig");
    _ = @import("quaternion.zig");
    _ = @import("table.zig");
    _ = @import("triangle.zig");
    _ = @import("turn.zig");
    _ = @import("vector.zig");
    _ = @import("wave.zig");
}
