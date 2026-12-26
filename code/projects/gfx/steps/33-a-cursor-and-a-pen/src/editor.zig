//! The editor for pixel art: what each key does, and how it looks.

const std = @import("std");
const Color = @import("color.zig").Color;
const Key = @import("keys.zig").Key;
const light = @import("light.zig");
const picture_ = @import("picture.zig");
const Picture = picture_.Picture;
const Pixel = picture_.Pixel;
const Screen = @import("screen.zig").Screen;
const sprite_ = @import("sprite.zig");
const Palette = sprite_.Palette;
const Sprite = sprite_.Sprite;

// #region editor
pub const Editor = struct {
    sprite: Sprite,
    palette: Palette,
    cursor: Pixel = .{ .x = 0, .y = 0 },
    /// The colour you paint with.
    mark: u8,
    /// Down, the pen paints wherever the cursor goes.
    pen_down: bool = false,
    done: bool = false,

    pub fn press(editor: *Editor, key: Key) void {
        switch (key) {
            .left => editor.step(-1, 0),
            .right => editor.step(1, 0),
            .up => editor.step(0, -1),
            .down => editor.step(0, 1),
            .escape => {},
            .char => |c| switch (c) {
                ' ' => editor.paint(),
                'p' => {
                    editor.pen_down = !editor.pen_down;
                    if (editor.pen_down) editor.paint();
                },
                // Take the colour that's under the cursor.
                'i' => editor.mark = editor.sprite.at(editor.cursor).?.*,
                '0' => editor.mark = sprite_.clear,
                '1'...'9' => if (c - '1' < editor.palette.marks.len) {
                    editor.mark = editor.palette.marks[c - '1'];
                },
                'q', ctrl_c => editor.done = true,
                else => {},
            },
        }
    }

    const ctrl_c = 3;

    /// One pixel on, and never over the edge.
    fn step(editor: *Editor, x: i32, y: i32) void {
        const to: Pixel = .{ .x = editor.cursor.x + x, .y = editor.cursor.y + y };
        if (editor.sprite.at(to) == null) return;
        editor.cursor = to;
        if (editor.pen_down) editor.paint();
    }

    fn paint(editor: *Editor) void {
        editor.sprite.at(editor.cursor).?.* = editor.mark;
    }
    // #endregion editor

    // #region draw
    /// The picture, each pixel two characters wide, and beside it the picture at its real size and the colours.
    pub fn draw(editor: Editor, screen: Screen) void {
        screen.clear(back);
        for (editor.sprite.marks, 0..) |mark, i| {
            const x = i % editor.sprite.width;
            const y = i / editor.sprite.width;
            const color = editor.palette.colorOf(mark) orelse chequers[(x + y) % 2];
            const here = x == editor.cursor.x and y == editor.cursor.y;
            for ([_]u8{ '[', ']' }, 0..) |bracket, k| screen.set(2 + 2 * x + k, 1 + y, .{
                .top = if (here) readableOn(color) else color,
                .bottom = color,
                .text = if (here) bracket else 0,
            });
        }

        const side = 2 * @as(usize, editor.sprite.width) + 5;
        for (0..editor.sprite.height / 2) |line| for (0..editor.sprite.width) |x| {
            const above = editor.sprite.marks[2 * line * editor.sprite.width + x];
            const below = editor.sprite.marks[(2 * line + 1) * editor.sprite.width + x];
            screen.set(side + x, 1 + line, .{
                .top = editor.palette.colorOf(above) orelse chequers[0],
                .bottom = editor.palette.colorOf(below) orelse chequers[0],
            });
        };

        const colors = 2 + @as(usize, editor.sprite.height) / 2;
        for (0..editor.palette.marks.len + 1) |i| {
            const mark = if (i == 0) sprite_.clear else editor.palette.marks[i - 1];
            const line = colors + i;
            const picked = mark == editor.mark;
            screen.write(side, line, if (picked) ">" else " ", bright, back);
            screen.write(side + 2, line, &.{'0' + @as(u8, @intCast(i))}, if (picked) bright else dim, back);
            for (0..4) |k| {
                const color = editor.palette.colorOf(mark) orelse chequers[k / 2];
                screen.set(side + 4 + k, line, .{ .top = color, .bottom = color });
            }
        }

        const bottom = 2 + @max(@as(usize, editor.sprite.height), colors + editor.palette.marks.len);
        screen.write(2, bottom, if (editor.pen_down) "pen down" else "pen up", bright, back);
        screen.write(2, bottom + 1, "arrows move  space paints  p pen  i takes a colour  q quits", dim, back);
    }
    // #endregion draw
};

