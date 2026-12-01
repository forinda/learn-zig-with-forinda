//! Whole races, played by the computer (for tests): no terminal, no printing, just a seed in and a result out.

const std = @import("std");

const Race = @import("race.zig").Race;
const Rider = @import("race.zig").Rider;
const Event = @import("race.zig").Event;
const field_speeds_mps = @import("race.zig").field_speeds_mps;
const field_climb_mps = @import("race.zig").field_climb_mps;
const compile_pass = @import("course.zig").compile_pass;
const ride = @import("ride");

/// What a race came to.
pub const Result = struct { winner: ?u8, clock_s: u32, punctures: u32 };

/// A whole race on Compile Pass from `seed`, every rider ridden by the computer: the game's randomness and rules,
/// with nothing printed. The same seed always gives the same result.
pub fn simulate(seed: u64) Result {
    return simulateWith(seed, null);
}

/// The same, with rider A's tactics from a script (null: the game's own), against everyone else's.
pub fn simulateWith(seed: u64, tactics: ?*const ride.Tactics) Result {
    var field: [8]Rider = undefined;
    var race = Race.init(&field, compile_pass, &field_speeds_mps, &field_climb_mps);
    var prng: std.Random.DefaultPrng = .init(seed);
    race.applyForm(prng.random());
    race.chance = prng.random();
    for (race.riders) |*rider| rider.computer = true;
    race.riders[0].tactics = tactics;
    var events: [16]Event = undefined;
    var punctures: u32 = 0;
    while (!race.done()) {
        for (race.step(&events)) |event| if (event == .puncture) {
            punctures += 1;
        };
    }
    return .{ .winner = race.winner, .clock_s = race.clock_s, .punctures = punctures };
}

test "200 seeds: every race finishes, with a winner" {
    for (0..200) |seed| {
        const result = simulate(seed);
        try std.testing.expect(result.winner != null);
        try std.testing.expect(result.clock_s > 0 and result.clock_s < 3600);
    }
}

test "200 seeds: nobody wins more than 60% of races" {
    var wins: [8]u32 = @splat(0);
    for (0..200) |seed| wins[simulate(seed).winner.? - 'A'] += 1;
    for (wins) |w| try std.testing.expect(w <= 120);
}

test "200 seeds: punctures come about as often as they should" {
    var punctures: u32 = 0;
    for (0..200) |seed| punctures += simulate(seed).punctures;
    // 8 riders, about 1300 s each, 1 in 20 000 a second: about 0.5 a race, 100 in 200 races
    try std.testing.expect(punctures > 60 and punctures < 140);
}

test "one seed, one race: a replay is exact" {
    try std.testing.expectEqual(simulate(12345), simulate(12345));
}

/// Loads a script for the tests.
fn loadTactics(arena: std.mem.Allocator, text: []const u8) !ride.Tactics {
    var problem: ride.Problem = .{};
    return ride.load(arena, text, &problem);
}

// #region test-same
test "the game's tactics, as a script, give the same 200 races as the game's own code" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    // riders/default.ride itself: zig build test runs in the project's folder
    const text = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "riders/default.ride", arena.allocator(), .limited(1 << 20));
    const script = try loadTactics(arena.allocator(), text);
    for (0..200) |seed| try std.testing.expectEqual(simulate(seed), simulateWith(seed, &script));
}
// #endregion test-same

test "other tactics make other races, for rider A" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const attacker = try loadTactics(arena.allocator(),
        \\if energy < 5:
        \\    return recover
        \\return attack
        \\
    );
    // Flat out from the start, rider A empties itself early: it wins less than with the game's tactics.
    var wins_own: u32 = 0;
    var wins_attacking: u32 = 0;
    for (0..200) |seed| {
        wins_own += @intFromBool(simulate(seed).winner == 'A');
        wins_attacking += @intFromBool(simulateWith(seed, &attacker).winner == 'A');
    }
    try std.testing.expect(wins_attacking < wins_own);
}

