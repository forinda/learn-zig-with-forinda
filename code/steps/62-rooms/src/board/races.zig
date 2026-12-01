//! A race run for a room: one task per room, broadcasting each second to everyone watching.

const std = @import("std");
const sim = @import("sim");
const Shared = @import("main.zig").Shared;

// #region run
/// What a `tick` event carries: the race clock and where every rider is.
const Tick = struct { clock: u32, riders: []const Position };
const Position = struct { name: []const u8, m: u32 };

/// Runs the race from `seed` in room `name` (whose id is `id`), a tick every `shared.tick`, until it finishes or
/// everyone has left. `name` is this task's to free.
pub fn run(shared: *Shared, name: []u8, id: u64, seed: u64) void {
    defer shared.hub.gpa.free(name);
    var field: [8]sim.race.Rider = undefined;
    var race = sim.race.Race.init(&field, sim.course.compile_pass, &sim.race.field_speeds_mps, &sim.race.field_climb_mps);
    var prng: std.Random.DefaultPrng = .init(seed);
    race.applyForm(prng.random());
    race.chance = prng.random();
    for (race.riders) |*rider| rider.computer = true;
    const room = shared.hub.toRoom(name, id);
    var events: [16]sim.race.Event = undefined;
    while (!race.done()) {
        _ = race.step(&events);
        var positions: [8]Position = undefined;
        for (&positions, race.riders) |*p, rider| {
            p.* = .{ .name = "ABCDEFGH"[rider.name - 'A' ..][0..1], .m = @intFromFloat(rider.position_m) };
        }
        const watched = room.emit("tick", .{Tick{ .clock = race.clock_s, .riders = &positions }}) catch false;
        if (!watched) return; // the room has gone: everyone left, so the race stops
        std.Io.sleep(shared.hub.io, shared.tick, .awake) catch return; // cancelled: the server is stopping
    }
    const winner: []const u8 = if (race.winner) |w| "ABCDEFGH"[w - 'A' ..][0..1] else "?";
    _ = room.emit("finish", .{.{ .winner = winner, .clock = race.clock_s }}) catch {};
    shared.hub.close(name, id); // the race is over; the next viewer of this seed starts it again
}
// #endregion run
