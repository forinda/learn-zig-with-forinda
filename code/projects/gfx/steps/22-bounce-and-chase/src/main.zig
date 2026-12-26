//! gfx: the mathematics of drawing and motion. Step 22: balls that come to rest, and a hunter that can't turn on the spot.
//! `zig build run` prints the bounces and two hunts; `zig build run -- bounce` drops three balls, and
//! `zig build run -- move` lets a hunter chase a bouncing ball. Both go on until you press Ctrl+C.

const std = @import("std");
const Body = @import("motion.zig").Body;
const bounce = @import("bounce.zig");
const Canvas = @import("canvas.zig").Canvas;
const chase = @import("chase.zig");
const Clock = @import("motion.zig").Clock;
const direction = @import("direction.zig");
const geometry = @import("geometry.zig");
const Hunter = chase.Hunter;

pub fn main(init: std.process.Init) !void {
    var buffer: [1024]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len == 2 and std.mem.eql(u8, args[1], "move")) return move(init.io, out);
    if (args.len == 2 and std.mem.eql(u8, args[1], "bounce")) return drop(init.io, out);

    // #region print
    var pictures: [3]Canvas = @splat(.{});

    // A ball that's dropped from 8 above the ground, and keeps 0.75 of its speed.
    var ball: Body = .{ .at = .{ .x = -5.5, .y = 4 }, .speed = .{ .x = 1.5, .y = 0 } };
    try out.writeAll("bounce  height\n");
    var top: f32 = 0;
    var bounces: usize = 0;
    while (ball.at.x < 5.5) {
        pictures[0].plot(ball.at, 'o');
        top = @max(top, ball.at.y - ground);
        if (!bounce.fall(&ball, 12, ground, 0.75)) continue;
        if (bounces > 0 and bounces < 6) try out.print("{d:>6}  {d:>6.2}\n", .{ bounces, top });
        bounces += 1;
        top = 0;
    }

    // Two hunters, 8 seconds each. The first can turn four times as fast.
    for (pictures[1..], [_]f32{ 6, 1.5 }) |*picture, agility| {
        const target: geometry.Point = .{ .x = 0, .y = 1 };
        var hunter: Hunter = .{ .at = .{ .x = 0, .y = -1.5 }, .looks = 0, .speed = 4, .agility = agility };
        for (0..8 * 128) |_| {
            picture.plot(hunter.at, '.');
            if (geometry.distance(hunter.at, target) < 0.3) break;
            hunter.advance(target, Clock.step);
        }
        picture.plot(target, 'X');
    }
    try out.print("\n{s:<25}{s:<25}{s}\n", .{ "a ball comes to rest", "turns 6 a second", "turns 1.5 a second" });
    for (0..Canvas.height) |row| {
        for (pictures) |p| try out.print("{s}  ", .{p.cells[row]});
        try out.writeAll("\n");
    }
    // #endregion print
}

const ground = -4;

// #region drop
/// Three balls fall at the same time and keep different parts of their speed. After 6 seconds they're dropped again, until
/// you press Ctrl+C.
fn drop(io: std.Io, out: *std.Io.Writer) !void {
    const keeps = [_]f32{ 0.85, 0.7, 0.5 };
    while (true) {
        var balls: [keeps.len]Body = undefined;
        for (&balls, 0..) |*ball, i| {
            ball.* = .{ .at = .{ .x = @as(f32, @floatFromInt(i)) * 4 - 4, .y = 5 }, .speed = .{ .x = 0, .y = 0 } };
        }
        var clock: Clock = .{};
        for (0..6 * 30) |_| {
            for (0..clock.steps(0.033)) |_| {
                for (&balls, keeps) |*ball, keep| _ = bounce.fall(ball, 12, ground, keep);
            }
            var canvas: Canvas = .{};
            canvas.cells[Canvas.height - 1] = @splat('=');
            for (balls) |ball| canvas.plot(ball.at, 'o');
            try canvas.write(out);
            try out.print("{d:>5}{d:>8}{d:>8}\n", .{ keeps[0], keeps[1], keeps[2] });
            try out.flush();
            try io.sleep(.fromMilliseconds(33), .awake);
            try out.print("\x1b[{d}A\x1b[J", .{Canvas.height + 1});
        }
    }
}
// #endregion drop

// #region move
/// A hunter chases a bouncing ball. When it has it, or the ball lies still, there's a new ball. Until you press Ctrl+C.
fn move(io: std.Io, out: *std.Io.Writer) !void {
    var hunter: Hunter = .{ .at = .{ .x = 4, .y = 3 }, .looks = std.math.pi, .speed = 5, .agility = 4 };
    var clock: Clock = .{};
    while (true) for ([_]f32{ 1, -1 }) |side| {
        // Thrown in from the left, and next time from the right.
        var ball: Body = .{ .at = .{ .x = -5 * side, .y = 2 }, .speed = .{ .x = 4 * side, .y = 6 } };
        var caught = false;
        while (!caught and (ball.speed.y != 0 or ball.at.y > ground)) {
            for (0..clock.steps(0.033)) |_| {
                _ = bounce.fall(&ball, 14, ground, 0.8);
                if (@abs(ball.at.x) > 5.4) {
                    const wall: f32 = if (ball.at.x > 0) -1 else 1;
                    ball.speed = bounce.rebound(ball.speed, .{ .x = wall, .y = 0 }, 0.8);
                }
                // Aim ahead of the ball, but not behind the wall. The hunter stays inside as well.
                var aim = chase.lead(hunter.at, hunter.speed, ball.at, .{ .x = ball.speed.x, .y = 0 });
                aim.x = std.math.clamp(aim.x, -5.4, 5.4);
                hunter.advance(aim, Clock.step);
                hunter.at.x = std.math.clamp(hunter.at.x, -5.4, 5.4);
                hunter.at.y = std.math.clamp(hunter.at.y, ground, 5.4);
                caught = caught or geometry.distance(hunter.at, ball.at) < 0.5;
            }
            var canvas: Canvas = .{};
            canvas.cells[Canvas.height - 1] = @splat('=');
            canvas.plot(ball.at, 'o');
            canvas.plot(hunter.at, if (caught) '*' else direction.arrow(hunter.looks));
            try canvas.write(out);
            try out.flush();
            try io.sleep(.fromMilliseconds(if (caught) 600 else 33), .awake);
            try out.print("\x1b[{d}A\x1b[J", .{Canvas.height});
        }
    };
}
// #endregion move

test {
    _ = @import("angle.zig");
    _ = @import("ball.zig");
    _ = bounce;
    _ = @import("canvas.zig");
    _ = chase;
    _ = @import("circle.zig");
    _ = @import("cube.zig");
    _ = direction;
    _ = @import("ease.zig");
    _ = geometry;
    _ = @import("hit.zig");
    _ = @import("matrix.zig");
    _ = @import("motion.zig");
    _ = @import("orbit.zig");
    _ = @import("part.zig");
    _ = @import("place.zig");
    _ = @import("quaternion.zig");
    _ = @import("road.zig");
    _ = @import("spring.zig");
    _ = @import("table.zig");
    _ = @import("triangle.zig");
    _ = @import("turn.zig");
    _ = @import("vector.zig");
    _ = @import("wave.zig");
}
