//! gfx: the mathematics of drawing and motion. Step 11: did it hit?
//! `zig build run` prints the numbers and rays that hit a ball; `zig build run -- move` lets a ball bounce until you
//! press Ctrl+C.

const std = @import("std");
const Canvas = @import("canvas.zig").Canvas;
const geometry = @import("geometry.zig");
const hit = @import("hit.zig");
const vector = @import("vector.zig");
const Arrow = vector.Arrow;
const Point = geometry.Point;

pub fn main(init: std.process.Init) !void {
    var buffer: [1024]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len == 2 and std.mem.eql(u8, args[1], "move")) return move(init.io, out);

    // #region bullet
    // A bullet flies 8 to the right in each frame. The target is 1 wide, and it's 5 away.
    const target: hit.Circle = .{ .at = .{ .x = 5, .y = 0 }, .radius = 0.5 };
    const flight: Arrow = .{ .x = 8, .y = 0 };
    var bullet: Point = .{ .x = 0, .y = 0 };
    for (0..3) |frame| {
        const touches = geometry.within(bullet, target.at, target.radius);
        const step = flight.length();
        const far = hit.ray(bullet, flight.unit().?, target);
        const on_the_way = if (far) |f| f <= step else false;
        try out.print("frame {d}: bullet at {d:>2}, touches: {}, on the way: {}\n", .{ frame, bullet.x, touches, on_the_way });
        bullet = vector.moved(bullet, flight);
    }
    // #endregion bullet

    // #region rays
    const ball: hit.Circle = .{ .at = .{ .x = 1, .y = 0 }, .radius = 3 };
    var canvas: Canvas = .{};
    for (0..Canvas.height) |row| {
        const from: Point = .{ .x = -5.5, .y = 5 - @as(f32, @floatFromInt(row)) };
        const far = hit.ray(from, .{ .x = 1, .y = 0 }, ball);
        var x: f32 = 0;
        while (x < (far orelse 11.5)) : (x += 0.5) canvas.plot(.{ .x = from.x + x, .y = from.y }, '-');
        if (far) |f| canvas.plot(.{ .x = from.x + f, .y = from.y }, '#');
    }
    try out.writeAll("\n");
    try canvas.write(out);
    // #endregion rays
}

// #region move
const pillar: hit.Box = .{ .low = .{ .x = -1, .y = -1 }, .high = .{ .x = 2, .y = 1 } };
const walls = [_]struct { at: Point, out: Arrow }{
    .{ .at = .{ .x = -5.5, .y = 0 }, .out = .{ .x = 1, .y = 0 } },
    .{ .at = .{ .x = 5.5, .y = 0 }, .out = .{ .x = -1, .y = 0 } },
    .{ .at = .{ .x = 0, .y = -5.5 }, .out = .{ .x = 0, .y = 1 } },
    .{ .at = .{ .x = 0, .y = 5.5 }, .out = .{ .x = 0, .y = -1 } },
};

/// Lets a ball bounce round a pillar, until you press Ctrl+C.
fn move(io: std.Io, out: *std.Io.Writer) !void {
    var ball: hit.Circle = .{ .at = .{ .x = -4, .y = -3 }, .radius = 0.5 };
    var speed: Arrow = .{ .x = 5, .y = 3.5 };
    while (true) {
        var canvas: Canvas = .{};
        var x = pillar.low.x;
        while (x <= pillar.high.x) : (x += 0.5) {
            var y = pillar.low.y;
            while (y <= pillar.high.y) : (y += 1) canvas.plot(.{ .x = x, .y = y }, '#');
        }
        canvas.plot(ball.at, 'O');
        try canvas.write(out);
        try out.flush();
        try io.sleep(.fromMilliseconds(33), .awake);
        try out.print("\x1b[{d}A\x1b[J", .{Canvas.height});

        ball.at = vector.moved(ball.at, speed.times(1.0 / 30.0));
        for (walls) |wall| {
            // How far the ball is from the wall: the way there, along the arrow that points out of it.
            if (vector.way(wall.at, ball.at).dot(wall.out) < ball.radius) speed = hit.bounce(speed, wall.out);
        }
        if (hit.circleBox(ball, pillar)) {
            // Straight out of the pillar is from its nearest place to the ball.
            if (vector.way(pillar.nearest(ball.at), ball.at).unit()) |o| speed = hit.bounce(speed, o);
        }
    }
}
// #endregion move

test {
    _ = @import("angle.zig");
    _ = @import("ball.zig");
    _ = @import("canvas.zig");
    _ = @import("circle.zig");
    _ = @import("cube.zig");
    _ = @import("direction.zig");
    _ = geometry;
    _ = hit;
    _ = @import("triangle.zig");
    _ = @import("turn.zig");
    _ = vector;
    _ = @import("wave.zig");
}
