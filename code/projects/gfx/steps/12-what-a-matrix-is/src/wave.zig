//! Things that go up and down in time.

const std = @import("std");

// #region wave
/// A height that rises and falls, `rate` times a second, between `height` above 0 and `height` below it.
pub const Wave = struct {
    height: f32,
    rate: f32,
    /// How far into the wave it is at 0 seconds, in radians.
    start: f32 = 0,

    pub fn at(wave: Wave, seconds: f32) f32 {
        return wave.height * @sin(2 * std.math.pi * wave.rate * seconds + wave.start);
    }
};
// #endregion wave

// #region between
/// Moves a sine, from -1 to 1, to the range from `low` to `high`.
pub fn between(low: f32, high: f32, sine: f32) f32 {
    return low + (high - low) * (sine + 1) / 2;
}
// #endregion between

// #region test
test "a wave repeats after 1 / rate seconds" {
    const w: Wave = .{ .height = 3, .rate = 4, .start = 1 };
    for (0..20) |i| {
        const t = @as(f32, @floatFromInt(i)) * 0.03;
        try std.testing.expectApproxEqAbs(w.at(t), w.at(t + 0.25), 0.0001);
    }
}

test "the top comes after a quarter of a wave, and the bottom after three" {
    const w: Wave = .{ .height = 3, .rate = 0.5 };
    try std.testing.expectApproxEqAbs(0, w.at(0), 0.0001);
    try std.testing.expectApproxEqAbs(3, w.at(0.5), 0.0001);
    try std.testing.expectApproxEqAbs(-3, w.at(1.5), 0.0001);
}

test "between reaches both ends, and the middle" {
    try std.testing.expectApproxEqAbs(20, between(20, 100, -1), 0.0001);
    try std.testing.expectApproxEqAbs(60, between(20, 100, 0), 0.0001);
    try std.testing.expectApproxEqAbs(100, between(20, 100, 1), 0.0001);
}
// #endregion test
