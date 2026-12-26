//! gfx: the mathematics of drawing and motion. Step 16: turning in space.
//! `zig build run` shows how three angles lock up, and a turn at its start, halfway and end; `zig build run -- move`
//! turns a brick from one position to the next until you press Ctrl+C.

const std = @import("std");
const Canvas = @import("canvas.zig").Canvas;
const cube = @import("cube.zig");
const quaternion = @import("quaternion.zig");
const Arrow3 = @import("ball.zig").Arrow3;
const Quaternion = quaternion.Quaternion;

pub fn main(init: std.process.Init) !void {
    var buffer: [1024]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len == 2 and std.mem.eql(u8, args[1], "move")) return move(init.io, out);

    // #region print
    try out.writeAll("yaw pitch roll   where the right wing points\n");
    for ([_][3]f32{ .{ 30, 0, 0 }, .{ 0, 0, -30 }, .{ 30, 90, 0 }, .{ 0, 90, -30 } }) |a| {
        const wing = quaternion.fromAngles(a[0], a[1], a[2]).apply(quaternion.right);
        try out.print("{d:>3} {d:>5} {d:>4}   {d:>5.2} {d:>5.2} {d:>5.2}\n", .{ a[0], a[1], a[2], wing[0], wing[1], wing[2] });
    }

    const from = stops[0];
    const to = stops[1];
    const pictures = [_]Canvas{ brick(from), brick(quaternion.between(from, to, 0.5)), brick(to) };
    try out.print("\n{s:<25}{s:<25}{s}\n", .{ "start", "halfway", "end" });
    for (0..Canvas.height) |row| {
        for (pictures) |p| try out.print("{s}  ", .{p.cells[row]});
        try out.writeAll("\n");
    }
    // #endregion print
}

// #region brick
/// The positions the brick turns to, one after the other.
const stops = [_]Quaternion{
    quaternion.fromAngles(20, 15, 0),
    quaternion.fromAngles(-35, 40, 90),
    quaternion.fromAngles(60, -30, 40),
    quaternion.fromAngles(180, 30, -45),
};

fn brick(q: Quaternion) Canvas {
    var corners: [8]Arrow3 = undefined;
    for (&corners, 0..) |*p, i| p.* = q.apply(.{
        if (i & 1 != 0) 4 else -4,
        if (i & 2 != 0) 2 else -2,
        if (i & 4 != 0) 0.8 else -0.8,
    });
    return cube.box(corners);
}
// #endregion brick

// #region move
/// Turns the brick from stop to stop and back to the first, until you press Ctrl+C.
fn move(io: std.Io, out: *std.Io.Writer) !void {
    while (true) for (stops, 0..) |from, i| {
        const to = stops[(i + 1) % stops.len];
        for (0..45) |frame| {
            // Starts and stops gently: half a cosine wave from 0 to 1.
            const t = (1 - @cos(std.math.pi * @as(f32, @floatFromInt(frame)) / 45)) / 2;
            try brick(quaternion.between(from, to, t)).write(out);
            try out.flush();
            try io.sleep(.fromMilliseconds(33), .awake);
            try out.print("\x1b[{d}A\x1b[J", .{Canvas.height});
        }
    };
}
// #endregion move

test {
    _ = @import("angle.zig");
    _ = @import("ball.zig");
    _ = @import("canvas.zig");
    _ = @import("circle.zig");
    _ = cube;
    _ = @import("direction.zig");
    _ = @import("geometry.zig");
    _ = @import("hit.zig");
    _ = @import("matrix.zig");
    _ = @import("part.zig");
    _ = @import("place.zig");
    _ = quaternion;
    _ = @import("table.zig");
    _ = @import("triangle.zig");
    _ = @import("turn.zig");
    _ = @import("vector.zig");
    _ = @import("wave.zig");
}
