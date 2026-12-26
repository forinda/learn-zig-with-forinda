//! Speed and acceleration: things that fall, jump and fly.

const std = @import("std");
const vector = @import("vector.zig");
const Arrow = vector.Arrow;
const Point = @import("geometry.zig").Point;

// #region body
/// Something that moves. The speed is in steps per second, as an arrow.
pub const Body = struct {
    at: Point,
    speed: Arrow,

    /// Moves on by `seconds`. `pull` is the acceleration: how much the speed changes each second.
    pub fn advance(body: *Body, pull: Arrow, seconds: f32) void {
        body.speed = body.speed.plus(pull.times(seconds));
        body.at = vector.moved(body.at, body.speed.times(seconds));
    }
};
// #endregion body

// #region jump
/// A jump as you'd describe it: how high, and how many seconds up to the top.
pub const Jump = struct {
    height: f32,
    rise: f32,

    /// How hard it's pulled down.
    pub fn pull(jump: Jump) f32 {
        return 2 * jump.height / (jump.rise * jump.rise);
    }

    /// How fast it leaves the ground.
    pub fn speed(jump: Jump) f32 {
        return 2 * jump.height / jump.rise;
    }
};
// #endregion jump

// #region clock
/// Cuts time into equal steps, however long the frames are.
pub const Clock = struct {
    /// In seconds. A float holds 1/128 exactly, and 1/120 only nearly.
    pub const step = 1.0 / 128.0;
    /// Time that has passed but doesn't fill a step yet.
    left: f32 = 0,

    /// How many steps to do after a frame of `seconds`.
    pub fn steps(clock: *Clock, seconds: f32) usize {
        // After a long pause, don't try to catch up with all of it.
        clock.left += @min(seconds, 0.25);
        const whole = @floor(clock.left / step);
        clock.left -= whole * step;
        return @intFromFloat(whole);
    }
};
// #endregion clock

// #region test
test "one second of falling, in ten steps" {
    var ball: Body = .{ .at = .{ .x = 0, .y = 0 }, .speed = .{ .x = 3, .y = 0 } };
    for (0..10) |_| ball.advance(.{ .x = 0, .y = -10 }, 0.1);
    try std.testing.expectApproxEqAbs(-10, ball.speed.y, 0.0001);
    try std.testing.expectApproxEqAbs(3, ball.at.x, 0.0001); // nothing pulls sideways
    try std.testing.expectApproxEqAbs(-5.5, ball.at.y, 0.0001); // exactly it would be -5
}

test "smaller steps come nearer to the exact answer" {
    var last_miss: f32 = std.math.inf(f32);
    for ([_]usize{ 10, 100, 1000 }) |count| {
        var ball: Body = .{ .at = .{ .x = 0, .y = 0 }, .speed = .{ .x = 0, .y = 0 } };
        for (0..count) |_| ball.advance(.{ .x = 0, .y = -10 }, 1 / @as(f32, @floatFromInt(count)));
        const miss = @abs(ball.at.y + 5);
        try std.testing.expect(miss < last_miss / 5);
        last_miss = miss;
    }
}

test "a jump reaches its height, and at the top it stands still" {
    const jump: Jump = .{ .height = 3, .rise = 0.4 };
    const t = jump.rise;
    try std.testing.expectApproxEqAbs(0, jump.speed() - jump.pull() * t, 0.0001);
    try std.testing.expectApproxEqAbs(3, jump.speed() * t - jump.pull() * t * t / 2, 0.0001);
}

test "a clock gives the same number of steps at every frame rate" {
    for ([_]usize{ 24, 30, 60, 144 }) |rate| {
        var clock: Clock = .{};
        var steps: usize = 0;
        for (0..rate * 10) |_| steps += clock.steps(1 / @as(f32, @floatFromInt(rate)));
        // Ten seconds, give or take a step that isn't full yet.
        try std.testing.expect(steps >= 1279 and steps <= 1280);
    }
    var clock: Clock = .{};
    try std.testing.expectEqual(32, clock.steps(60)); // the laptop was closed for a minute
}
// #endregion test
