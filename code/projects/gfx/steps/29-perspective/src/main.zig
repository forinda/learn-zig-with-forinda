//! gfx: the mathematics of drawing and motion. Step 29: far things look small.
//! `zig build run` prints how tall a pole looks and draws a road, `zig build run -- save road.ppm` saves a large picture
//! of it, and `zig build run -- move` drives along it until you press Ctrl+C.

const std = @import("std");
const Camera = @import("camera.zig").Camera;
const Color = @import("color.zig").Color;
const Picture = @import("picture.zig").Picture;
const road3d = @import("road3d.zig");

const black: Color = .{ .r = 0, .g = 0, .b = 0 };

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len == 3 and std.mem.eql(u8, args[1], "save")) return save(init, args[2]);
    if (args.len == 2 and std.mem.eql(u8, args[1], "move")) return move(init, out);

    // #region print
    const camera: Camera = .of(960, 540, .{ 0, 1.6, 0 }, 55);
    try out.writeAll("a pole of 5 m\naway  foot in row  tall\n");
    for ([_]f32{ 5, 10, 20, 40, 80 }) |ahead| {
        const top = camera.see(.{ 4, 5, ahead }).?;
        const foot = camera.see(.{ 4, 0, ahead }).?;
        try out.print("{d:>2} m  {d:>11}  {d:>4}\n", .{ ahead, @abs(foot.y), @abs(foot.y - top.y) });
    }
    try out.writeAll("\n");

    const picture: Picture = try .init(init.gpa, 40, 22, black);
    defer picture.deinit(init.gpa);
    road3d.draw(picture, 0);
    try picture.show(out);
    // #endregion print
}

// #region save
fn save(init: std.process.Init, path: []const u8) !void {
    const picture: Picture = try .init(init.gpa, 960, 540, black);
    defer picture.deinit(init.gpa);
    road3d.draw(picture, 70);
    const file = try std.Io.Dir.cwd().createFile(init.io, path, .{});
    defer file.close(init.io);
    var buffer: [4096]u8 = undefined;
    var writer = file.writer(init.io, &buffer);
    try picture.save(&writer.interface);
    try writer.interface.flush();
}
// #endregion save

// #region move
/// Drives along the road at 20 metres a second, until you press Ctrl+C.
fn move(init: std.process.Init, out: *std.Io.Writer) !void {
    const picture: Picture = try .init(init.gpa, 40, 22, black);
    defer picture.deinit(init.gpa);
    var driven: f32 = 0;
    while (true) {
        road3d.draw(picture, driven);
        try picture.show(out);
        try out.flush();
        try init.io.sleep(.fromMilliseconds(40), .awake);
        try out.print("\x1b[{d}A", .{picture.height});
        driven += 0.8;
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
    _ = @import("direction.zig");
    _ = @import("ease.zig");
    _ = @import("geometry.zig");
    _ = @import("fill.zig");
    _ = @import("hit.zig");
    _ = @import("hue.zig");
    _ = @import("light.zig");
    _ = @import("line.zig");
    _ = @import("matrix.zig");
    _ = @import("motion.zig");
    _ = @import("orbit.zig");
    _ = @import("part.zig");
    _ = @import("picture.zig");
    _ = @import("place.zig");
    _ = @import("quaternion.zig");
    _ = @import("road.zig");
    _ = road3d;
    _ = @import("spring.zig");
    _ = @import("table.zig");
    _ = @import("triangle.zig");
    _ = @import("turn.zig");
    _ = @import("vector.zig");
    _ = @import("wave.zig");
}
