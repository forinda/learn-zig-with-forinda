//! gfx: the mathematics of drawing and motion. Step 31: light and shade, the last step of Drawing.
//! `zig build run` prints how bright a leaning wall is and draws a road over hills, `zig build run -- save hills.ppm`
//! saves a large picture of it, `zig build run -- move` drives along it, and `zig build run -- day` lets the sun go
//! round. Both stop when you press Ctrl+C.

const std = @import("std");
const angle = @import("angle.zig");
const Color = @import("color.zig").Color;
const DepthPicture = @import("depth.zig").DepthPicture;
const hills = @import("hills.zig");
const Lamp = @import("lamp.zig").Lamp;
const light = @import("light.zig");

const width = 48;
const height = 27;
const afternoon = 145;

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len == 3 and std.mem.eql(u8, args[1], "save")) return save(init, args[2]);
    if (args.len == 2 and std.mem.eql(u8, args[1], "move")) return move(init, out, 0.6, 0);
    if (args.len == 2 and std.mem.eql(u8, args[1], "day")) return move(init, out, 0, 2);

    // #region print
    const white: Color = .{ .r = 255, .g = 255, .b = 255 };
    const lamp: Lamp = .{ .way = .{ 0, 1, 0 }, .color = white, .around = .{ .r = 0, .g = 0, .b = 0 } };
    try out.writeAll("lamp above, white wall\nleans  light  colour\n");
    for ([_]f32{ 0, 30, 60, 80, 90, 120 }) |degrees| {
        const a = angle.radians(degrees);
        const color = lamp.on(white, .{ @sin(a), @cos(a), 0 });
        try out.print("{d:>4}°  {d:>5.2}  {f}\n", .{ degrees, light.amount(color.r), color });
    }
    try out.writeAll("\n");

    const deep: DepthPicture = try .init(init.gpa, width, height);
    defer deep.deinit(init.gpa);
    hills.draw(deep, 0, afternoon);
    try deep.picture.show(out);
    // #endregion print
}

// #region save
fn save(init: std.process.Init, path: []const u8) !void {
    const deep: DepthPicture = try .init(init.gpa, 960, 540);
    defer deep.deinit(init.gpa);
    hills.draw(deep, 40, 172);
    const file = try std.Io.Dir.cwd().createFile(init.io, path, .{});
    defer file.close(init.io);
    var buffer: [4096]u8 = undefined;
    var writer = file.writer(init.io, &buffer);
    try deep.picture.save(&writer.interface);
    try writer.interface.flush();
}
// #endregion save

// #region move
/// Drives, or lets the sun go round, until you press Ctrl+C: so many metres and degrees for each frame.
fn move(init: std.process.Init, out: *std.Io.Writer, metres: f32, degrees: f32) !void {
    const deep: DepthPicture = try .init(init.gpa, width, height);
    defer deep.deinit(init.gpa);
    var driven: f32 = 0;
    var sun: f32 = afternoon;
    while (true) {
        hills.draw(deep, driven, sun);
        try deep.picture.show(out);
        try out.flush();
        try init.io.sleep(.fromMilliseconds(40), .awake);
        try out.print("\x1b[{d}A", .{height});
        driven += metres;
        sun = @mod(sun + degrees, 360);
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
    _ = hills;
    _ = @import("hit.zig");
    _ = @import("hue.zig");
    _ = @import("lamp.zig");
    _ = light;
    _ = @import("line.zig");
    _ = @import("matrix.zig");
    _ = @import("motion.zig");
    _ = @import("orbit.zig");
    _ = @import("part.zig");
    _ = @import("picture.zig");
    _ = @import("place.zig");
    _ = @import("planks.zig");
    _ = @import("quaternion.zig");
    _ = @import("road.zig");
    _ = @import("road3d.zig");
    _ = @import("spring.zig");
    _ = @import("table.zig");
    _ = @import("triangle.zig");
    _ = @import("turn.zig");
    _ = @import("vector.zig");
    _ = @import("wave.zig");
}
