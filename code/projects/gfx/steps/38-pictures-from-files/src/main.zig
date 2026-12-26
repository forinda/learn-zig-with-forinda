//! gfx: the mathematics of drawing and motion. Step 38: pictures from files.
//! `zig build run` takes a photo of coins and turns it round. `zig build run -- show photo.ppm` shows a photo of your own
//! in the terminal, and `gray`, `flip` and `turn` change it and save the result. `zig build run -- move` lets a small
//! window wander over the photo, until you press Ctrl+C.

const std = @import("std");
const coins = @import("coins.zig");
const Color = @import("color.zig").Color;
const half = @import("half.zig");
const photo_ = @import("photo.zig");
const picture_ = @import("picture.zig");
const Picture = picture_.Picture;
const screen_ = @import("screen.zig");
const Screen = screen_.Screen;

const black: Color = .{ .r = 0, .g = 0, .b = 0 };

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};
    const arena = init.arena.allocator();

    const args = try init.minimal.args.toSlice(arena);
    const Mode = enum { all, show, gray, flip, turn, move };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("show, gray, flip, turn or move, and then a PPM file\n");
    const photo = if (args.len > 2) load(init, args[2]) catch |e|
        return out.print("{s} can't be read: {t}\n", .{ args[2], e }) else try coins.photo(arena, 1, 0.12);

    switch (mode) {
        .all => try all(init, out, photo),
        .show => try half.show(try small(arena, photo), out),
        .gray => {
            photo_.makeGray(photo);
            try finish(init, out, photo, "gray.ppm");
        },
        .flip => {
            photo_.flip(photo);
            try finish(init, out, photo, "flip.ppm");
        },
        .turn => try finish(init, out, try photo_.turn(arena, photo), "turn.ppm"),
        .move => try move(init, out, photo),
    }
}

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

/// At most 80 columns wide, for the terminal: only one in so many pixels. A later step does this properly.
fn small(arena: std.mem.Allocator, picture: Picture) !Picture {
    const every = (picture.width + 79) / 80;
    const less: Picture = try .init(arena, picture.width / every, @max(picture.height / every, 1), black);
    for (less.colors, 0..) |*color, i| {
        color.* = picture.colors[i / less.width * every * picture.width + i % less.width * every];
    }
    return less;
}
// #endregion load

fn all(init: std.process.Init, out: *std.Io.Writer, photo: Picture) !void {
    const arena = init.arena.allocator();
    // #region print
    try half.show(try small(arena, photo), out);
    const piece = (try photo_.crop(arena, photo, .{ .x = 4, .y = 4 }, 32, 20)).?;
    const turned = try photo_.turn(arena, piece);
    try out.print("the photo: {d} x {d}, a piece: {d} x {d}, turned: {d} x {d}\n\n", .{
        photo.width, photo.height, piece.width, piece.height, turned.width, turned.height,
    });
    try half.show(turned, out);

    try out.writeAll("\n              number   looks\n");
    for ([_]struct { []const u8, Color }{
        .{ "red", .{ .r = 255, .g = 0, .b = 0 } },
        .{ "green", .{ .r = 0, .g = 255, .b = 0 } },
        .{ "blue", .{ .r = 0, .g = 0, .b = 255 } },
        .{ "yellow", .{ .r = 255, .g = 255, .b = 0 } },
    }) |row| {
        const color = row[1];
        const plain = (@as(u32, color.r) + color.g + color.b) / 3;
        try out.print("{s:<14}{d:>6}{d:>8}\n", .{ row[0], plain, photo_.gray(color).r });
    }
    // #endregion print
}

// #region move
/// A window of 24 x 16 pixels wanders over the photo. Outside of it, the photo is grey.
fn move(init: std.process.Init, out: *std.Io.Writer, photo: Picture) !void {
    const arena = init.arena.allocator();
    const color = try small(arena, photo);
    const gray: Picture = .{ .width = color.width, .height = color.height, .colors = try arena.dupe(Color, color.colors) };
    photo_.makeGray(gray);
    const now: Picture = try .init(arena, color.width, color.height, black);
    const screen: Screen = try .init(arena, color.width, (color.height + 1) / 2, black);

    try out.writeAll("\x1b[2J");
    var time: f32 = 0;
    while (true) : (time += 0.03) {
        const left = 0.5 * (1 + @sin(time)) * @as(f32, @floatFromInt(color.width - 24));
        const top = 0.5 * (1 + @cos(1.7 * time)) * @as(f32, @floatFromInt(color.height - 16));
        const x0: usize = @intFromFloat(left);
        const y0: usize = @intFromFloat(top);
        @memcpy(now.colors, gray.colors);
        for (y0..y0 + 16) |y| {
            @memcpy(now.colors[y * now.width + x0 ..][0..24], color.colors[y * now.width + x0 ..][0..24]);
        }
        screen.picture(0, 0, now);
        _ = try screen.flush(out);
        try out.flush();
        try init.io.sleep(.fromMilliseconds(30), .awake);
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
    _ = @import("ride.zig");
    _ = @import("rider.zig");
    _ = @import("road.zig");
    _ = @import("road3d.zig");
    _ = screen_;
    _ = @import("shapes.zig");
    _ = @import("spring.zig");
    _ = @import("sprite.zig");
    _ = @import("table.zig");
    _ = @import("triangle.zig");
    _ = @import("turn.zig");
    _ = @import("vector.zig");
    _ = @import("wave.zig");
}
