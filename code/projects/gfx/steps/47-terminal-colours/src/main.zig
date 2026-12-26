//! gfx: the mathematics of drawing and motion. Step 47: terminal colours.
//! `zig build run` shows the same rainbow with as many colours as your terminal has, and with fewer. `zig build run --
//! table` shows the 256 colours with their numbers. `zig build run -- move` lets the rainbow run, until you press Ctrl+C.

const std = @import("std");
const Color = @import("color.zig").Color;
const Tone = @import("hue.zig").Tone;
const palette = @import("palette.zig");
const Depth = palette.Depth;

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    const file: std.Io.File = .stdout();
    var stdout: std.Io.File.Writer = .init(file, init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const Mode = enum { all, table, move };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("table or move\n");

    const depth: Depth = .find(try file.isTty(init.io), init.environ_map);
    switch (mode) {
        .all => {
            try rainbow(out, depth, 0);
            try report(out, depth);
        },
        .table => try table(out, depth),
        .move => {
            if (depth == .none) return out.writeAll("no colours here, so there's nothing that moves\n");
            try out.writeAll("\x1b[2J");
            var turned: f32 = 0;
            while (true) : (turned += 4) {
                try out.writeAll("\x1b[H");
                try rainbow(out, depth, turned);
                try out.flush();
                try init.io.sleep(.fromMilliseconds(40), .awake);
            }
        },
    }
}

// #region rainbow
/// All hues in a row, with this many colours and then with fewer.
fn rainbow(out: *std.Io.Writer, most: Depth, turned: f32) !void {
    for ([_]Depth{ .full, .many, .sixteen, .none }) |depth| {
        if (@backingInt(depth) > @backingInt(most)) continue;
        for (0..2) |_| {
            for (0..60) |i| {
                const tone: Tone = .{ .lightness = 0.7, .strength = 0.3, .hue = @mod(@as(f32, @floatFromInt(6 * i)) + turned, 360) };
                try palette.change(out, depth, .behind, tone.toColor());
                try out.writeByte(' ');
            }
            try palette.reset(out, depth);
            try out.writeByte('\n');
        }
        try out.print("{s}\n", .{switch (depth) {
            .full => "full: 16 million",
            .many => "256",
            .sixteen => "sixteen",
            .none => "none",
        }});
    }
}
// #endregion rainbow

// #region report
/// The word and the sign say the same as the colour. So nothing is lost without it.
fn report(out: *std.Io.Writer, depth: Depth) !void {
    const green: Color = .{ .r = 0, .g = 205, .b = 0 };
    const red: Color = .{ .r = 205, .g = 0, .b = 0 };
    for ([_]Color{ green, red }, [_][]const u8{ "✓ passed", "✗ failed" }, [_]usize{ 217, 1 }) |color, word, count| {
        try palette.change(out, depth, .text, color);
        try out.writeAll(word);
        try palette.reset(out, depth);
        try out.print("  {d}\n", .{count});
    }
}
// #endregion report

// #region show
fn table(out: *std.Io.Writer, depth: Depth) !void {
    for (palette.all, 0..) |color, i| {
        const part = if (i < 16) i else i - 16;
        const wide: usize = if (i < 16) 8 else if (i < 232) 18 else 12;
        try palette.change(out, depth, .behind, color);
        const dark = @as(u32, color.r) * 2 + @as(u32, color.g) * 5 + color.b < 1000;
        try palette.change(out, depth, .text, if (dark) palette.all[15] else palette.all[0]);
        try out.print("{d:>4} ", .{i});
        try palette.reset(out, depth);
        if (part % wide == wide - 1) try out.writeByte('\n');
    }
}
// #endregion show

test {
    _ = @import("angle.zig");
    _ = @import("art.zig");
    _ = @import("ascii.zig");
    _ = @import("ball.zig");
    _ = @import("bird.zig");
    _ = @import("blend.zig");
    _ = @import("blobs.zig");
    _ = @import("bounce.zig");
    _ = @import("camera.zig");
    _ = @import("canvas.zig");
    _ = @import("chase.zig");
    _ = @import("circle.zig");
    _ = @import("coins.zig");
    _ = @import("color.zig");
    _ = @import("cube.zig");
    _ = @import("depth.zig");
    _ = @import("direction.zig");
    _ = @import("donut.zig");
    _ = @import("dots.zig");
    _ = @import("ease.zig");
    _ = @import("edges.zig");
    _ = @import("editor.zig");
    _ = @import("few.zig");
    _ = @import("fill.zig");
    _ = @import("film.zig");
    _ = @import("filter.zig");
    _ = @import("geometry.zig");
    _ = @import("half.zig");
    _ = @import("hills.zig");
    _ = @import("history.zig");
    _ = @import("hit.zig");
    _ = @import("hue.zig");
    _ = @import("keys.zig");
    _ = @import("lamp.zig");
    _ = @import("levels.zig");
    _ = @import("light.zig");
    _ = @import("line.zig");
    _ = @import("matrix.zig");
    _ = @import("motion.zig");
    _ = @import("orbit.zig");
    _ = palette;
    _ = @import("part.zig");
    _ = @import("photo.zig");
    _ = @import("picture.zig");
    _ = @import("place.zig");
    _ = @import("planks.zig");
    _ = @import("quaternion.zig");
    _ = @import("resize.zig");
    _ = @import("ride.zig");
    _ = @import("rider.zig");
    _ = @import("road.zig");
    _ = @import("road3d.zig");
    _ = @import("screen.zig");
    _ = @import("shapes.zig");
    _ = @import("spring.zig");
    _ = @import("sprite.zig");
    _ = @import("table.zig");
    _ = @import("triangle.zig");
    _ = @import("turn.zig");
    _ = @import("vector.zig");
    _ = @import("wave.zig");
}
