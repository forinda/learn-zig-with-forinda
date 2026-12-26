//! gfx: the mathematics of drawing and motion. Step 42: edges.
//! `zig build run` finds the edges in the photo, step by step. `zig build run -- edges photo.ppm` finds them in a photo of
//! your own. `zig build run -- move` turns the two thresholds down and up, until you press Ctrl+C.

const std = @import("std");
const coins = @import("coins.zig");
const Color = @import("color.zig").Color;
const edges = @import("edges.zig");
const filter = @import("filter.zig");
const half = @import("half.zig");
const Tone = @import("hue.zig").Tone;
const light = @import("light.zig");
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
    const Mode = enum { all, edges, move };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("edges or move, and then a PPM file\n");
    const photo = if (args.len > 2) load(init, args[2]) catch |e|
        return out.print("{s} can't be read: {t}\n", .{ args[2], e }) else try coins.photo(arena, 1, 0.12);

    switch (mode) {
        .all => try all(init, out, photo),
        .edges => try finish(init, out, try drawn(arena, photo, try edges.find(arena, photo, 2, 0.15, 0.4)), "edges.ppm"),
        .move => try move(init, out, photo),
    }
}

/// White lines on black.
fn drawn(arena: std.mem.Allocator, photo: Picture, edge: []const bool) !Picture {
    const picture: Picture = try .init(arena, photo.width, photo.height, black);
    for (picture.colors, edge) |*color, is| if (is) {
        color.* = white;
    };
    return picture;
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

/// The steepness as light, and the direction as a hue.
fn colored(arena: std.mem.Allocator, slope: edges.Slope, steep: filter.Plane) !Picture {
    const picture: Picture = try .init(arena, @intCast(steep.width), @intCast(steep.height), black);
    for (picture.colors, steep.values, slope.right.values, slope.down.values) |*color, value, x, y| {
        if (value < 0.05) continue;
        const way = std.math.atan2(y, x) * 180 / std.math.pi;
        const tone: Tone = .{ .lightness = 0.75, .strength = 0.15, .hue = @mod(way, 360) };
        color.* = light.mix(black, tone.toColor(), @min(value, 1));
    }
    return picture;
}

fn all(init: std.process.Init, out: *std.Io.Writer, photo: Picture) !void {
    const arena = init.arena.allocator();
    // #region print
    const soft = try filter.blur(arena, try edges.gray(arena, photo), 2);
    const slope: edges.Slope = try .of(arena, soft);
    const steep = try slope.steepness(arena);
    const ridges = try edges.thin(arena, slope, steep);
    const edge = try edges.follow(arena, ridges, 0.15, 0.4);

    for ([_]Picture{
        try colored(arena, slope, steep), try colored(arena, slope, ridges), try drawn(arena, photo, edge),
    }, [_][]const u8{ "how steep, and which way", "only the ridges", "only the lines that begin strong" }) |picture, name| {
        try half.show(try small(arena, picture), out);
        var some: usize = 0;
        for (picture.colors) |color| some += @intFromBool(!std.meta.eql(color, black));
        try out.print("{s}: {d} pixels\n\n", .{ name, some });
    }
    // #endregion print
}

// #region move
/// Both thresholds go down until everything counts as an edge, and up again until nothing does.
fn move(init: std.process.Init, out: *std.Io.Writer, photo: Picture) !void {
    const arena = init.arena.allocator();
    const picture = try small(arena, photo);
    const soft = try filter.blur(arena, try edges.gray(arena, picture), 1);
    const slope: edges.Slope = try .of(arena, soft);
    const ridges = try edges.thin(arena, slope, try slope.steepness(arena));

    try out.writeAll("\x1b[2J");
    var time: f32 = 0;
    while (true) : (time += 0.03) {
        var memory: std.heap.ArenaAllocator = .init(init.gpa);
        defer memory.deinit();
        const high = 0.02 * std.math.pow(f32, 100, 0.5 + 0.5 * @cos(time));
        const edge = try edges.follow(memory.allocator(), ridges, high * 0.4, high);
        try out.writeAll("\x1b[H");
        try half.show(try drawn(memory.allocator(), picture, edge), out);
        try out.print("begins at {d:.2}, goes on at {d:.2}  ", .{ high, high * 0.4 });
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
    _ = edges;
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
