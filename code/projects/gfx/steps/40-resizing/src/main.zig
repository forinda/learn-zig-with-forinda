//! gfx: the mathematics of drawing and motion. Step 40: resizing.
//! `zig build run` makes a piece of the photo larger, and fine stripes smaller, each in two ways. `zig build run --
//! size photo.ppm 200` makes a photo of your own 200 pixels wide. `zig build run -- move` zooms in and out, until you
//! press Ctrl+C.

const std = @import("std");
const coins = @import("coins.zig");
const Color = @import("color.zig").Color;
const half = @import("half.zig");
const light = @import("light.zig");
const photo_ = @import("photo.zig");
const picture_ = @import("picture.zig");
const Picture = picture_.Picture;
const resize = @import("resize.zig");

const black: Color = .{ .r = 0, .g = 0, .b = 0 };

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};
    const arena = init.arena.allocator();

    const args = try init.minimal.args.toSlice(arena);
    const Mode = enum { all, size, move };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("size or move, and then a PPM file\n");
    const photo = if (args.len > 2) load(init, args[2]) catch |e|
        return out.print("{s} can't be read: {t}\n", .{ args[2], e }) else try coins.photo(arena, 1, 0.12);

    switch (mode) {
        .all => try all(init, out, photo),
        .size => {
            const wide = std.fmt.parseInt(u31, if (args.len > 3) args[3] else "80", 10) catch 0;
            if (wide == 0 or wide > 10_000) return out.writeAll("the width should be a number from 1 to 10000\n");
            try finish(init, out, try sized(arena, photo, wide), "size.ppm");
        },
        .move => try move(init, out, photo),
    }
}

// #region sized
/// As wide as this, and as high as it has to be, so that a circle stays a circle.
fn sized(arena: std.mem.Allocator, picture: Picture, wide: u31) !Picture {
    const high: u31 = @intCast(@max((@as(u64, picture.height) * wide + picture.width / 2) / picture.width, 1));
    // Smaller: the average of all. Larger: something in between.
    if (wide < picture.width) return resize.average(arena, picture, wide, high);
    return resize.between(arena, picture, wide, high);
}
// #endregion sized

// #region load
fn load(init: std.process.Init, path: []const u8) !Picture {
    const arena = init.arena.allocator();
    const bytes = try std.Io.Dir.cwd().readFileAlloc(init.io, path, arena, .limited(1 << 29));
    return photo_.read(arena, bytes);
}

/// Shows it, and saves it.
fn finish(init: std.process.Init, out: *std.Io.Writer, picture: Picture, name: []const u8) !void {
    try half.show(try small(init.arena.allocator(), picture), out);
    const file = try std.Io.Dir.cwd().createFile(init.io, name, .{});
    defer file.close(init.io);
    var buffer: [4096]u8 = undefined;
    var writer = file.writer(init.io, &buffer);
    try picture.save(&writer.interface);
    try writer.interface.flush();
    try out.print("{s}: {d} x {d}\n", .{ name, picture.width, picture.height });
}

/// At most 80 columns wide, for the terminal.
fn small(arena: std.mem.Allocator, picture: Picture) !Picture {
    return if (picture.width <= 80) picture else sized(arena, picture, 80);
}
// #endregion load

/// Two pictures of the same height, side by side.
fn beside(arena: std.mem.Allocator, a: Picture, b: Picture) !Picture {
    const both: Picture = try .init(arena, a.width + 2 + b.width, a.height, black);
    for (0..a.height) |y| {
        const row = both.colors[y * both.width ..][0..both.width];
        @memcpy(row[0..a.width], a.colors[y * a.width ..][0..a.width]);
        @memcpy(row[a.width + 2 ..], b.colors[y * b.width ..][0..b.width]);
    }
    return both;
}

