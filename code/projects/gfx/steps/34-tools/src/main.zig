//! gfx: the mathematics of drawing and motion. Step 34: lines, boxes, circles, a bucket and a mirror.
//! `zig build run -- draw` starts the editor for pixel art, in a window of at least 80 x 24 characters. `zig build run`
//! types a house into it and shows what comes out, and `zig build run -- move` lets you watch that, until you press
//! Ctrl+C.

const std = @import("std");
const Color = @import("color.zig").Color;
const editor_ = @import("editor.zig");
const Editor = editor_.Editor;
const half = @import("half.zig");
const keys_ = @import("keys.zig");
const Picture = @import("picture.zig").Picture;
const rider = @import("rider.zig");
const screen_ = @import("screen.zig");
const Screen = screen_.Screen;
const sprite_ = @import("sprite.zig");
const Sprite = sprite_.Sprite;

const black: Color = .{ .r = 0, .g = 0, .b = 0 };

// #region house
/// A house, typed: `<`, `>`, `^` and `v` stand for the arrows.
const house =
    "1" ++ "vvvvvvvv>>>" ++ "b" ++ "vvvvvv>>>>>>>>> " ++ // the walls
    "^^^^^^<<<<<<<<<<" ++ "m" ++ "l" ++ "^^^^^^>>>>> " ++ // the roof, both halves at once
    "vvv" ++ "3f" ++ "vvvvv" ++ "6f" ++ // paint for both
    "m" ++ "vvvv" ++ "3b" ++ "^^> " ++ // the door
    "m" ++ ">>^" ++ "5c" ++ "> " ++ "<f"; // two windows, in the mirror
// #endregion house

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const sprite: Sprite = try .init(init.gpa, 16, 16);
    defer sprite.deinit(init.gpa);
    const screen: Screen = try .init(init.gpa, 80, 24, black);
    defer screen.deinit(init.gpa);
    var editor: Editor = try .init(init.gpa, sprite, rider.palette);
    defer editor.deinit(init.gpa);

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len == 2 and std.mem.eql(u8, args[1], "draw")) return edit(init.io, out, &editor, screen);
    if (args.len == 2 and std.mem.eql(u8, args[1], "move")) return move(init.io, out, &editor, screen);

    // #region print
    for (house) |c| editor.press(editor_.keyOf(c));
    const picture: Picture = try .init(init.gpa, sprite.width, sprite.height, .{ .r = 150, .g = 195, .b = 240 });
    defer picture.deinit(init.gpa);
    sprite.stamp(rider.palette, picture, .{ .x = 0, .y = 0 });
    try half.show(picture, out);
    try sprite.write(out);
    var painted: usize = 0;
    for (sprite.marks) |mark| painted += @intFromBool(mark != sprite_.clear);
    try out.print("{d} keys for {d} pixels\n", .{ house.len, painted });
    // #endregion print
}

// #region edit
/// The editor, until you press q.
fn edit(io: std.Io, out: *std.Io.Writer, editor: *Editor, screen: Screen) !void {
    const stdin: std.Io.File = .stdin();
    const raw = keys_.RawMode.enter(stdin) catch return out.writeAll("draw needs a terminal\n");
    defer raw.leave(stdin);
    try out.writeAll(screen_.enter);
    defer out.writeAll(screen_.leave) catch {};

    var decoder: keys_.KeyDecoder = .{};
    while (!editor.done) {
        var buffer: [16]keys_.Key = undefined;
        const pressed = try keys_.readKeys(stdin, &decoder, &buffer);
        for (pressed) |key| editor.press(key);
        // Nothing after an Escape: it was the key itself, and not the start of an arrow.
        if (pressed.len == 0) for (decoder.flush(&buffer)) |key| editor.press(key);
        editor.draw(screen);
        _ = try screen.flush(out);
        try out.flush();
        try io.sleep(.fromMilliseconds(15), .awake);
    }
}
// #endregion edit

// #region move
/// Watch the house being drawn, again and again, until you press Ctrl+C.
fn move(io: std.Io, out: *std.Io.Writer, editor: *Editor, screen: Screen) !void {
    try out.writeAll("\x1b[2J");
    while (true) {
        @memset(editor.sprite.marks, '.');
        editor.cursor = .{ .x = 0, .y = 0 };
        for (house) |c| {
            editor.press(editor_.keyOf(c));
            editor.draw(screen);
            _ = try screen.flush(out);
            try out.flush();
            try io.sleep(.fromMilliseconds(120), .awake);
        }
        try io.sleep(.fromMilliseconds(1000), .awake);
    }
}
// #endregion move

test {
    _ = @import("angle.zig");
    _ = @import("ball.zig");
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
    _ = half;
    _ = @import("hills.zig");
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
