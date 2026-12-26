//! gfx: the mathematics of drawing and motion. Step 17: speed and acceleration.
//! `zig build run` does the same jump at four frame rates, in three ways; `zig build run -- move` lets a ball jump to and
//! fro until you press Ctrl+C.

const std = @import("std");
const Canvas = @import("canvas.zig").Canvas;
const motion = @import("motion.zig");
const Body = motion.Body;
const Clock = motion.Clock;
const Jump = motion.Jump;

/// 3 high, and 0.4 seconds to the top.
const jump: Jump = .{ .height = 3, .rise = 0.4 };

pub fn main(init: std.process.Init) !void {
    var buffer: [1024]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len == 2 and std.mem.eql(u8, args[1], "move")) return move(init.io, out);

    // #region print
    try out.print("pull {d:.1}, speed at the start {d:.1}\n\n", .{ jump.pull(), jump.speed() });
    try out.writeAll("frames   each frame     with seconds   equal steps\n");
    for ([_]f32{ 20, 30, 60, 144 }) |rate| {
        try out.print("{d:>6}", .{rate});
        for ([_]Way{ .each_frame, .with_seconds, .equal_steps }) |way| {
            const r = tryJump(way, rate);
            try out.print("   {d:.2} in {d:.2}s", .{ r.top, r.seconds });
        }
        try out.writeAll("\n");
    }
    // #endregion print
}

// #region ways
const Way = enum { each_frame, with_seconds, equal_steps };

/// How high the jump gets, and how long it takes, in a game that draws `rate` frames a second.
fn tryJump(way: Way, rate: f32) struct { top: f32, seconds: f32 } {
    var ball: Body = .{ .at = .{ .x = 0, .y = 0 }, .speed = .{ .x = 0, .y = jump.speed() } };
    var clock: Clock = .{};
    var top: f32 = 0;
    var seconds: f32 = 0;
    while (true) {
        const frame = 1 / rate;
        const step: f32 = switch (way) {
            .each_frame => 1.0 / 60.0, // tuned on the author's own screen
            .with_seconds => frame,
            .equal_steps => Clock.step,
        };
        for (0..if (way == .equal_steps) clock.steps(frame) else 1) |_| {
            ball.advance(.{ .x = 0, .y = -jump.pull() }, step);
            seconds += if (way == .equal_steps) step else frame;
            top = @max(top, ball.at.y);
            if (ball.at.y <= 0) return .{ .top = top, .seconds = seconds };
        }
    }
}
// #endregion ways

// #region move
/// A ball that jumps to the right and back again, until you press Ctrl+C.
fn move(io: std.Io, out: *std.Io.Writer) !void {
    const ground = -4;
    const high: Jump = .{ .height = 7, .rise = 0.5 };
    var ball: Body = .{ .at = .{ .x = -4.5, .y = ground }, .speed = .{ .x = 3, .y = high.speed() } };
    var clock: Clock = .{};
    var jumps: usize = 0;
    var last: std.Io.Timestamp = .now(io, .awake);
    while (true) {
        // How long did the last frame really take?
        const now: std.Io.Timestamp = .now(io, .awake);
        const passed = @as(f32, @floatFromInt(last.durationTo(now).toNanoseconds())) / std.time.ns_per_s;
        last = now;
        for (0..clock.steps(passed)) |_| {
            ball.advance(.{ .x = 0, .y = -high.pull() }, Clock.step);
            if (ball.at.y > ground) continue;
            // It's on the ground: off again, and after every third jump the other way.
            jumps += 1;
            ball.at.y = ground;
            ball.speed.y = high.speed();
            if (jumps % 3 == 0) ball.speed.x = -ball.speed.x;
        }
        var canvas: Canvas = .{};
        canvas.cells[Canvas.height - 1] = @splat('=');
        canvas.plot(ball.at, 'O');
        try canvas.write(out);
        try out.flush();
        try io.sleep(.fromMilliseconds(33), .awake);
        try out.print("\x1b[{d}A\x1b[J", .{Canvas.height});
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
    _ = @import("geometry.zig");
    _ = @import("hit.zig");
    _ = @import("matrix.zig");
    _ = motion;
    _ = @import("part.zig");
    _ = @import("place.zig");
    _ = @import("quaternion.zig");
    _ = @import("table.zig");
    _ = @import("triangle.zig");
    _ = @import("turn.zig");
    _ = @import("vector.zig");
    _ = @import("wave.zig");
}