/// Rings around the middle, finer and finer towards the edge.
fn rings(arena: std.mem.Allocator, size: u31) !Picture {
    const picture: Picture = try .init(arena, size, size, black);
    const middle = @as(f32, @floatFromInt(size)) / 2;
    for (picture.colors, 0..) |*color, i| {
        const x = @as(f32, @floatFromInt(i % size)) + 0.5 - middle;
        const y = @as(f32, @floatFromInt(i / size)) + 0.5 - middle;
        const n = light.numberFor(0.5 + 0.5 * @cos((x * x + y * y) * 1.4 / middle));
        color.* = .{ .r = n, .g = n, .b = n };
    }
    return picture;
}

fn all(init: std.process.Init, out: *std.Io.Writer, photo: Picture) !void {
    const arena = init.arena.allocator();
    // #region print
    const piece = (try photo_.crop(arena, photo, .{ .x = 26, .y = 41 }, 13, 13)).?;
    try half.show(try beside(arena, try resize.nearest(arena, piece, 39, 39), try resize.between(arena, piece, 39, 39)), out);
    try out.writeAll("13 pixels become 39: the nearest one, and something in between\n\n");

    const fine = try rings(arena, 156);
    try half.show(try beside(arena, try resize.nearest(arena, fine, 39, 39), try resize.average(arena, fine, 39, 39)), out);
    try out.writeAll("156 pixels become 39: the nearest one, and the average of all\n");
    // #endregion print
}

// #region move
/// Zooms in on the photo and out again: the nearest pixel on the left, and something in between on the right.
fn move(init: std.process.Init, out: *std.Io.Writer, photo: Picture) !void {
    try out.writeAll("\x1b[2J");
    var time: f32 = 0;
    while (true) : (time += 0.04) {
        // Each frame uses the memory of the one before.
        var memory: std.heap.ArenaAllocator = .init(init.gpa);
        defer memory.deinit();
        const arena = memory.allocator();
        const least = @min(photo.width, photo.height);
        const wide: u31 = @intFromFloat(@as(f32, @floatFromInt(least)) * (0.55 + 0.45 * @cos(time)));
        const corner: picture_.Pixel = .{ .x = (photo.width - wide) / 2, .y = (photo.height - wide) / 2 };
        const piece = (try photo_.crop(arena, photo, corner, wide, wide)).?;
        try out.writeAll("\x1b[H");
        try half.show(try beside(arena, try resize.nearest(arena, piece, 39, 39), try resize.between(arena, piece, 39, 39)), out);
        try out.print("{d} pixels become 39   ", .{wide});
        try out.flush();
        try init.io.sleep(.fromMilliseconds(40), .awake);
    }
}
// #endregion move

test {
    _ = @import("angle.zig");
    _ = @import("art.zig");
    _ = @import("ball.zig");
    _ = @import("bird.zig");
    _ = @import("blend.zig");
    _ = @import("bounce.zig");
    _ = @import("camera.zig");
    _ = @import("canvas.zig");
    _ = @import("chase.zig");
    _ = @import("circle.zig");
    _ = coins;
    _ = @import("color.zig");
    _ = @import("cube.zig");
    _ = @import("depth.zig");
    _ = @import("direction.zig");
    _ = @import("ease.zig");
    _ = @import("geometry.zig");
    _ = @import("editor.zig");
    _ = @import("fill.zig");
    _ = @import("film.zig");
    _ = half;
    _ = @import("hills.zig");
    _ = @import("history.zig");
    _ = @import("hit.zig");
    _ = @import("hue.zig");
    _ = @import("keys.zig");
    _ = @import("lamp.zig");
    _ = @import("levels.zig");
    _ = light;
    _ = @import("line.zig");
    _ = @import("matrix.zig");
    _ = @import("motion.zig");
    _ = @import("orbit.zig");
    _ = @import("part.zig");
    _ = photo_;
    _ = picture_;
    _ = @import("place.zig");
    _ = @import("planks.zig");
    _ = @import("quaternion.zig");
    _ = resize;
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
