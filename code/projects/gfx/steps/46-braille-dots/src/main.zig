//! gfx: the mathematics of drawing and motion. Step 46: braille dots.
//! `zig build run` draws a knot of two waves and the photo in dots. `zig build run -- photo photo.ppm 100` draws a photo
//! of your own, 100 columns wide. `zig build run -- move` turns the knot, until you press Ctrl+C.

const std = @import("std");
const coins = @import("coins.zig");
const Color = @import("color.zig").Color;
const dots = @import("dots.zig");
const Dots = dots.Dots;
const few = @import("few.zig");
const levels = @import("levels.zig");
const photo_ = @import("photo.zig");
const picture_ = @import("picture.zig");
const Picture = picture_.Picture;
const resize = @import("resize.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};
    const arena = init.arena.allocator();

    const args = try init.minimal.args.toSlice(arena);
    const Mode = enum { all, photo, move };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("photo or move, and then a PPM file and how many columns\n");
    if (mode == .move) return move(init, out);

    const photo = if (args.len > 2) load(init, args[2]) catch |e|
        return out.print("{s} can't be read: {t}\n", .{ args[2], e }) else try coins.photo(arena, 4, 0.05);
    const columns = std.fmt.parseInt(u31, if (args.len > 3) args[3] else "60", 10) catch 0;
    if (columns == 0 or columns > 1000) return out.writeAll("the last one should be a number from 1 to 1000\n");
    if (mode == .all) {
        const sheet: Dots = try .init(arena, 30, 12);
        dots.knot(sheet, 3, 2, 0.6);
        try sheet.show(out);
        try out.writeByte('\n');
    }
    try inDots(arena, photo, columns, out);
}

// #region photo
/// Two dots for each column, and as many rows as it takes. Then only black and white, with the rest passed on.
fn inDots(arena: std.mem.Allocator, photo: Picture, columns: u31, out: *std.Io.Writer) !void {
    const wide = 2 * columns;
    const high: u31 = @intCast(@max((@as(u64, photo.height) * wide + photo.width / 2) / photo.width, 1));
    const small = try resize.average(arena, photo, wide, high);
    photo_.makeGray(small);
    levels.apply(levels.stretch(levels.count(try levels.numbers(arena, small))), small);
    const two = [_]Color{ .{ .r = 0, .g = 0, .b = 0 }, .{ .r = 255, .g = 255, .b = 255 } };
    const sheet = try dots.ofPicture(arena, try few.dither(arena, small, &two));
    try sheet.show(out);
}
// #endregion photo

// #region load
fn load(init: std.process.Init, path: []const u8) !Picture {
    const arena = init.arena.allocator();
    const bytes = try std.Io.Dir.cwd().readFileAlloc(init.io, path, arena, .limited(1 << 29));
    return photo_.read(arena, bytes);
}

// #region move
/// Lets one of the two waves run ahead of the other, until you press Ctrl+C.
fn move(init: std.process.Init, out: *std.Io.Writer) !void {
    const sheet: Dots = try .init(init.arena.allocator(), 40, 18);
    try out.writeAll("\x1b[2J");
    var ahead: f32 = 0;
    while (true) : (ahead += 0.03) {
        sheet.clear();
        dots.knot(sheet, 3, 2, ahead);
        try out.writeAll("\x1b[H");
        try sheet.show(out);
        try out.flush();
        try init.io.sleep(.fromMilliseconds(40), .awake);
    }
}
// #endregion move

test {
    _ = @import("angle.zig");
    _ = @import("art.zig");
    _ = @import("ascii.zig");
    _ = @import("ball.zig");
    _ = @import("bird.zig");
    _ = @import("blend.zig");
    _ = @import("blobs.zig");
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
    _ = @import("donut.zig");
    _ = dots;
    _ = @import("ease.zig");
    _ = @import("edges.zig");
    _ = @import("editor.zig");
    _ = few;
    _ = @import("fill.zig");
    _ = @import("film.zig");
    _ = @import("filter.zig");
    _ = @import("geometry.zig");
    _ = @import("half.zig");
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
