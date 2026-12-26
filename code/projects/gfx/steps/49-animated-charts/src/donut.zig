//! A ring that turns in the light, made of letters.

const std = @import("std");
const ascii = @import("ascii.zig");
const ball = @import("ball.zig");
const Arrow3 = ball.Arrow3;
const lamp = @import("lamp.zig");
const turn = @import("turn.zig");

// #region donut
pub const columns = 48;
pub const lines = 23;
pub const Frame = [lines][columns]u8;

/// The ring, tipped forward by `tip` and then turned like a wheel by `spin`, both in radians.
pub fn draw(tip: f32, spin: f32) Frame {
    var frame: Frame = @splat(@splat(' '));
    // How near the nearest point so far is. Only something nearer may cover it.
    var nearest: [lines][columns]f32 = @splat(@splat(-100));
    const to_lamp = lamp.unit(.{ -0.5, 0.7, 0.8 });

    // A small circle, 1 across the middle, that's led round a large one of 2.
    for (0..180) |i| for (0..60) |j| {
        const round = @as(f32, @floatFromInt(i)) * std.math.tau / 180;
        const small = @as(f32, @floatFromInt(j)) * std.math.tau / 60;
        // Straight out of the surface, and the place itself is the large circle and then that.
        const flat: Arrow3 = .{ @cos(small) * @cos(round), @cos(small) * @sin(round), @sin(small) };
        const out = turned(flat, tip, spin);
        const at = turned(flat + Arrow3{ 2 * @cos(round), 2 * @sin(round), 0 }, tip, spin);

        // Seen from 7 away. A line is twice as tall as a column is wide.
        const scale = 46 / (7 - at[2]);
        const column: usize = @intFromFloat(@round(columns / 2 + scale * at[0]));
        const line: usize = @intFromFloat(@round(lines / 2 - scale * at[1] / 2));
        if (column >= columns or line >= lines or at[2] <= nearest[line][column]) continue;
        nearest[line][column] = at[2];
        frame[line][column] = ascii.letter(0.1 + 0.9 * @max(0, ball.dot3(out, to_lamp)));
    };
    return frame;
}

fn turned(p: Arrow3, tip: f32, spin: f32) Arrow3 {
    const forward = turn.turned(.{ .x = p[1], .y = p[2] }, tip);
    const wheel = turn.turned(.{ .x = p[0], .y = forward.x }, spin);
    return .{ wheel.x, wheel.y, forward.y };
}
// #endregion donut

// #region test
test "from the front there's a hole in the middle, and it's round" {
    const frame = draw(0, 0);
    try std.testing.expectEqual(' ', frame[lines / 2][columns / 2]);
    try std.testing.expect(frame[lines / 2][columns / 2 - 14] != ' ');
    try std.testing.expect(frame[lines / 2 - 7][columns / 2] != ' ');
    // From the side, there's none.
    try std.testing.expect(draw(std.math.pi / 2.0, 0)[lines / 2][columns / 2] != ' ');
}

test "it always fits" {
    for (0..64) |i| {
        const a = @as(f32, @floatFromInt(i)) / 10;
        const frame = draw(a, 2 * a);
        for (frame) |line| {
            try std.testing.expectEqual(' ', line[0]);
            try std.testing.expectEqual(' ', line[columns - 1]);
        }
    }
}
// #endregion test
