//! gfx: the mathematics of drawing and motion. Step 36: frames.
//! `zig build run -- draw` starts the editor for pixel art, in a window of at least 80 x 24 characters, and `bird` starts
//! it with a bird that flaps its wings. `zig build run` shows its frames, and `zig build run -- move` lets it fly, until
//! you press Ctrl+C.

const std = @import("std");
const Color = @import("color.zig").Color;
const editor_ = @import("editor.zig");
const Editor = editor_.Editor;
const bird = @import("bird.zig");
const film_ = @import("film.zig");
const Film = film_.Film;
const half = @import("half.zig");
const keys_ = @import("keys.zig");
const Picture = @import("picture.zig").Picture;
const rider = @import("rider.zig");
const screen_ = @import("screen.zig");
const Screen = screen_.Screen;
const sprite_ = @import("sprite.zig");
const Sprite = sprite_.Sprite;

const sky: Color = .{ .r = 150, .g = 195, .b = 240 };
const black: Color = .{ .r = 0, .g = 0, .b = 0 };

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const what = if (args.len == 2) args[1] else "";
    // Eight frames, and with `bird` the first three are drawn already.
    const film: Film = if (std.mem.eql(u8, what, "draw")) try .init(init.gpa, 16, 16, 8) else try bird.film(init.gpa, 8);
    defer film.deinit(init.gpa);
    const screen: Screen = try .init(init.gpa, 80, 24, black);
    defer screen.deinit(init.gpa);
    if (std.mem.eql(u8, what, "move")) return move(init, out, film, screen);
    if (std.mem.eql(u8, what, "draw") or std.mem.eql(u8, what, "bird")) return edit(init, out, film, screen);

    // #region print
    const picture: Picture = try .init(init.gpa, 3 * 16 + 4, 16, sky);
    defer picture.deinit(init.gpa);
    for (0..film.count()) |i| film.frame(i).stamp(bird.palette, picture, .{ .x = 18 * @as(i32, @intCast(i)), .y = 0 });
    try half.show(picture, out);

    try out.writeAll("\nmilliseconds    ");
    for (0..9) |i| try out.print("{d:>5}", .{i * 100});
    for ([_]film_.Loop{ .round, .back_and_forth }) |loop| {
        try out.print("\n{s:<16}", .{@tagName(loop)});
        for (0..9) |i| try out.print("{d:>5}", .{film_.frameAt(loop, film.count(), 100, i * 100) + 1});
    }
    try out.writeAll("\n");
    // #endregion print
}

// #region edit
/// The editor, until you press q.
fn edit(init: std.process.Init, out: *std.Io.Writer, film: Film, screen: Screen) !void {
    var editor: Editor = try .init(init.gpa, film, bird.palette);
    defer editor.deinit(init.gpa);
    const stdin: std.Io.File = .stdin();
    const raw = keys_.RawMode.enter(stdin) catch return out.writeAll("draw needs a terminal\n");
    defer raw.leave(stdin);
    try out.writeAll(screen_.enter);
    defer out.writeAll(screen_.leave) catch {};

    var decoder: keys_.KeyDecoder = .{};
    const start: std.Io.Timestamp = .now(init.io, .awake);
    while (!editor.done) {
        var buffer: [16]keys_.Key = undefined;
        const pressed = try keys_.readKeys(stdin, &decoder, &buffer);
        for (pressed) |key| try editor.press(init.gpa, key);
        // Nothing after an Escape: it was the key itself, and not the start of an arrow.
        if (pressed.len == 0) for (decoder.flush(&buffer)) |key| try editor.press(init.gpa, key);
        editor.now = @intCast(start.durationTo(.now(init.io, .awake)).toMilliseconds());
        editor.draw(screen);
        _ = try screen.flush(out);
        try out.flush();
        try init.io.sleep(.fromMilliseconds(15), .awake);
    }
}
// #endregion edit

// #region move
/// The bird flies across, over and over, until you press Ctrl+C.
fn move(init: std.process.Init, out: *std.Io.Writer, film: Film, screen: Screen) !void {
    const picture: Picture = try .init(init.gpa, 80, 40, sky);
    defer picture.deinit(init.gpa);
    try out.writeAll("\x1b[2J");
    const start: std.Io.Timestamp = .now(init.io, .awake);
    while (true) {
        const now: u64 = @intCast(start.durationTo(.now(init.io, .awake)).toMilliseconds());
        @memset(picture.colors, sky);
        // Two clocks: one for the wings, and one for the way.
        const frame = film_.frameAt(.back_and_forth, film.count(), 90, now);
        const along: i32 = @intCast(now / 40 % (80 + 16));
        film.frame(frame).stamp(bird.palette, picture, .{ .x = along - 16, .y = 12 });

        screen.clear(black);
        screen.picture(0, 0, picture);
        _ = try screen.flush(out);
        try out.flush();
        try init.io.sleep(.fromMilliseconds(20), .awake);
    }
}
// #endregion move

test {
    _ = @import("angle.zig");
    _ = @import("ball.zig");
    _ = bird;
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
    _ = editor_;
    _ = @import("fill.zig");
    _ = film_;
    _ = half;
    _ = @import("hills.zig");
    _ = @import("history.zig");
    _ = @import("hit.zig");
    _ = @import("hue.zig");
    _ = keys_;
    _ = @import("lamp.zig");
    _ = @import("light.zig");
    _ = @import("line.zig");
    _ = @import("matrix.zig");
    _ = @import("motion.zig");
    _ = @import("orbit.zig");
    _ = @import("part.zig");
    _ = @import("picture.zig");
    _ = @import("place.zig");
    _ = @import("planks.zig");
    _ = @import("quaternion.zig");
    _ = @import("rider.zig");
    _ = @import("road.zig");
    _ = @import("road3d.zig");
    _ = screen_;
    _ = @import("shapes.zig");
    _ = @import("spring.zig");
    _ = sprite_;
    _ = @import("table.zig");
    _ = @import("triangle.zig");
    _ = @import("turn.zig");
    _ = @import("vector.zig");
    _ = @import("wave.zig");
}
