//! gfx: the mathematics of drawing and motion. Step 28: filled triangles, with colours that run into each other.
//! `zig build run` draws one, `zig build run -- save wheel.ppm` saves a wheel of colours, and `zig build run -- move`
//! turns a small one until you press Ctrl+C.

const std = @import("std");
const angle = @import("angle.zig");
const circle = @import("circle.zig");
const Color = @import("color.zig").Color;
const fill = @import("fill.zig");
const geometry = @import("geometry.zig");
const picture_ = @import("picture.zig");
const Picture = picture_.Picture;
const Pixel = picture_.Pixel;
const Tone = @import("hue.zig").Tone;

const paper: Color = .{ .r = 23, .g = 33, .b = 55 };

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len == 3 and std.mem.eql(u8, args[1], "save")) return save(init, args[2]);
    if (args.len == 2 and std.mem.eql(u8, args[1], "move")) return move(init, out);

    // #region print
    const picture: Picture = try .init(init.gpa, 25, 14, paper);
    defer picture.deinit(init.gpa);
    fill.triangle(
        picture,
        .{ .at = .{ .x = 12, .y = 0 }, .color = .{ .r = 255, .g = 0, .b = 0 } },
        .{ .at = .{ .x = 24, .y = 13 }, .color = .{ .r = 0, .g = 255, .b = 0 } },
        .{ .at = .{ .x = 0, .y = 13 }, .color = .{ .r = 0, .g = 0, .b = 255 } },
    );
    try picture.show(out);

    try out.writeAll("\ncolumn  colour in row 9\n");
    for ([_]i32{ 4, 8, 12, 16, 20 }) |x| try out.print("{d:>6}  {f}\n", .{ @abs(x), picture.at(.{ .x = x, .y = 9 }).?.* });
    // #endregion print
}

// #region wheel
/// A wheel of triangles that meet in the middle. The middle is a light grey, and each point on the rim has its own hue.
fn wheel(picture: Picture, radius: f32, count: usize, turned: f32) void {
    const middle: fill.Corner = .{
        .at = .{ .x = picture.width / 2, .y = picture.height / 2 },
        .color = (Tone{ .lightness = 0.95, .strength = 0, .hue = 0 }).toColor(),
    };
    for (0..count) |i| fill.triangle(picture, middle, rim(middle.at, radius, i, count, turned), rim(middle.at, radius, i + 1, count, turned));
}

fn rim(middle: Pixel, radius: f32, i: usize, count: usize, turned: f32) fill.Corner {
    const hue = 360 * @as(f32, @floatFromInt(i % count)) / @as(f32, @floatFromInt(count));
    const from: geometry.Point = .{ .x = @floatFromInt(middle.x), .y = @floatFromInt(middle.y) };
    const p = circle.pointAt(from, radius, angle.radians(hue + turned));
    return .{
        .at = .{ .x = @intFromFloat(@round(p.x)), .y = @intFromFloat(@round(p.y)) },
        .color = (Tone{ .lightness = 0.7, .strength = 0.2, .hue = hue }).toColor(),
    };
}
// #endregion wheel

// #region save
fn save(init: std.process.Init, path: []const u8) !void {
    const picture: Picture = try .init(init.gpa, 800, 800, paper);
    defer picture.deinit(init.gpa);
    wheel(picture, 380, 24, 0);
    const file = try std.Io.Dir.cwd().createFile(init.io, path, .{});
    defer file.close(init.io);
    var buffer: [4096]u8 = undefined;
    var writer = file.writer(init.io, &buffer);
    try picture.save(&writer.interface);
    try writer.interface.flush();
}
// #endregion save

// #region move
/// A wheel of six triangles that turns, until you press Ctrl+C.
fn move(init: std.process.Init, out: *std.Io.Writer) !void {
    const size = 25;
    const picture: Picture = try .init(init.gpa, size, size, paper);
    defer picture.deinit(init.gpa);
    var turned: f32 = 0;
    while (true) {
        @memset(picture.colors, paper);
        wheel(picture, 12, 6, turned);
        try picture.show(out);
        try out.flush();
        try init.io.sleep(.fromMilliseconds(50), .awake);
        try out.print("\x1b[{d}A", .{size});
        turned = @mod(turned + 2, 360);
    }
}
// #endregion move

test {
    _ = angle;
    _ = @import("ball.zig");
    _ = @import("blend.zig");
    _ = @import("bounce.zig");
    _ = @import("canvas.zig");
    _ = @import("chase.zig");
    _ = circle;
    _ = @import("color.zig");
    _ = @import("cube.zig");
    _ = @import("direction.zig");
    _ = @import("ease.zig");
    _ = geometry;
    _ = fill;
    _ = @import("hit.zig");
    _ = @import("hue.zig");
    _ = @import("light.zig");
    _ = @import("line.zig");
    _ = @import("matrix.zig");
    _ = @import("motion.zig");
    _ = @import("orbit.zig");
    _ = @import("part.zig");
    _ = picture_;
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
