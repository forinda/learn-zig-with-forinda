//! gfx: the mathematics of drawing and motion. Step 35: undo.
//! `zig build run -- draw` starts the editor for pixel art, in a window of at least 80 x 24 characters. `zig build run`
//! types a house into it and takes some of it back, and `zig build run -- move` goes back and forth, until you press
//! Ctrl+C.

const std = @import("std");
const Color = @import("color.zig").Color;
const editor_ = @import("editor.zig");
const Editor = editor_.Editor;
const half = @import("half.zig");
const history_ = @import("history.zig");
const Change = history_.Change;
const keys_ = @import("keys.zig");
const Picture = @import("picture.zig").Picture;
const rider = @import("rider.zig");
const screen_ = @import("screen.zig");
const Screen = screen_.Screen;
const sprite_ = @import("sprite.zig");
const Sprite = sprite_.Sprite;

const sky: Color = .{ .r = 150, .g = 195, .b = 240 };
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
    if (args.len == 2 and std.mem.eql(u8, args[1], "draw")) return edit(init, out, &editor, screen);
    if (args.len == 2 and std.mem.eql(u8, args[1], "move")) return move(init, out, &editor, screen);

    // #region print
    for (house) |c| try editor.press(init.gpa, editor_.keyOf(c));
    const history = editor.history;
    const steps = history.ends.items.len;
    try out.print("a house of {d} steps and {d} changes\n\n", .{ steps, history.changes.items.len });
    try out.writeAll("to keep them    16 x 16   64 x 64\n");
    try out.print("as pictures     {d:>7}   {d:>7}  bytes\n", .{ steps * 16 * 16, steps * 64 * 64 });
    const bytes = history.changes.items.len * @sizeOf(Change) + steps * @sizeOf(usize);
    try out.print("as changes      {d:>7}   {d:>7}  bytes\n\n", .{ bytes, bytes });

    const picture: Picture = try .init(init.gpa, sprite.width, sprite.height, sky);
    defer picture.deinit(init.gpa);
    for (0..3) |_| {
        @memset(picture.colors, sky);
        sprite.stamp(rider.palette, picture, .{ .x = 0, .y = 0 });
        try half.show(picture, out);
        try out.print("step {d} of {d}\n\n", .{ editor.history.done, steps });
        for (0..3) |_| try editor.press(init.gpa, editor_.keyOf('u'));
    }
    // #endregion print
}

// #region edit
/// The editor, until you press q.
fn edit(init: std.process.Init, out: *std.Io.Writer, editor: *Editor, screen: Screen) !void {
    const stdin: std.Io.File = .stdin();
    const raw = keys_.RawMode.enter(stdin) catch return out.writeAll("draw needs a terminal\n");
    defer raw.leave(stdin);
    try out.writeAll(screen_.enter);
    defer out.writeAll(screen_.leave) catch {};

    var decoder: keys_.KeyDecoder = .{};
    while (!editor.done) {
        var buffer: [16]keys_.Key = undefined;
        const pressed = try keys_.readKeys(stdin, &decoder, &buffer);
        for (pressed) |key| try editor.press(init.gpa, key);
        // Nothing after an Escape: it was the key itself, and not the start of an arrow.
        if (pressed.len == 0) for (decoder.flush(&buffer)) |key| try editor.press(init.gpa, key);
        editor.draw(screen);
        _ = try screen.flush(out);
        try out.flush();
        try init.io.sleep(.fromMilliseconds(15), .awake);
    }
}
// #endregion edit

// #region move
/// Goes back to the empty picture, step by step, and forth again, until you press Ctrl+C.
fn move(init: std.process.Init, out: *std.Io.Writer, editor: *Editor, screen: Screen) !void {
    for (house) |c| try editor.press(init.gpa, editor_.keyOf(c));
    const steps = editor.history.ends.items.len;
    try out.writeAll("\x1b[2J");
    while (true) for ("ur") |c| for (0..steps + 1) |i| {
        // The first time only shows it, and rests a little.
        if (i > 0) try editor.press(init.gpa, editor_.keyOf(c));
        editor.draw(screen);
        _ = try screen.flush(out);
        try out.flush();
        try init.io.sleep(.fromMilliseconds(if (i == 0) 800 else 300), .awake);
    };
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
    _ = history_;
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