const back: Color = .{ .r = 24, .g = 28, .b = 38 };
const bright: Color = .{ .r = 235, .g = 235, .b = 230 };
const dim: Color = .{ .r = 140, .g = 145, .b = 160 };
const chequers = [2]Color{ .{ .r = 52, .g = 57, .b = 70 }, .{ .r = 44, .g = 48, .b = 60 } };

/// Black or white, whichever you can read on this colour.
fn readableOn(color: Color) Color {
    const amount = 0.2126 * light.amount(color.r) + 0.7152 * light.amount(color.g) + 0.0722 * light.amount(color.b);
    return if (amount > 0.18) .{ .r = 0, .g = 0, .b = 0 } else .{ .r = 255, .g = 255, .b = 255 };
}

// #region test
const two: Palette = .{ .marks = "rw", .colors = &.{ .{ .r = 230, .g = 60, .b = 50 }, .{ .r = 255, .g = 255, .b = 255 } } };

/// Types `keys` into an empty picture of 4 x 3 pixels. `<`, `>`, `^` and `v` stand for the arrows.
fn expectTyped(keys: []const u8, expected: []const u8) !void {
    const gpa = std.testing.allocator;
    const sprite: Sprite = try .init(gpa, 4, 3);
    defer sprite.deinit(gpa);
    var editor: Editor = .{ .sprite = sprite, .palette = two, .mark = 'r' };
    for (keys) |c| editor.press(keyOf(c));
    var buffer: [64]u8 = undefined;
    var out: std.Io.Writer = .fixed(&buffer);
    try sprite.write(&out);
    try std.testing.expectEqualStrings(expected, out.buffered());
}

pub fn keyOf(c: u8) Key {
    return switch (c) {
        '<' => .left,
        '>' => .right,
        '^' => .up,
        'v' => .down,
        else => .{ .char = c },
    };
}

test "space paints one pixel, and moving doesn't" {
    try expectTyped(" >>v ", "r...\n..r.\n....\n");
}

test "with the pen down, the cursor leaves a line" {
    try expectTyped("p>>vvp>", "rrr.\n..r.\n..r.\n");
}

test "the cursor stops at the edge" {
    try expectTyped("<<^^ >>>>>>vvvvv2 ", "r...\n....\n...w\n");
}

test "0 paints with nothing, and i takes a colour" {
    // Three red ones, the middle one cleared again, and then red from the left one put into the row below.
    try expectTyped("p>>p<0 <iv ", "r.r.\nr...\n....\n");
}

test "a key that moves the cursor changes only a few cells" {
    const gpa = std.testing.allocator;
    const sprite: Sprite = try .init(gpa, 16, 16);
    defer sprite.deinit(gpa);
    const screen: Screen = try .init(gpa, 80, 24, back);
    defer screen.deinit(gpa);
    var editor: Editor = .{ .sprite = sprite, .palette = two, .mark = 'r' };
    var out: std.Io.Writer.Discarding = .init(&.{});
    editor.draw(screen);
    try std.testing.expectEqual(80 * 24, try screen.flush(&out.writer));
    editor.draw(screen);
    try std.testing.expectEqual(0, try screen.flush(&out.writer));
    // Two characters where it was, and two where it is.
    editor.press(.right);
    editor.draw(screen);
    try std.testing.expectEqual(4, try screen.flush(&out.writer));
}
// #endregion test
