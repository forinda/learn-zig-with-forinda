//! gfx: the mathematics of drawing and motion. Step 44: shapes and counting, the last step of Image processing.
//! `zig build run` counts the coins in the photo. `zig build run -- count photo.ppm` counts the things in a photo of your
//! own, on a plain ground. `zig build run -- move` shows how it does that, step by step, until you press Ctrl+C.

const std = @import("std");
const blobs = @import("blobs.zig");
const coins = @import("coins.zig");
const Color = @import("color.zig").Color;
const edges = @import("edges.zig");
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
    const Mode = enum { count, move };
    const mode = if (args.len < 2) Mode.count else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("count or move, and then a PPM file\n");
    const photo = if (args.len > 2) load(init, args[2]) catch |e|
        return out.print("{s} can't be read: {t}\n", .{ args[2], e }) else try coins.photo(arena, 1, 0.12);

    // For counting, more than 320 pixels across only take longer.
    const enough = if (photo.width > 320) try sized(arena, photo, 320) else photo;
    switch (mode) {
        .count => try count(arena, out, enough),
        .move => try move(init, out, enough),
    }
}

// #region report
fn count(arena: std.mem.Allocator, out: *std.Io.Writer, photo: Picture) !void {
    const things = try blobs.things(arena, photo);
    const marked: Picture = .{ .width = photo.width, .height = photo.height, .colors = try arena.dupe(Color, photo.colors) };
    const arm: i32 = @max(photo.width / 40, 1);
    for (things) |thing| {
        const x: i32 = @intFromFloat(@round(thing.x));
        const y: i32 = @intFromFloat(@round(thing.y));
        var k = -arm;
        while (k <= arm) : (k += 1) {
            marked.set(.{ .x = x + k, .y = y }, white);
            marked.set(.{ .x = x, .y = y + k }, white);
        }
    }
    try half.show(try small(arena, marked), out);
    for (things, 1..) |thing, i| {
        const color = photo.at(.{ .x = @intFromFloat(thing.x), .y = @intFromFloat(thing.y) }).?.*;
        try out.print("{d:>2}  ", .{i});
        try color.paint(out, "    ");
        try out.print("  at {d:>3.0}, {d:>3.0}   {d:>4} pixels inside\n", .{ thing.x, thing.y, thing.size });
    }
    try out.print("{d} things\n", .{things.len});
}
// #endregion report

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

/// At most 80 columns wide, for the terminal.
fn small(arena: std.mem.Allocator, picture: Picture) !Picture {
    return if (picture.width <= 80) picture else sized(arena, picture, 80);
}
// #endregion load

// #region move
/// The photo, its outlines, the outlines grown, and then one thing after another.
fn move(init: std.process.Init, out: *std.Io.Writer, photo: Picture) !void {
    const arena = init.arena.allocator();
    const outline: blobs.Mask = .{ .width = photo.width, .on = try edges.find(arena, photo, 2, 0.15, 0.4) };
    const grown = try outline.grown(arena);
    const clean = try (try (try grown.turnedAround(arena)).shrunk(arena)).grown(arena);
    const names = try arena.alloc(u32, clean.on.len);
    const found = try blobs.find(arena, clean, names);

    try out.writeAll("\x1b[2J");
    while (true) {
        try frame(init, out, photo, "the photo", 1200);
        try frame(init, out, try drawn(arena, outline, photo.height), "its outlines", 1200);
        try frame(init, out, try drawn(arena, grown, photo.height), "grown, so that the gaps close", 1200);
        const now = try drawn(arena, grown, photo.height);
        var number: usize = 0;
        for (found, 1..) |blob, name| {
            if (blob.at_edge) continue;
            number += 1;
            for (now.colors, names, photo.colors) |*color, one, was| if (one == name) {
                color.* = was;
            };
            var text: [32]u8 = undefined;
            try frame(init, out, now, try std.fmt.bufPrint(&text, "{d}", .{number}), 300);
        }
        try init.io.sleep(.fromMilliseconds(1500), .awake);
    }
}

fn frame(init: std.process.Init, out: *std.Io.Writer, picture: Picture, text: []const u8, rest: i64) !void {
    try out.writeAll("\x1b[H");
    try half.show(try small(init.arena.allocator(), picture), out);
    try out.print("{s}\x1b[K", .{text});
    try out.flush();
    try init.io.sleep(.fromMilliseconds(rest), .awake);
}

fn drawn(arena: std.mem.Allocator, mask: blobs.Mask, height: u31) !Picture {
    const picture: Picture = try .init(arena, @intCast(mask.width), height, black);
    for (picture.colors, mask.on) |*color, on| if (on) {
        color.* = white;
    };
    return picture;
}
// #endregion move

test {
    _ = @import("angle.zig");
    _ = @import("art.zig");
    _ = @import("ball.zig");
    _ = @import("bird.zig");
    _ = @import("blend.zig");
    _ = blobs;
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
    _ = edges;
    _ = @import("few.zig");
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
