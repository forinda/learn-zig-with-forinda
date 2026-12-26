//! A spring: it pulls towards a goal, and something brakes it.

const std = @import("std");
const Clock = @import("motion.zig").Clock;

// #region spring
pub const Spring = struct {
    /// How hard it pulls for each step away from the goal.
    stiffness: f32,
    /// How hard it's braked for each step a second of speed.
    braking: f32,
    at: f32 = 0,
    speed: f32 = 0,

    /// Moves on by `seconds`, towards `goal`. The goal may change at any time.
    pub fn advance(spring: *Spring, goal: f32, seconds: f32) void {
        const pull = spring.stiffness * (goal - spring.at) - spring.braking * spring.speed;
        spring.speed += pull * seconds; // the speed first, as for the planet
        spring.at += spring.speed * seconds;
    }
};

/// The least braking that never lets it go past the goal.
pub fn justRight(stiffness: f32) f32 {
    return 2 * @sqrt(stiffness);
}
// #endregion spring

// #region flight
/// What a spring does on its way from 0 to 1.
pub const Flight = struct {
    /// How far past the goal it gets.
    past: f32 = 0,
    /// After how many seconds it stays within a hundredth of the goal.
    settled: f32 = 0,

    pub fn of(stiffness: f32, braking: f32) Flight {
        var spring: Spring = .{ .stiffness = stiffness, .braking = braking };
        var flight: Flight = .{};
        for (1..10 * 128) |i| {
            spring.advance(1, Clock.step);
            flight.past = @max(flight.past, spring.at - 1);
            if (@abs(spring.at - 1) > 0.01) flight.settled = @as(f32, @floatFromInt(i + 1)) * Clock.step;
        }
        return flight;
    }
};
// #endregion flight

// #region test
test "one step by hand" {
    var spring: Spring = .{ .stiffness = 100, .braking = 20 };
    spring.advance(1, 0.01);
    try std.testing.expectApproxEqAbs(1, spring.speed, 0.0001);
    try std.testing.expectApproxEqAbs(0.01, spring.at, 0.0001);
    spring.advance(1, 0.01);
    try std.testing.expectApproxEqAbs(1.79, spring.speed, 0.0001); // 100 × 0.99 - 20 × 1 = 79
}

test "just right never goes past, and a little less does" {
    for ([_]f32{ 25, 100, 400 }) |stiffness| {
        try std.testing.expect(Flight.of(stiffness, justRight(stiffness)).past < 0.0001);
        try std.testing.expect(Flight.of(stiffness, justRight(stiffness) * 0.7).past > 0.01);
    }
}

test "too much braking is slow as well" {
    const right = Flight.of(100, 20).settled;
    try std.testing.expect(Flight.of(100, 4).settled > 2 * right);
    try std.testing.expect(Flight.of(100, 60).settled > 2 * right);
}

test "a new goal halfway doesn't change the speed with a jerk" {
    var spring: Spring = .{ .stiffness = 100, .braking = 20 };
    for (0..20) |_| spring.advance(1, Clock.step);
    const before = spring.speed;
    spring.advance(-1, Clock.step);
    try std.testing.expect(spring.speed > 0 and before > 0); // it still goes on for a moment
    for (0..256) |_| spring.advance(-1, Clock.step);
    try std.testing.expectApproxEqAbs(-1, spring.at, 0.001);
}

test "with steps that are too long, it flies apart" {
    var spring: Spring = .{ .stiffness = 100, .braking = 4 };
    for (0..50) |_| spring.advance(1, 0.25);
    try std.testing.expect(@abs(spring.at) > 1000);
}
// #endregion test
