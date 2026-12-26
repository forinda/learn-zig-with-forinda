//! gfx: the mathematics of drawing and motion. Step 41: blur and sharpen.
//! `zig build run` blurs the photo and sharpens it. `zig build run -- blur photo.ppm 5` does it with a photo of your own,
//! five pixels to each side, and there's also `sharpen`. `zig build run -- move` slides a table of weights over the photo,
//! until you press Ctrl+C.

const std = @import("std");
const coins = @import("coins.zig");
const Color = @import("color.zig").Color;
const filter = @import("filter.zig");
const half = @import("half.zig");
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
    const Mode = enum { all, blur, sharpen, move };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("blur, sharpen or move, and then a PPM file\n");
    const photo = if (args.len > 2) load(init, args[2]) catch |e|
        return out.print("{s} can't be read: {t}\n", .{ args[2], e }) else try coins.photo(arena, 1, 0.12);

    switch (mode) {
        .all => try all(init, out, photo),
        .blur, .sharpen => {
            const radius = std.fmt.parseInt(usize, if (args.len > 3) args[3] else "2", 10) catch 0;
            if (radius == 0 or radius > 100) return out.writeAll("the last one should be a number from 1 to 100\n");
            const new = try (if (mode == .blur) blurred(arena, photo, radius) else sharpened(arena, photo, radius, 1.5));
            try finish(init, out, new, if (mode == .blur) "blur.ppm" else "sharpen.ppm");
        },
        .move => try move(init, out, photo),
    }
}

// #region colors
fn blurred(arena: std.mem.Allocator, photo: Picture, radius: usize) !Picture {
    var three = try filter.planes(arena, photo);
    for (&three) |*plane| plane.* = try filter.blur(arena, plane.*, radius);
    return filter.together(arena, three);
}

fn sharpened(arena: std.mem.Allocator, photo: Picture, radius: usize, more: f32) !Picture {
    var three = try filter.planes(arena, photo);
    for (&three) |*plane| plane.* = try filter.sharpen(arena, plane.*, radius, more);
    return filter.together(arena, three);
}
// #endregion colors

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

/// How far the numbers of an even piece of the table are from their middle, on average: the noise.
fn noise(photo: Picture) f32 {
    var sum: f32 = 0;
    var off: f32 = 0;
    for (0..2) |round| for (24..32) |y| for (4..12) |x| {
        const n: f32 = @floatFromInt(photo.colors[y * photo.width + x].g);
        if (round == 0) sum += n / 64 else off += @abs(n - sum) / 64;
    };
    return off;
}

fn all(init: std.process.Init, out: *std.Io.Writer, photo: Picture) !void {
    const arena = init.arena.allocator();
    // #region print
    const soft = try blurred(arena, photo, 2);
    const sharp = try sharpened(arena, soft, 2, 1.5);
    const corner: picture_.Pixel = .{ .x = 24, .y = 21 };
    var pieces: [3]Picture = undefined;
    for (&pieces, [_]Picture{ photo, soft, sharp }) |*piece, whole| piece.* = (try photo_.crop(arena, whole, corner, 25, 38)).?;
    try half.show(try beside(arena, try beside(arena, pieces[0], pieces[1]), pieces[2]), out);
    try out.writeAll("the photo, blurred, and then sharpened again\n\n");
    try out.print("noise on the table: {d:.1}, blurred {d:.1}, sharpened {d:.1}\n\n", .{ noise(photo), noise(soft), noise(sharp) });

    try out.writeAll("radius   one pass   two passes\n");
    for ([_]usize{ 1, 2, 5, 20 }) |radius| {
        const side = 2 * radius + 1;
        try out.print("{d:>6}{d:>11}{d:>13}\n", .{ radius, side * side, 2 * side });
    }
    // #endregion print
}

// #region move
/// The table of weights slides over a piece of the photo, and behind it the new picture appears. First it blurs, and then
/// it sharpens.
fn move(init: std.process.Init, out: *std.Io.Writer, photo: Picture) !void {
    const arena = init.arena.allocator();
    const width: u31 = @min(photo.width, 39);
    const height: u31 = @min(photo.height, 40);
    const corner: picture_.Pixel = .{ .x = (photo.width - width) / 2, .y = (photo.height - height) / 2 };
    const piece = (try photo_.crop(arena, photo, corner, width, height)).?;
    const three = try filter.planes(arena, piece);
    const white: Color = .{ .r = 255, .g = 255, .b = 255 };

    try out.writeAll("\x1b[2J");
    while (true) for ([_]filter.Weights{ filter.blur3, filter.sharpen3 }, [_][]const u8{ "blur   ", "sharpen" }) |weights, name| {
        // Each round has memory of its own.
        var memory: std.heap.ArenaAllocator = .init(init.gpa);
        defer memory.deinit();
        const round = memory.allocator();
        var changed: [3]filter.Plane = undefined;
        for (&changed, three) |*new, old| new.* = try filter.filter(round, old, weights);
        const new = try filter.together(round, changed);
        const now = try round.dupe(Color, piece.colors);
        const pixels = now.len;
        var i: usize = 0;
        while (i < pixels + 200) : (i += 7) {
            const done = @min(i, pixels);
            @memcpy(now[0..done], new.colors[0..done]);
            const shown: Picture = .{ .width = width, .height = height, .colors = try round.dupe(Color, now) };
            // A frame around the nine pixels that are added up right now.
            if (done < pixels) for (0..9) |k| if (k != 4) shown.set(.{
                .x = @as(i32, @intCast(done % width + k % 3)) - 1,
                .y = @as(i32, @intCast(done / width + k / 3)) - 1,
            }, white);
            try out.writeAll("\x1b[H");
            try half.show(try beside(round, piece, shown), out);
            try out.print("{s}", .{name});
            try out.flush();
            try init.io.sleep(.fromMilliseconds(20), .awake);
        }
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
    _ = @import("geometry.zig");
    _ = @import("editor.zig");
    _ = @import("fill.zig");
    _ = @import("film.zig");
    _ = filter;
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
