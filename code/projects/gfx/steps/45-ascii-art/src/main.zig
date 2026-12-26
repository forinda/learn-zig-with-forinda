//! gfx: the mathematics of drawing and motion. Step 45: ASCII art.
//! `zig build run` draws the photo in letters. `zig build run -- dark photo.ppm 100` does it with a photo of your own, in
//! 100 columns, and `paper` instead of `dark` is for black letters on white. `zig build run -- move` turns a ring in the
//! light, until you press Ctrl+C.

const std = @import("std");
const ascii = @import("ascii.zig");
const coins = @import("coins.zig");
const donut = @import("donut.zig");
const photo_ = @import("photo.zig");
const picture_ = @import("picture.zig");
const Picture = picture_.Picture;

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};
    const arena = init.arena.allocator();

    const args = try init.minimal.args.toSlice(arena);
    const Mode = enum { dark, paper, move };
    const mode = if (args.len < 2) Mode.dark else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("dark, paper or move, and then a PPM file and how many columns\n");
    if (mode == .move) return move(init, out);

    const photo = if (args.len > 2) load(init, args[2]) catch |e|
        return out.print("{s} can't be read: {t}\n", .{ args[2], e }) else try coins.photo(arena, 4, 0.05);
    const columns = std.fmt.parseInt(u31, if (args.len > 3) args[3] else "72", 10) catch 0;
    if (columns == 0 or columns > 1000) return out.writeAll("the last one should be a number from 1 to 1000\n");
    try ascii.draw(arena, photo, columns, if (mode == .paper) .paper else .dark, out);
}

// #region load
fn load(init: std.process.Init, path: []const u8) !Picture {
    const arena = init.arena.allocator();
    const bytes = try std.Io.Dir.cwd().readFileAlloc(init.io, path, arena, .limited(1 << 29));
    return photo_.read(arena, bytes);
}

// #region move
/// Turns the ring, both ways at once, until you press Ctrl+C.
fn move(init: std.process.Init, out: *std.Io.Writer) !void {
    try out.writeAll("\x1b[2J");
    var time: f32 = 0;
    while (true) : (time += 0.04) {
        try out.writeAll("\x1b[H");
        for (donut.draw(time, time * 0.4)) |line| try out.print("{s}\n", .{line});
        try out.flush();
        try init.io.sleep(.fromMilliseconds(40), .awake);
    }
}
// #endregion move

test {
    _ = @import("angle.zig");
    _ = @import("art.zig");
    _ = ascii;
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
    _ = donut;
    _ = @import("ease.zig");
    _ = @import("edges.zig");
    _ = @import("editor.zig");
    _ = @import("few.zig");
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
    _ = @import("resize.zig");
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
