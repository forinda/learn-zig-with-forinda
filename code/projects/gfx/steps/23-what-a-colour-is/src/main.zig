//! gfx: the mathematics of drawing and motion. Step 23: colours, as three numbers.
//! `zig build run` prints some colours and a mix; `zig build run -- move` goes through all of the colours, one slice of the
//! cube after another, until you press Ctrl+C.

const std = @import("std");
const Color = @import("color.zig").Color;

pub fn main(init: std.process.Init) !void {
    var buffer: [4096]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len == 2 and std.mem.eql(u8, args[1], "move")) return move(init.io, out);

    // #region print
    const red: Color = .{ .r = 255, .g = 0, .b = 0 };
    const green: Color = .{ .r = 0, .g = 255, .b = 0 };
    const blue: Color = .{ .r = 0, .g = 0, .b = 255 };
    const named = [_]struct { []const u8, Color }{
        .{ "red", red },
        .{ "green", green },
        .{ "blue", blue },
        .{ "red + green", red.plus(green) },
        .{ "green + blue", green.plus(blue) },
        .{ "blue + red", blue.plus(red) },
        .{ "all three", red.plus(green).plus(blue) },
        .{ "a bit of each", .{ .r = 90, .g = 90, .b = 90 } },
        .{ "orange", try .parse("#ff8000") },
    };
    for (named) |entry| {
        const name, const color = entry;
        try color.paint(out, "      ");
        try out.print("  {s:<14}{f}  {d:>3} {d:>3} {d:>3}\n", .{ name, color, color.r, color.g, color.b });
    }

    try out.writeAll("\nfrom blue to orange\n");
    const orange: Color = try .parse("#ff8000");
    for (0..5) |i| try out.print("{f} ", .{blue.mix(orange, @as(f32, @floatFromInt(i)) / 4)});
    try out.writeAll("\n");
    for (0..40) |i| try blue.mix(orange, @as(f32, @floatFromInt(i)) / 39).paint(out, " ");
    try out.writeAll("\n");
    // #endregion print
}

// #region move
/// A slice of the cube of all colours: red grows to the right, green grows upwards, and the blue is the same everywhere.
/// The blue goes from 0 to 255 and back, until you press Ctrl+C.
fn move(io: std.Io, out: *std.Io.Writer) !void {
    const size = 16; // 16 steps of 17 are 0 to 255
    var blue: u8 = 0;
    var up = true;
    while (true) {
        for (0..size) |row| {
            for (0..size) |column| {
                const color: Color = .{ .r = @intCast(column * 17), .g = @intCast((size - 1 - row) * 17), .b = blue };
                try color.paint(out, "  ");
            }
            try out.writeAll("\n");
        }
        try out.print("blue {d:>3}\n", .{blue});
        try out.flush();
        try io.sleep(.fromMilliseconds(50), .awake);
        try out.print("\x1b[{d}A", .{size + 1});

        if (blue == 255) up = false;
        if (blue == 0) up = true;
        if (up) blue += 5 else blue -= 5;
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
