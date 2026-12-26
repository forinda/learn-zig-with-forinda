//! gfx: the mathematics of drawing and motion. Step 25: colours by lightness, strength and hue.
//! `zig build run` prints some colours that way, a rainbow and a palette; `zig build run -- move` turns the palette's hue
//! round and round, until you press Ctrl+C.

const std = @import("std");
const Color = @import("color.zig").Color;
const Tone = @import("hue.zig").Tone;

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len == 2 and std.mem.eql(u8, args[1], "move")) return move(init.io, out);

    // #region print
    try out.writeAll("                 lightness  strength  hue\n");
    for ([_][]const u8{ "#ff0000", "#ffff00", "#00ff00", "#0000ff", "#ff8000", "#804000" }) |text| {
        const color: Color = try .parse(text);
        const tone: Tone = .of(color);
        try color.paint(out, "      ");
        try out.print("  {f}  {d:>9.2}  {d:>8.2}  {d:>3.0}\n", .{ color, tone.lightness, tone.strength, tone.hue });
    }

    try out.writeAll("\nall the hues, equally light and strong\n");
    for (0..60) |i| {
        const tone: Tone = .{ .lightness = 0.75, .strength = 0.12, .hue = @floatFromInt(i * 6) };
        try tone.toColor().paint(out, " ");
    }

    try out.writeAll("\n\na palette: five hues, and four shades of each\n");
    for (0..5) |i| {
        try palette(out, @floatFromInt(i * 72));
        try out.writeAll("\n");
    }
    // #endregion print
}

// #region palette
/// Four shades of one hue, from light to dark. The dark ones are a bit weaker.
fn palette(out: *std.Io.Writer, hue: f32) !void {
    for ([_]f32{ 0.88, 0.72, 0.56, 0.40 }, [_]f32{ 0.06, 0.12, 0.12, 0.09 }) |lightness, strength| {
        const color = (Tone{ .lightness = lightness, .strength = strength, .hue = hue }).toColor();
        try color.paint(out, "      ");
        try out.print(" {f}  ", .{color});
    }
}
// #endregion palette

// #region move
/// The palette, with every hue going round the circle once in 12 seconds, until you press Ctrl+C.
fn move(io: std.Io, out: *std.Io.Writer) !void {
    var turned: f32 = 0;
    while (true) {
        for (0..5) |i| {
            const hue = @mod(turned + @as(f32, @floatFromInt(i * 72)), 360);
            try palette(out, hue);
            try out.print(" hue {d:>3.0}\n", .{hue});
        }
        try out.flush();
        try io.sleep(.fromMilliseconds(33), .awake);
        try out.writeAll("\x1b[5A");
        turned = @mod(turned + 1, 360);
    }
}
// #endregion move

test {
    _ = @import("angle.zig");
    _ = @import("ball.zig");
    _ = @import("bounce.zig");
    _ = @import("canvas.zig");
    _ = @import("chase.zig");
    _ = @import("circle.zig");
    _ = @import("color.zig");
    _ = @import("cube.zig");
    _ = @import("direction.zig");
    _ = @import("ease.zig");
    _ = @import("geometry.zig");
    _ = @import("hit.zig");
    _ = @import("hue.zig");
    _ = @import("light.zig");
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
