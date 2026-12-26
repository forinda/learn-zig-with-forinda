//! gfx: the mathematics of drawing and motion. Step 24: numbers aren't light, and how to mix real light.
//! `zig build run` prints the amounts and mixes colours in both ways; `zig build run -- move` fades from red to green and
//! back in both ways at once, until you press Ctrl+C.

const std = @import("std");
const Color = @import("color.zig").Color;
const ease = @import("ease.zig");
const light = @import("light.zig");

const red: Color = .{ .r = 255, .g = 0, .b = 0 };
const green: Color = .{ .r = 0, .g = 255, .b = 0 };

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len == 2 and std.mem.eql(u8, args[1], "move")) return move(init.io, out);

    // #region print
    try out.writeAll("number  light\n");
    for ([_]u8{ 0, 64, 128, 188, 255 }) |number| {
        const grey: Color = .{ .r = number, .g = number, .b = number };
        try out.print("{d:>6}  {d:>4.0} %  ", .{ number, light.amount(number) * 100 });
        try grey.paint(out, "      ");
        try out.writeAll("\n");
    }

    // Each `▀` is half white and half black, so from far away you see half the light of white.
    try out.writeAll("\nwhich side is as bright as the middle, from far away?\n");
    for (0..4) |_| {
        try (Color{ .r = 128, .g = 128, .b = 128 }).paint(out, "   128    ");
        try out.writeAll("\x1b[38;2;255;255;255m");
        try (Color{ .r = 0, .g = 0, .b = 0 }).paint(out, "▀▀▀▀▀▀▀▀▀▀");
        try out.writeAll("\x1b[38;2;0;0;0m");
        try (Color{ .r = 188, .g = 188, .b = 188 }).paint(out, "   188    ");
        try out.writeAll("\n");
    }

    const pairs = [_][2]Color{
        .{ red, green },
        .{ try .parse("#0000ff"), try .parse("#ff8000") },
        .{ try .parse("#ff00ff"), green },
    };
    try out.writeAll("\nhalfway   numbers  light\n");
    for (pairs) |pair| {
        try out.print("          {f}  {f}\n", .{ pair[0].mix(pair[1], 0.5), light.mix(pair[0], pair[1], 0.5) });
        for ([_]*const fn (Color, Color, f32) Color{ Color.mix, light.mix }) |mix| {
            for (0..40) |i| try mix(pair[0], pair[1], @as(f32, @floatFromInt(i)) / 39).paint(out, " ");
            try out.writeAll("\n");
        }
    }
    // #endregion print
}

// #region move
/// Two patches fade from red to green and back, until you press Ctrl+C. The left one mixes the numbers, and the right one
/// mixes the light.
fn move(io: std.Io, out: *std.Io.Writer) !void {
    const frames = 60;
    while (true) for ([_][2]Color{ .{ red, green }, .{ green, red } }) |pair| {
        for (0..frames) |frame| {
            const t = @as(f32, @floatFromInt(frame)) / (frames - 1);
            for (0..6) |_| {
                try pair[0].mix(pair[1], t).paint(out, "                ");
                try light.mix(pair[0], pair[1], t).paint(out, "                ");
                try out.writeAll("\n");
            }
            try out.writeAll("numbers         light\n");
            try out.flush();
            try io.sleep(.fromMilliseconds(33), .awake);
            try out.writeAll("\x1b[7A");
        }
    };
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
    _ = ease;
    _ = @import("geometry.zig");
    _ = @import("hit.zig");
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
