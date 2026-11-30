//! The game loop's clock: real time in, a fixed number of race steps out.

const std = @import("std");

const Race = @import("race.zig").Race;
const Rider = @import("race.zig").Rider;

// #region clock
/// Turns real time into race steps. The race always moves in steps of the same size (one race second), however
/// often frames are drawn: so it plays out the same on a fast machine and a slow one.
pub const RaceClock = struct {
    speed: f64 = 20, // race seconds per real second
    paused: bool = false,
    max_steps: u32 = 120, // per frame, so a long stall can't make the race rush to catch up
    owed_s: f64 = 0, // race time not yet stepped (less than one step)

    /// `real_s` seconds of real time have passed: how many race steps to run now.
    pub fn advance(self: *RaceClock, real_s: f64) u32 {
        if (self.paused) return 0;
        self.owed_s += real_s * self.speed;
        var steps: u32 = 0;
        while (self.owed_s >= 1 and steps < self.max_steps) : (steps += 1) self.owed_s -= 1;
        if (steps == self.max_steps) self.owed_s = 0; // drop the backlog rather than chase it
        return steps;
    }

    /// The speeds `+` and `-` move between.
    const speeds = [_]f64{ 1, 5, 20, 60 };

    pub fn faster(self: *RaceClock) void {
        for (speeds) |s| if (s > self.speed) {
            self.speed = s;
            return;
        };
    }

    pub fn slower(self: *RaceClock) void {
        var i = speeds.len;
        while (i > 0) : (i -= 1) if (speeds[i - 1] < self.speed) {
            self.speed = speeds[i - 1];
            return;
        };
    }
};
// #endregion clock

// #region tests
test "real time becomes whole race steps, and the rest carries over" {
    var clock: RaceClock = .{ .speed = 10 }; // 10 race seconds each real second
    try std.testing.expectEqual(@as(u32, 1), clock.advance(0.15)); // 1.5 race seconds: one step, half left
    try std.testing.expectEqual(@as(u32, 2), clock.advance(0.15)); // 0.5 + 1.5: two steps
}

test "a paused clock gives no steps" {
    var clock: RaceClock = .{ .speed = 10, .paused = true };
    try std.testing.expectEqual(@as(u32, 0), clock.advance(5));
}

test "a long stall doesn't make the race rush to catch up" {
    var clock: RaceClock = .{ .speed = 10 };
    try std.testing.expectEqual(clock.max_steps, clock.advance(60)); // a minute frozen: only so many steps
    try std.testing.expectEqual(@as(u32, 0), clock.advance(0)); // and the backlog is dropped
}

test "the race ends the same however fast frames are drawn" {
    var results: [3]struct { winner: ?u8, clock_s: u32 } = undefined;
    for ([_]f64{ 1, 7, 60 }, &results) |frames_per_s, *result| {
        var field: [8]Rider = undefined;
        var race = Race.init(&field, .{ .name = "Test", .distance_m = 2000 }, &.{ 10, 11, 9 }, &.{});
        var clock: RaceClock = .{ .speed = 20 };
        var events: [16]@import("race.zig").Event = undefined;
        while (!race.done()) {
            for (0..clock.advance(1 / frames_per_s)) |_| {
                if (race.done()) break;
                _ = race.step(&events);
            }
        }
        result.* = .{ .winner = race.winner, .clock_s = race.clock_s };
    }
    try std.testing.expectEqual(results[0], results[1]);
    try std.testing.expectEqual(results[0], results[2]);
}
// #endregion tests
