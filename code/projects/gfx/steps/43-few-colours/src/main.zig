//! gfx: the mathematics of drawing and motion. Step 43: few colours.
//! `zig build run` shows the photo in black and white only, and finds the six colours that suit it best. `zig build run --
//! colors photo.ppm 8` makes a photo of your own of eight colours. `zig build run -- move` goes from two colours to
//! twelve, over and over, until you press Ctrl+C.

const std = @import("std");
const coins = @import("coins.zig");
const Color = @import("color.zig").Color;
const few = @import("few.zig");
const half = @import("half.zig");
const photo_ = @import("photo.zig");
const picture_ = @import("picture.zig");
const Picture = picture_.Picture;
const resize = @import("resize.zig");

const white: Color = .{ .r = 255, .g = 255, .b = 255 };
const black: Color = .{ .r = 0, .g = 0, .b = 0 };

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};
    const arena = init.arena.allocator();

    const args = try init.minimal.args.toSlice(arena);
    const Mode = enum { all, colors, move };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("colors or move, and then a PPM file\n");
    const photo = if (args.len > 2) load(init, args[2]) catch |e|
        return out.print("{s} can't be read: {t}\n", .{ args[2], e }) else try coins.photo(arena, 1, 0.12);

    switch (mode) {
        .all => try all(init, out, photo),
        .colors => {
            const count = std.fmt.parseInt(usize, if (args.len > 3) args[3] else "8", 10) catch 0;
            if (count == 0 or count > 256) return out.writeAll("the last one should be a number from 1 to 256\n");
            try finish(init, out, try withFew(arena, photo, count), "colors.ppm");
        },
        .move => try move(init, out, photo),
    }
}

// #region few
fn withFew(arena: std.mem.Allocator, photo: Picture, count: usize) !Picture {
    const palette = try arena.alloc(Color, count);
    // For choosing the colours, a small copy will do.
    try few.choose(arena, try small(arena, photo), palette);
    return few.dither(arena, photo, palette);
}
// #endregion few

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

fn all(init: std.process.Init, out: *std.Io.Writer, photo: Picture) !void {
    const arena = init.arena.allocator();
    // #region print
    const piece = (try photo_.crop(arena, photo, .{ .x = 0, .y = 0 }, 39, 44)).?;
    const two = [_]Color{ black, white };
    const plain: Picture = try .init(arena, piece.width, piece.height, black);
    for (plain.colors, piece.colors) |*color, was| color.* = two[few.nearest(&two, photo_.gray(was))];
    photo_.makeGray(piece);
    try half.show(try beside(arena, plain, try few.dither(arena, piece, &two)), out);
    try out.writeAll("two colours: the nearest one, and with the rest passed on\n\n");

    var palette: [6]Color = undefined;
    few.guess(photo, &palette);
    var rounds: usize = 1;
    while (try few.round(arena, photo, &palette)) rounds += 1;
    var counts: [6]usize = @splat(0);
    for (photo.colors) |color| counts[few.nearest(&palette, color)] += 1;
    try half.show(try few.dither(arena, photo, &palette), out);
    try out.print("six colours, after {d} rounds\n", .{rounds});
    for (palette, counts) |color, count| {
        try color.paint(out, "      ");
        try out.print("  {f}  {d:>2} of 100 pixels\n", .{ color, (100 * count + photo.colors.len / 2) / photo.colors.len });
    }
    // #endregion print
}

// #region move
/// From two colours to twelve, and from the start again.
fn move(init: std.process.Init, out: *std.Io.Writer, photo: Picture) !void {
    const picture = try small(init.arena.allocator(), photo);
    try out.writeAll("\x1b[2J");
    while (true) for (2..13) |count| {
        var memory: std.heap.ArenaAllocator = .init(init.gpa);
        defer memory.deinit();
        try out.writeAll("\x1b[H");
        try half.show(try withFew(memory.allocator(), picture, count), out);
        try out.print("{d} colours   ", .{count});
        try out.flush();
        try init.io.sleep(.fromMilliseconds(900), .awake);
    };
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
    _ = @import("edges.zig");
    _ = few;
    _ = @import("geometry.zig");
    _ = @import("editor.zig");
    _ = @import("fill.zig");
    _ = @import("film.zig");
    _ = @import("filter.zig");
    _ = half;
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
