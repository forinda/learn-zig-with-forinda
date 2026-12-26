//! gfx: the mathematics of drawing and motion. Step 26: one colour over another.
//! `zig build run` prints some mixes and paints hills in the fog; `zig build run -- glass` slides a pane of glass over
//! stripes, and `zig build run -- move` lets night fall over the hills. Both go on until you press Ctrl+C.

const std = @import("std");
const blend = @import("blend.zig");
const Color = @import("color.zig").Color;
const ease = @import("ease.zig");
const light = @import("light.zig");

const red: Color = .{ .r = 255, .g = 0, .b = 0 };
const blue: Color = .{ .r = 0, .g = 0, .b = 255 };
const white: Color = .{ .r = 255, .g = 255, .b = 255 };

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len == 2 and std.mem.eql(u8, args[1], "glass")) return slide(init.io, out);
    if (args.len == 2 and std.mem.eql(u8, args[1], "move")) return move(init.io, out);

    // #region print
    try out.writeAll("red over blue\n");
    for ([_]f32{ 0, 0.25, 0.5, 0.75, 1 }) |cover| try line(out, cover, blend.over(red, cover, blue));

    try out.writeAll("\ntwo panes that hide half, on white\n");
    try blend.over(red, 0.5, blend.over(blue, 0.5, white)).paint(out, "      ");
    try out.print("  red on top   {f}\n", .{blend.over(red, 0.5, blend.over(blue, 0.5, white))});
    try blend.over(blue, 0.5, blend.over(red, 0.5, white)).paint(out, "      ");
    try out.print("  blue on top  {f}\n", .{blend.over(blue, 0.5, blend.over(red, 0.5, white))});

    try out.writeAll("\na dark hill in fog that hides half after 2 km\n");
    for ([_]f32{ 0, 1, 2, 4, 8 }) |distance| {
        try line(out, distance, blend.over(mist, blend.fog(distance, 2), hill));
    }

    try out.writeAll("\n");
    try landscape(out, white);
    // #endregion print
}

fn line(out: *std.Io.Writer, number: f32, color: Color) !void {
    try color.paint(out, "      ");
    try out.print("  {d:>4.2}  {f}\n", .{ number, color });
}

// #region landscape
const width = 36;
const height = 14;
const hill: Color = .{ .r = 24, .g = 64, .b = 40 };
const mist: Color = .{ .r = 205, .g = 215, .b = 230 };
const sky: Color = .{ .r = 90, .g = 150, .b = 225 };

/// Four rows of hills, one behind the other, all of the same green. Only the fog makes them different. Everything is
/// seen in the light of `lamp`.
fn landscape(out: *std.Io.Writer, lamp: Color) !void {
    for (0..height) |row| {
        const y: f32 = @floatFromInt(height - row);
        for (0..width) |column| {
            const x: f32 = @floatFromInt(column);
            // The sky is misty at the bottom. Then come the hills, from far away to near.
            var color = light.mix(mist, sky, y / height);
            for ([_]f32{ 6, 3, 1.2, 0 }, [_]f32{ 10, 7.5, 5, 2 }, 0..) |distance, top, i| {
                const n: f32 = @floatFromInt(i);
                const edge = top + 1.3 * @sin(x * 0.25 + n * 2) + 0.6 * @sin(x * 0.6 + n);
                if (y <= edge) color = blend.over(mist, blend.fog(distance, 2), hill);
            }
            try blend.tint(color, lamp).paint(out, "  ");
        }
        try out.writeAll("\n");
    }
}
// #endregion landscape

// #region move
/// Night falls over the hills in 6 seconds, and then it gets light again, until you press Ctrl+C.
fn move(io: std.Io, out: *std.Io.Writer) !void {
    const night: Color = .{ .r = 40, .g = 60, .b = 120 };
    const frames = 180;
    while (true) for ([_][2]Color{ .{ white, night }, .{ night, white } }) |lamps| {
        for (0..frames) |frame| {
            const t = ease.Curve.at(.smooth, @as(f32, @floatFromInt(frame)) / frames);
            try landscape(out, light.mix(lamps[0], lamps[1], t));
            try out.flush();
            try io.sleep(.fromMilliseconds(33), .awake);
            try out.print("\x1b[{d}A", .{height});
        }
    };
}
// #endregion move

// #region glass
/// A pane of blue glass slides over stripes, there and back, until you press Ctrl+C. It hides half of what's under it.
fn slide(io: std.Io, out: *std.Io.Writer) !void {
    const stripes = [_]Color{ white, red, .{ .r = 255, .g = 200, .b = 0 }, .{ .r = 0, .g = 140, .b = 60 } };
    const pane = 12;
    var turned: f32 = 0;
    while (true) {
        const left = (width - pane) * (0.5 - 0.5 * @cos(turned));
        for (0..8) |row| {
            for (0..width) |column| {
                const under = stripes[column / 3 % stripes.len];
                const x: f32 = @floatFromInt(column);
                const covered = row > 0 and row < 7 and x >= left and x < left + pane;
                try (if (covered) blend.over(blue, 0.5, under) else under).paint(out, "  ");
            }
            try out.writeAll("\n");
        }
        try out.flush();
        try io.sleep(.fromMilliseconds(33), .awake);
        try out.writeAll("\x1b[8A");
        turned = @mod(turned + 0.03, 2 * std.math.pi);
    }
}
// #endregion glass

test {
    _ = @import("angle.zig");
    _ = @import("ball.zig");
    _ = blend;
    _ = @import("bounce.zig");
    _ = @import("canvas.zig");
    _ = @import("chase.zig");
    _ = @import("circle.zig");
    _ = @import("color.zig");
    _ = @import("cube.zig");
    _ = @import("direction.zig");
    _ = ease;
    _ = @import("geometry.zig");
    _ = @import("hit.zig");
    _ = @import("hue.zig");
    _ = light;
    _ = @import("matrix.zig");
    _ = @import("motion.zig");
    _ = @import("orbit.zig");
    _ = @import("part.zig");
    _ = @import("place.zig");
    _ = @import("quaternion.zig");
    _ = @import("road.zig");
    _ = @import("spring.zig");
    _ = @import("table.zig");
    _ = @import("triangle.zig");
    _ = @import("turn.zig");
    _ = @import("vector.zig");
    _ = @import("wave.zig");
}
