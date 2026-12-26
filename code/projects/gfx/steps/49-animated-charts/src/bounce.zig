//! Bouncing that costs something, until the ball lies still.

const std = @import("std");
const Arrow = @import("vector.zig").Arrow;
const Body = @import("motion.zig").Body;
const Clock = @import("motion.zig").Clock;

// #region rebound
/// The speed after hitting something whose surface points along `out`, which is 1 long. `keep` is the part of the speed
/// into the surface that comes back out: 1 is a perfect ball, and 0 is a lump of clay.
pub fn rebound(speed: Arrow, out: Arrow, keep: f32) Arrow {
    const outwards = speed.dot(out);
    if (outwards >= 0) return speed; // it's leaving already
    return speed.plus(out.times(-(1 + keep) * outwards));
}
// #endregion rebound

// #region fall
/// One step of falling onto the ground at height `ground`. True if it touched the ground.
pub fn fall(ball: *Body, pull: f32, ground: f32, keep: f32) bool {
    ball.advance(.{ .x = 0, .y = -pull }, Clock.step);
    if (ball.at.y > ground) return false;
    ball.at.y = ground;
    ball.speed = rebound(ball.speed, .{ .x = 0, .y = 1 }, keep);
    // Too slow to see: let it lie, or it bounces forever, in ever smaller hops.
    if (ball.speed.y < 0.5) ball.speed.y = 0;
    return true;
}
// #endregion fall

// #region test
test "only the part into the surface changes" {
    const up: Arrow = .{ .x = 0, .y = 1 };
    try std.testing.expectEqual(Arrow{ .x = 3, .y = 4 }, rebound(.{ .x = 3, .y = -4 }, up, 1));
    try std.testing.expectEqual(Arrow{ .x = 3, .y = 2 }, rebound(.{ .x = 3, .y = -4 }, up, 0.5));
    try std.testing.expectEqual(Arrow{ .x = 3, .y = 0 }, rebound(.{ .x = 3, .y = -4 }, up, 0));
    try std.testing.expectEqual(Arrow{ .x = 3, .y = 4 }, rebound(.{ .x = 3, .y = 4 }, up, 0.5));
}

test "each bounce is keep × keep as high as the one before" {
    var ball: Body = .{ .at = .{ .x = 0, .y = 5 }, .speed = .{ .x = 0, .y = 0 } };
    var top: f32 = 5;
    for (0..4) |_| {
        while (!fall(&ball, 10, 0, 0.8)) {}
        const before = top;
        top = 0;
        while (ball.speed.y > 0) {
            _ = fall(&ball, 10, 0, 0.8);
            top = @max(top, ball.at.y);
        }
        try std.testing.expectApproxEqAbs(0.64, top / before, 0.03);
    }
}

test "in the end it lies still on the ground" {
    var ball: Body = .{ .at = .{ .x = 0, .y = 5 }, .speed = .{ .x = 0, .y = 0 } };
    for (0..20 * 128) |_| _ = fall(&ball, 10, 0, 0.8);
    try std.testing.expectEqual(0, ball.at.y);
    try std.testing.expectEqual(0, ball.speed.y);
}
// #endregion test
