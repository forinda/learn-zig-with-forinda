//! gfx: the mathematics of drawing and motion. Step 30: what's in front.
//! `zig build run` draws three planks in every order, `zig build run -- save planks.ppm` saves a large picture of them,
//! `zig build run -- depth depth.ppm` one of how near everything is, and `zig build run -- move` turns them until you
//! press Ctrl+C.

const std = @import("std");
const angle = @import("angle.zig");
const Color = @import("color.zig").Color;
const DepthPicture = @import("depth.zig").DepthPicture;
const light = @import("light.zig");
const planks = @import("planks.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len == 3 and std.mem.eql(u8, args[1], "save")) return save(init, args[2], false);
    if (args.len == 3 and std.mem.eql(u8, args[1], "depth")) return save(init, args[2], true);
    if (args.len == 2 and std.mem.eql(u8, args[1], "move")) return move(init, out);

    // #region print
    const right: DepthPicture = try .init(init.gpa, 200, 200);
    defer right.deinit(init.gpa);
    planks.all(right, 0);

    const painted: DepthPicture = try .init(init.gpa, 200, 200);
    defer painted.deinit(init.gpa);
    const names = [_][]const u8{ "red", "green", "blue" };
    try out.writeAll("order               wrong pixels\n                    painted  with depth\n");
    for ([_][3]usize{ .{ 0, 1, 2 }, .{ 0, 2, 1 }, .{ 1, 0, 2 }, .{ 1, 2, 0 }, .{ 2, 0, 1 }, .{ 2, 1, 0 } }) |order| {
        try out.print("{s:<6}{s:<6}{s:<6}", .{ names[order[0]], names[order[1]], names[order[2]] });
        for ([_]bool{ true, false }, [_]usize{ 9, 12 }) |forgets, width| {
            painted.clear(planks.back);
            for (order) |number| {
                planks.draw(painted, number, 0);
                if (forgets) painted.forget();
            }
            var wrong: usize = 0;
            for (painted.picture.colors, right.picture.colors) |a, b| wrong += @intFromBool(!std.meta.eql(a, b));
            try out.print("{d:>[1]}", .{ wrong, width });
        }
        try out.writeAll("\n");
    }
    try out.writeAll("\n");

    const small: DepthPicture = try .init(init.gpa, 36, 36);
    defer small.deinit(init.gpa);
    planks.all(small, 0);
    try small.picture.show(out);
    // #endregion print
}

// #region save
fn save(init: std.process.Init, path: []const u8, only_depth: bool) !void {
    const deep: DepthPicture = try .init(init.gpa, 800, 800);
    defer deep.deinit(init.gpa);
    planks.all(deep, 0);
    if (only_depth) {
        // The nearest is white, and where there's nothing it's black.
        const least, const most = .{ 1.0 / 12.5, 1.0 / 9.2 };
        for (deep.picture.colors, deep.nearness) |*color, nearness| {
            const grey = light.numberFor(std.math.clamp((nearness - least) / (most - least), 0, 1));
            color.* = .{ .r = grey, .g = grey, .b = grey };
        }
    }
    const file = try std.Io.Dir.cwd().createFile(init.io, path, .{});
    defer file.close(init.io);
    var buffer: [4096]u8 = undefined;
    var writer = file.writer(init.io, &buffer);
    try deep.picture.save(&writer.interface);
    try writer.interface.flush();
}
// #endregion save

// #region move
/// Turns the planks, 3 degrees for each frame, until you press Ctrl+C.
fn move(init: std.process.Init, out: *std.Io.Writer) !void {
    const deep: DepthPicture = try .init(init.gpa, 36, 36);
    defer deep.deinit(init.gpa);
    var degrees: f32 = 0;
    while (true) : (degrees = @mod(degrees + 3, 360)) {
        planks.all(deep, angle.radians(degrees));
        try deep.picture.show(out);
        try out.flush();
        try init.io.sleep(.fromMilliseconds(50), .awake);
        try out.print("\x1b[{d}A", .{deep.picture.height});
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
    _ = planks;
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
