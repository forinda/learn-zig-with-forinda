//! gfx: the mathematics of drawing and motion. Step 18: the order of two lines, and what it does to a planet.
//! `zig build run` prints how far away it is after some years; `zig build run -- move` shows both planets until you
//! press Ctrl+C.

const std = @import("std");
const Body = @import("motion.zig").Body;
const Canvas = @import("canvas.zig").Canvas;
const orbit = @import("orbit.zig");
const vector = @import("vector.zig");

/// So many steps for each round.
const steps = 100;

pub fn main(init: std.process.Init) !void {
    var buffer: [1024]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len == 2 and std.mem.eql(u8, args[1], "move")) return move(init.io, out);

    // #region print
    try out.writeAll("The furthest from the sun, starting at 4\n\nyears   place first   speed first\n");
    var planets = [_]Body{ orbit.start, orbit.start };
    var trails = [_]Canvas{ .{}, .{} };
    var furthest = [_]f32{ 0, 0 };
    var three_years = trails;
    for (1..101) |year| {
        for (0..steps) |_| {
            step(&planets, &trails);
            for (&furthest, planets) |*far, planet| far.* = @max(far.*, vector.way(orbit.sun, planet.at).length());
        }
        if (year == 3) three_years = trails;
        switch (year) {
            1, 2, 5, 10, 100 => try out.print("{d:>5}   {d:>11.2}   {d:>11.2}\n", .{ year, furthest[0], furthest[1] }),
            else => {},
        }
    }
    try out.writeAll("\nThree years:\n");
    try sideBySide(out, three_years);
    // #endregion print
}

/// Moves both planets on, and leaves a dot where they are.
fn step(planets: *[2]Body, trails: *[2]Canvas) void {
    for (planets, trails, [_]orbit.Way{ .place_first, .speed_first }) |*planet, *trail, way| {
        orbit.advance(planet, way, orbit.year / @as(f32, steps));
        trail.plot(planet.at, '.');
    }
}

fn sideBySide(out: *std.Io.Writer, pictures: [2]Canvas) !void {
    for (0..Canvas.height) |row| {
        for (pictures) |p| try out.print("  {s}  ", .{p.cells[row]});
        try out.writeAll("\n");
    }
}

// #region move
/// Four years of both planets, over and over, until you press Ctrl+C.
fn move(io: std.Io, out: *std.Io.Writer) !void {
    while (true) {
        var planets = [_]Body{ orbit.start, orbit.start };
        var trails = [_]Canvas{ .{}, .{} };
        for (0..4 * steps) |_| {
            step(&planets, &trails);
            var pictures = trails;
            for (&pictures, planets) |*picture, planet| {
                picture.plot(orbit.sun, '*');
                picture.plot(planet.at, 'O');
            }
            try out.writeAll("  place first                speed first\n");
            try sideBySide(out, pictures);
            try out.flush();
            try io.sleep(.fromMilliseconds(25), .awake);
            try out.print("\x1b[{d}A\x1b[J", .{Canvas.height + 1});
        }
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
    _ = @import("motion.zig");
    _ = orbit;
    _ = @import("part.zig");
    _ = @import("place.zig");
    _ = @import("quaternion.zig");
    _ = @import("table.zig");
    _ = @import("triangle.zig");
    _ = @import("turn.zig");
    _ = vector;
    _ = @import("wave.zig");
}
