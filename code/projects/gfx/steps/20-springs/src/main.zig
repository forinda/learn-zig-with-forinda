//! gfx: the mathematics of drawing and motion. Step 20: springs, which pull back and are braked.
//! `zig build run` prints what different braking does; `zig build run -- move` lets three springs chase a goal that jumps,
//! until you press Ctrl+C.

const std = @import("std");
const Canvas = @import("canvas.zig").Canvas;
const Clock = @import("motion.zig").Clock;
const spring = @import("spring.zig");
const Spring = spring.Spring;

pub fn main(init: std.process.Init) !void {
    var buffer: [1024]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len == 2 and std.mem.eql(u8, args[1], "move")) return move(init.io, out);

    // #region print
    try out.print("stiffness 100, just right: {d}\n\nbraking   past the goal   settled after\n", .{spring.justRight(100)});
    for ([_]f32{ 2, 6, 14, 20, 40, 80 }) |braking| {
        const flight: spring.Flight = .of(100, braking);
        try out.print("{d:>7}   {d:>11.0} %   {d:>11.2} s\n", .{ braking, flight.past * 100, flight.settled });
    }

    // Time goes across, a whole second. The goal is the dashed line.
    var pictures: [3]Canvas = @splat(.{});
    for (&pictures, brakings) |*picture, braking| {
        for (0..Canvas.width) |column| if (column % 2 == 0) {
            picture.plot(.{ .x = (@as(f32, @floatFromInt(column)) - 11) / 2, .y = 1 }, '-');
        };
        var s: Spring = .{ .stiffness = 100, .braking = braking };
        for (0..129) |i| {
            picture.plot(.{ .x = @as(f32, @floatFromInt(i)) / 128 * 11 - 5.5, .y = s.at * 6 - 5 }, '*');
            s.advance(1, Clock.step);
        }
    }
    try out.print("\n{s:<25}{s:<25}{s}\n", .{ "braking 4", "braking 20", "braking 60" });
    for (0..Canvas.height) |row| {
        for (pictures) |p| try out.print("{s}  ", .{p.cells[row]});
        try out.writeAll("\n");
    }
    // #endregion print
}

// #region move
const brakings = [_]f32{ 4, 20, 60 };

/// Three springs that chase the same goal, until you press Ctrl+C. The goal doesn't always wait for them.
fn move(io: std.Io, out: *std.Io.Writer) !void {
    var springs: [3]Spring = undefined;
    for (&springs, brakings) |*s, braking| s.* = .{ .stiffness = 100, .braking = braking, .at = 15 };
    const goals = [_]struct { at: f32, frames: usize }{
        .{ .at = 35, .frames = 60 },
        .{ .at = 15, .frames = 60 },
        .{ .at = 35, .frames = 6 }, // it changes its mind on the way
        .{ .at = 15, .frames = 54 },
    };
    var clock: Clock = .{};
    while (true) for (goals) |goal| for (0..goal.frames) |_| {
        for (0..clock.steps(0.033)) |_| {
            for (&springs) |*s| s.advance(goal.at, Clock.step);
        }
        for (springs) |s| {
            var line: [51]u8 = @splat(' ');
            line[@intFromFloat(goal.at)] = '|';
            line[@intFromFloat(@round(std.math.clamp(s.at, 0, 50)))] = 'O';
            try out.print("braking {d:<4}{s}\n", .{ s.braking, line });
        }
        try out.flush();
        try io.sleep(.fromMilliseconds(33), .awake);
        try out.print("\x1b[{d}A\x1b[J", .{springs.len});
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
    _ = @import("ease.zig");
    _ = @import("geometry.zig");
    _ = @import("hit.zig");
    _ = @import("matrix.zig");
    _ = @import("motion.zig");
    _ = @import("orbit.zig");
    _ = @import("part.zig");
    _ = @import("place.zig");
    _ = @import("quaternion.zig");
    _ = spring;
    _ = @import("table.zig");
    _ = @import("triangle.zig");
    _ = @import("turn.zig");
    _ = @import("vector.zig");
    _ = @import("wave.zig");
}
