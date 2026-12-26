//! gfx: the mathematics of drawing and motion. Step 33: a cursor and a pen.
//! `zig build run -- draw` starts the editor for pixel art, in a window of at least 80 x 24 characters. `zig build run`
//! types a few keys into it and shows what comes out, and `zig build run -- move` lets you watch that, until you press
//! Ctrl+C.

const std = @import("std");
const Color = @import("color.zig").Color;
const editor_ = @import("editor.zig");
const Editor = editor_.Editor;
const keys_ = @import("keys.zig");
const rider = @import("rider.zig");
const screen_ = @import("screen.zig");
const Screen = screen_.Screen;
const Sprite = @import("sprite.zig").Sprite;

const black: Color = .{ .r = 0, .g = 0, .b = 0 };

/// A heart, typed: `<`, `>`, `^` and `v` stand for the arrows.
const heart = "3vvvvvvvvvvvvv>>>>>>>>p" ++ "<^<^<^<^<^<^" ++ "^^^>^>>>v>v>" ++ ">^>^>>>v>vvv" ++ "v<v<v<v<v<v<" ++ "p";

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const sprite: Sprite = try .init(init.gpa, 16, 16);
    defer sprite.deinit(init.gpa);
    const screen: Screen = try .init(init.gpa, 80, 24, black);
    defer screen.deinit(init.gpa);
    var editor: Editor = .{ .sprite = sprite, .palette = rider.palette, .mark = 'r' };

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len == 2 and std.mem.eql(u8, args[1], "draw")) return edit(init.io, out, &editor, screen);
    if (args.len == 2 and std.mem.eql(u8, args[1], "move")) return move(init.io, out, &editor, screen);

    // #region print
    var sent: std.Io.Writer.Discarding = .init(&.{});
    try out.writeAll("                  cells  bytes\n");
    for ([_][]const u8{ "", "", ">", "p" }, [_][]const u8{ "the first frame", "nothing pressed", "one to the right", "the pen goes down" }) |typed, what| {
        for (typed) |c| editor.press(editor_.keyOf(c));
        editor.draw(screen);
        const before = sent.fullCount();
        const cells = try screen.flush(&sent.writer);
        try out.print("{s:<17} {d:>5}  {d:>5}\n", .{ what, cells, sent.fullCount() - before });
    }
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
        for (try keys_.readKeys(stdin, &decoder, &buffer)) |key| editor.press(key);
        editor.draw(screen);
        _ = try screen.flush(out);
        try out.flush();
        try io.sleep(.fromMilliseconds(15), .awake);
    }
}
// #endregion edit

// #region move
/// Watch the heart being drawn, again and again, until you press Ctrl+C.
fn move(io: std.Io, out: *std.Io.Writer, editor: *Editor, screen: Screen) !void {
    try out.writeAll("\x1b[2J");
    while (true) {
        @memset(editor.sprite.marks, '.');
        editor.cursor = .{ .x = 0, .y = 0 };
        for (heart) |c| {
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
    _ = @import("half.zig");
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
    _ = @import("spring.zig");
    _ = @import("sprite.zig");
    _ = @import("table.zig");
    _ = @import("triangle.zig");
    _ = @import("turn.zig");
    _ = @import("vector.zig");
    _ = @import("wave.zig");
}
