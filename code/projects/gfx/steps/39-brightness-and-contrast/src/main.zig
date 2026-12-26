//! gfx: the mathematics of drawing and motion. Step 39: brightness and contrast.
//! `zig build run` counts the numbers in a dull photo and makes it better. `zig build run -- stretch photo.ppm` does that
//! with a photo of your own, and there's also `even` and `split`. `zig build run -- move` moves the cut between dark and
//! bright through all numbers, until you press Ctrl+C.

const std = @import("std");
const coins = @import("coins.zig");
const Color = @import("color.zig").Color;
const half = @import("half.zig");
const levels = @import("levels.zig");
const photo_ = @import("photo.zig");
const picture_ = @import("picture.zig");
const Picture = picture_.Picture;

const black: Color = .{ .r = 0, .g = 0, .b = 0 };

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};
    const arena = init.arena.allocator();

    const args = try init.minimal.args.toSlice(arena);
    const Mode = enum { all, stretch, even, split, move };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("stretch, even, split or move, and then a PPM file\n");
    const photo = if (args.len > 2) load(init, args[2]) catch |e|
        return out.print("{s} can't be read: {t}\n", .{ args[2], e }) else try coins.photo(arena, 1, 0.12);

    if (mode == .all) return all(init, out, photo);
    if (mode == .move) return move(init, out, photo);
    const counts = levels.count(try levels.numbers(arena, photo));
    switch (mode) {
        .stretch => levels.apply(levels.stretch(counts), photo),
        .even => levels.apply(levels.evenOut(counts), photo),
        else => {
            photo_.makeGray(photo);
            levels.apply(levels.blackAndWhite(levels.split(counts)), photo);
        },
    }
    try finish(init, out, photo, try std.fmt.allocPrint(arena, "{t}.ppm", .{mode}));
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

/// The numbers in 32 groups of eight, as bars. `mark` is a number to point at.
fn bars(out: *std.Io.Writer, counts: levels.Counts, mark: ?u8) !void {
    var groups: [32]u32 = @splat(0);
    for (counts, 0..) |some, n| groups[n / 8] += some;
    const most = std.mem.max(u32, &groups);
    for (0..6) |line| {
        for (groups) |some| {
            // How much of this line the bar fills, in eighths.
            const high = some * 48 / @max(most, 1);
            const fill = std.math.clamp(@as(i32, @intCast(high)) - 8 * (5 - @as(i32, @intCast(line))), 0, 8);
            try out.writeAll(([_][]const u8{ " ", "▁", "▂", "▃", "▄", "▅", "▆", "▇", "█" })[@intCast(fill)]);
        }
        try out.writeAll("\n");
    }
    for (0..32) |i| try out.writeAll(if (mark != null and mark.? / 8 == i) "^" else "-");
    try out.writeAll("\n");
}

/// As through a dirty window: all numbers lie close together.
fn makeDull(picture: Picture) void {
    for (picture.colors) |*c| c.* = .{ .r = 90 + c.r / 4, .g = 90 + c.g / 4, .b = 90 + c.b / 4 };
}

fn all(init: std.process.Init, out: *std.Io.Writer, photo: Picture) !void {
    const arena = init.arena.allocator();
    // #region print
    makeDull(photo);
    const counts = levels.count(try levels.numbers(arena, photo));
    try out.writeAll("dull\n");
    try bars(out, counts, null);

    levels.apply(levels.stretch(counts), photo);
    try half.show(photo, out);
    const better = levels.count(try levels.numbers(arena, photo));
    const cut = levels.split(better);
    try out.print("\nstretched, and the best cut is at {d}\n", .{cut});
    try bars(out, better, cut);

    photo_.makeGray(photo);
    levels.apply(levels.blackAndWhite(cut), photo);
    try half.show(photo, out);
    // #endregion print
}

// #region move
/// The cut goes up through all numbers, and down again.
fn move(init: std.process.Init, out: *std.Io.Writer, photo: Picture) !void {
    const arena = init.arena.allocator();
    const gray = try small(arena, photo);
    photo_.makeGray(gray);
    const counts = levels.count(try levels.numbers(arena, gray));
    const now: Picture = try .init(arena, gray.width, gray.height, black);
    try out.writeAll("\x1b[2J");
    var time: usize = 0;
    while (true) : (time += 3) {
        const at: u8 = @intCast(@min(time % 510, 510 - time % 510));
        @memcpy(now.colors, gray.colors);
        levels.apply(levels.blackAndWhite(at), now);
        try out.writeAll("\x1b[H");
        try half.show(now, out);
        try bars(out, counts, at);
        try out.print("cut at {d}, and the best is {d}   ", .{ at, levels.split(counts) });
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
    _ = levels;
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
