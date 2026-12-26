//! gfx: the mathematics of drawing and motion. Step 32: small pixels, and pictures written as text.
//! `zig build run` shows a rider with large and with small pixels, and `zig build run -- move` lets the rider ride past
//! until you press Ctrl+C.

const std = @import("std");
const Color = @import("color.zig").Color;
const half = @import("half.zig");
const Picture = @import("picture.zig").Picture;
const rider = @import("rider.zig");
const sprite_ = @import("sprite.zig");
const Sprite = sprite_.Sprite;

const sky: Color = .{ .r = 150, .g = 195, .b = 240 };
const grass: Color = .{ .r = 110, .g = 165, .b = 90 };
const stripe: Color = .{ .r = 130, .g = 185, .b = 105 };

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const sprite: Sprite = try .parse(init.gpa, rider.palette, rider.text);
    defer sprite.deinit(init.gpa);

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len == 2 and std.mem.eql(u8, args[1], "move")) return move(init, out, sprite);

    // #region print
    const picture: Picture = try .init(init.gpa, sprite.width, sprite.height, sky);
    defer picture.deinit(init.gpa);
    sprite.stamp(rider.palette, picture, .{ .x = 0, .y = 0 });

    try out.writeAll("two spaces for each pixel:\n");
    try picture.show(out);
    try out.writeAll("\ntwo pixels in each character:\n");
    try half.show(picture, out);

    // Count what each of them sends to the terminal.
    var large: std.Io.Writer.Discarding = .init(&.{});
    try picture.show(&large.writer);
    var small: std.Io.Writer.Discarding = .init(&.{});
    try half.show(picture, &small.writer);
    try out.print("\nlarge: {d} x {d} characters, {d} bytes\n", .{ picture.width * 2, picture.height, large.fullCount() });
    try out.print("small: {d} x {d} characters, {d} bytes\n", .{ picture.width, half.lines(picture), small.fullCount() });
    // #endregion print
}

// #region move
/// The rider rides past, one pixel for each frame, until you press Ctrl+C.
fn move(init: std.process.Init, out: *std.Io.Writer, sprite: Sprite) !void {
    const picture: Picture = try .init(init.gpa, 72, 24, sky);
    defer picture.deinit(init.gpa);
    const start = -@as(i32, sprite.width);
    var x = start;
    while (true) : (x = if (x == picture.width) start else x + 1) {
        for (picture.colors, 0..) |*color, i| {
            const row = i / picture.width;
            const column = i % picture.width;
            color.* = if (row < 18) sky else if ((column + row) / 6 % 2 == 0) grass else stripe;
        }
        sprite.stamp(rider.palette, picture, .{ .x = x, .y = 5 });
        try half.show(picture, out);
        try out.flush();
        try init.io.sleep(.fromMilliseconds(40), .awake);
        try out.print("\x1b[{d}A", .{half.lines(picture)});
    }
}
// #endregion move

test {
    _ = @import("angle.zig");
    _ = @import("ball.zig");
    _ = @import("blend.zig");
    _ = @import("bounce.zig");
    _ = @import("camera.zig");
    _ = @import("canvas.zig");
    _ = @import("chase.zig");
    _ = @import("circle.zig");
    _ = @import("color.zig");
    _ = @import("cube.zig");
    _ = @import("depth.zig");
    _ = @import("direction.zig");
    _ = @import("ease.zig");
    _ = @import("geometry.zig");
    _ = @import("fill.zig");
    _ = half;
    _ = @import("hills.zig");
    _ = @import("hit.zig");
    _ = @import("hue.zig");
    _ = @import("lamp.zig");
    _ = @import("light.zig");
    _ = @import("line.zig");
    _ = @import("matrix.zig");
    _ = @import("motion.zig");
    _ = @import("orbit.zig");
    _ = @import("part.zig");
    _ = @import("picture.zig");
    _ = @import("place.zig");
    _ = @import("planks.zig");
    _ = @import("quaternion.zig");
    _ = rider;
    _ = @import("road.zig");
    _ = @import("road3d.zig");
    _ = @import("spring.zig");
    _ = sprite_;
    _ = @import("table.zig");
    _ = @import("triangle.zig");
    _ = @import("turn.zig");
    _ = @import("vector.zig");
    _ = @import("wave.zig");
}
