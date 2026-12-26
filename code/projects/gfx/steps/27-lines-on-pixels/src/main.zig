//! gfx: the mathematics of drawing and motion. Step 27: straight lines on pixels, and pictures in files.
//! `zig build run` draws two lines, `zig build run -- save star.ppm` saves a large picture, and `zig build run -- move`
//! turns a line round and round until you press Ctrl+C.

const std = @import("std");
const angle = @import("angle.zig");
const circle = @import("circle.zig");
const Color = @import("color.zig").Color;
const geometry = @import("geometry.zig");
const line = @import("line.zig");
const picture_ = @import("picture.zig");
const Picture = picture_.Picture;
const Pixel = picture_.Pixel;
const Tone = @import("hue.zig").Tone;

const paper: Color = .{ .r = 23, .g = 33, .b = 55 };
const ink: Color = .{ .r = 255, .g = 150, .b = 60 };

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len == 3 and std.mem.eql(u8, args[1], "save")) return save(init, args[2]);
    if (args.len == 2 and std.mem.eql(u8, args[1], "move")) return move(init, out);

    // #region print
    var steps: line.Line = .between(.{ .x = 0, .y = 0 }, .{ .x = 5, .y = 2 });
    try out.writeAll("5 along, 2 down\nx  y  owed\n");
    while (true) {
        const owed = steps.owed;
        const p = steps.next() orelse break;
        try out.print("{d}  {d}  {d}/5\n", .{ p.x, p.y, owed });
    }

    const picture: Picture = try .init(init.gpa, 24, 10, paper);
    defer picture.deinit(init.gpa);
    line.draw(picture, .{ .x = 1, .y = 1 }, .{ .x = 22, .y = 8 }, ink);
    line.draw(picture, .{ .x = 4, .y = 9 }, .{ .x = 8, .y = 0 }, .{ .r = 90, .g = 190, .b = 255 });
    try out.writeAll("\n");
    try picture.show(out);
    // #endregion print
}

// #region star
/// 300 points on a circle, and a line from each to the one with twice its number. The hue goes round with them.
fn star(gpa: std.mem.Allocator) !Picture {
    const picture: Picture = try .init(gpa, 800, 800, paper);
    const count = 300;
    for (0..count) |i| {
        const tone: Tone = .{ .lightness = 0.75, .strength = 0.13, .hue = @as(f32, @floatFromInt(i)) * 360 / count };
        line.draw(picture, spoke(i, count), spoke(2 * i, count), tone.toColor());
    }
    return picture;
}

fn spoke(i: usize, count: f32) Pixel {
    const a = @as(f32, @floatFromInt(i)) * angle.radians(360) / count;
    return pixelAt(circle.pointAt(.{ .x = 400, .y = 400 }, 380, a));
}

fn pixelAt(p: geometry.Point) Pixel {
    return .{ .x = @intFromFloat(@round(p.x)), .y = @intFromFloat(@round(p.y)) };
}
// #endregion star

// #region save
fn save(init: std.process.Init, path: []const u8) !void {
    const picture = try star(init.gpa);
    defer picture.deinit(init.gpa);
    const file = try std.Io.Dir.cwd().createFile(init.io, path, .{});
    defer file.close(init.io);
    var buffer: [4096]u8 = undefined;
    var writer = file.writer(init.io, &buffer);
    try picture.save(&writer.interface);
    try writer.interface.flush();
}
// #endregion save

// #region move
/// A line that turns like the hand of a clock, until you press Ctrl+C.
fn move(init: std.process.Init, out: *std.Io.Writer) !void {
    const size = 21;
    const picture: Picture = try .init(init.gpa, size, size, paper);
    defer picture.deinit(init.gpa);
    const middle: geometry.Point = .{ .x = size / 2, .y = size / 2 };
    var degrees: f32 = 0;
    while (true) {
        @memset(picture.colors, paper);
        line.draw(picture, pixelAt(middle), pixelAt(circle.pointAt(middle, 10, angle.radians(degrees))), ink);
        try picture.show(out);
        try out.flush();
        try init.io.sleep(.fromMilliseconds(50), .awake);
        try out.print("\x1b[{d}A", .{size});
        degrees = @mod(degrees + 2, 360);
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
    _ = @import("hit.zig");
    _ = @import("hue.zig");
    _ = @import("light.zig");
    _ = line;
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
