//! The editor for pixel art: what each key does, and how it looks.

const std = @import("std");
const Color = @import("color.zig").Color;
const History = @import("history.zig").History;
const Key = @import("keys.zig").Key;
const light = @import("light.zig");
const picture_ = @import("picture.zig");
const Picture = picture_.Picture;
const Pixel = picture_.Pixel;
const Screen = @import("screen.zig").Screen;
const shapes = @import("shapes.zig");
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
    /// On, everything is painted on the other half of the picture too, as in a mirror.
    mirror: bool = false,
    /// The shape you're about to draw, and where it starts.
    shape: ?struct { kind: shapes.Kind, from: Pixel } = null,
    /// The picture with that shape in it, to look at before it's painted.
    preview: Sprite,
    /// For the bucket.
    waiting: []Pixel,
    history: History = .{},
    /// The picture as it was after the last step.
    saved: []u8,
    done: bool = false,

    pub fn init(gpa: std.mem.Allocator, sprite: Sprite, palette: Palette) !Editor {
        const preview: Sprite = try .init(gpa, sprite.width, sprite.height);
        errdefer preview.deinit(gpa);
        const saved = try gpa.dupe(u8, sprite.marks);
        errdefer gpa.free(saved);
        return .{
            .sprite = sprite,
            .palette = palette,
            .mark = palette.marks[0],
            .preview = preview,
            .waiting = try gpa.alloc(Pixel, sprite.marks.len),
            .saved = saved,
        };
    }

    /// The sprite isn't the editor's own, so it stays.
    pub fn deinit(editor: *Editor, gpa: std.mem.Allocator) void {
        editor.history.deinit(gpa);
        gpa.free(editor.saved);
        editor.preview.deinit(gpa);
        gpa.free(editor.waiting);
    }

    pub fn press(editor: *Editor, gpa: std.mem.Allocator, key: Key) !void {
        switch (key) {
            .char => |c| if (c == 'u' or c == 'r') {
                try editor.keep(gpa); // a line that isn't finished yet
                editor.pen_down = false;
                editor.shape = null;
                if (c == 'u') editor.history.undo(editor.sprite) else editor.history.redo(editor.sprite);
                @memcpy(editor.saved, editor.sprite.marks);
                return;
            },
            else => {},
        }
        editor.act(key);
        // All that the pen does until it's lifted is one step.
        if (!editor.pen_down) try editor.keep(gpa);
    }

    /// Whatever changed since the last step is a step.
    fn keep(editor: *Editor, gpa: std.mem.Allocator) !void {
        try editor.history.record(gpa, editor.saved, editor.sprite.marks);
        @memcpy(editor.saved, editor.sprite.marks);
    }

    fn act(editor: *Editor, key: Key) void {
        switch (key) {
            .left => editor.step(-1, 0),
            .right => editor.step(1, 0),
            .up => editor.step(0, -1),
            .down => editor.step(0, 1),
            .escape => editor.shape = null,
            .char => |c| switch (c) {
                ' ' => if (editor.shape) |shape| {
                    editor.drawShape(editor.sprite, shape.kind, shape.from);
                    editor.shape = null;
                } else editor.paint(),
                'l' => editor.start(.line),
                'b' => editor.start(.box),
                'c' => editor.start(.circle),
                'f' => {
                    shapes.pour(editor.sprite, editor.cursor, editor.mark, editor.waiting);
                    if (editor.mirror) shapes.pour(editor.sprite, editor.mirrored(editor.cursor), editor.mark, editor.waiting);
                },
                'm' => editor.mirror = !editor.mirror,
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
        editor.drawShape(editor.sprite, .line, editor.cursor);
    }

    /// Another shape keeps the place where the first one started.
    fn start(editor: *Editor, kind: shapes.Kind) void {
        const from = if (editor.shape) |shape| shape.from else editor.cursor;
        editor.shape = .{ .kind = kind, .from = from };
        editor.pen_down = false;
    }

    /// From `from` to the cursor.
    fn drawShape(editor: Editor, sprite: Sprite, kind: shapes.Kind, from: Pixel) void {
        shapes.draw(sprite, kind, from, editor.cursor, editor.mark);
        if (editor.mirror) shapes.draw(sprite, kind, editor.mirrored(from), editor.mirrored(editor.cursor), editor.mark);
    }

    fn mirrored(editor: Editor, p: Pixel) Pixel {
        return .{ .x = editor.sprite.width - 1 - p.x, .y = p.y };
    }
    // #endregion editor

    // #region draw
    /// The picture, each pixel two characters wide, and beside it the picture at its real size and the colours.
    pub fn draw(editor: Editor, screen: Screen) void {
        screen.clear(back);
        const sprite = editor.preview;
        @memcpy(sprite.marks, editor.sprite.marks);
        if (editor.shape) |shape| editor.drawShape(sprite, shape.kind, shape.from);

        for (sprite.marks, 0..) |mark, i| {
            const x = i % sprite.width;
            const y = i / sprite.width;
            const color = editor.palette.colorOf(mark) orelse chequers[(x + y) % 2];
            const here = x == editor.cursor.x and y == editor.cursor.y;
            for ([_]u8{ '[', ']' }, 0..) |bracket, k| screen.set(2 + 2 * x + k, 1 + y, .{
                .top = if (here) readableOn(color) else color,
                .bottom = color,
                .text = if (here) bracket else 0,
            });
        }

        const side = 2 * @as(usize, sprite.width) + 5;
        for (0..sprite.height / 2) |line| for (0..sprite.width) |x| {
            const above = sprite.marks[2 * line * sprite.width + x];
            const below = sprite.marks[(2 * line + 1) * sprite.width + x];
            screen.set(side + x, 1 + line, .{
                .top = editor.palette.colorOf(above) orelse chequers[0],
                .bottom = editor.palette.colorOf(below) orelse chequers[0],
            });
        };

        const colors = 2 + @as(usize, sprite.height) / 2;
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

        const bottom = 2 + @max(@as(usize, sprite.height), colors + editor.palette.marks.len);
        const what = if (editor.shape) |shape| @tagName(shape.kind) else if (editor.pen_down) "pen down" else "pen up";
        screen.write(2, bottom, what, bright, back);
        if (editor.mirror) screen.write(12, bottom, "mirror", bright, back);
        var buffer: [32]u8 = undefined;
        const steps = std.fmt.bufPrint(&buffer, "step {d} of {d}", .{ editor.history.done, editor.history.ends.items.len }) catch "";
        screen.write(22, bottom, steps, dim, back);
        screen.write(2, bottom + 1, "arrows move  space paints  p pen  l line  b box  c circle", dim, back);
        screen.write(2, bottom + 2, "f fill  m mirror  i takes a colour  u undo  r redo  esc stops  q quits", dim, back);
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

/// Types `keys` into an empty picture of 4 x 3 pixels. `<`, `>`, `^` and `v` stand for the arrows, and `~` for Escape.
fn expectTyped(keys: []const u8, expected: []const u8) !void {
    try expectTypedInto(4, 3, keys, expected);
}

fn expectTypedInto(width: u31, height: u31, keys: []const u8, expected: []const u8) !void {
    const gpa = std.testing.allocator;
    const sprite: Sprite = try .init(gpa, width, height);
    defer sprite.deinit(gpa);
    var editor: Editor = try .init(gpa, sprite, two);
    defer editor.deinit(gpa);
    for (keys) |c| try editor.press(gpa, keyOf(c));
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
        '~' => .escape,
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

test "a box from here to there, and Escape forgets it" {
    try expectTyped("b>>>vv ", "rrrr\nr..r\nrrrr\n");
    try expectTyped("b>>>vv~2 ", "....\n....\n...w\n");
}

test "another shape keeps the start" {
    try expectTyped("b>>vvl ", "r...\n.r..\n..r.\n");
}

test "a circle, filled" {
    try expectTypedInto(7, 7, ">>>vvvc>> <<2f", ".......\n..rrr..\n.rwwwr.\n.rwwwr.\n.rwwwr.\n..rrr..\n.......\n");
}

test "in the mirror, everything happens twice" {
    try expectTyped("mp>vp", "rrrr\n.rr.\n....\n");
    try expectTyped("ml>vv 2^^f", "rwwr\nrwwr\n.rr.\n");
}

test "u takes back a whole line of the pen, and r draws it again" {
    try expectTyped(" >>p>vvp" ++ "u", "r...\n....\n....\n");
    try expectTyped(" >>p>vvp" ++ "uur", "r...\n....\n....\n");
    try expectTyped(" >>p>vvp" ++ "uurr", "r.rr\n...r\n...r\n");
    // Also if the pen is still down.
    try expectTyped(" >>p>vv" ++ "u", "r...\n....\n....\n");
}

test "whatever you type, u brings you back to the empty picture, and r to the last one" {
    const gpa = std.testing.allocator;
    var random: std.Random.DefaultPrng = .init(35);
    const keys = "<>^v<>^v  pppfmlbc0123i~ur";
    for (0..50) |_| {
        const sprite: Sprite = try .init(gpa, 9, 7);
        defer sprite.deinit(gpa);
        var editor: Editor = try .init(gpa, sprite, two);
        defer editor.deinit(gpa);
        for (0..200) |_| try editor.press(gpa, keyOf(keys[random.random().uintLessThan(usize, keys.len)]));
        // Lift the pen, and go to the newest step.
        while (editor.pen_down or editor.history.done < editor.history.ends.items.len) {
            try editor.press(gpa, keyOf(if (editor.pen_down) 'p' else 'r'));
        }

        const last = try gpa.dupe(u8, sprite.marks);
        defer gpa.free(last);
        const steps = editor.history.ends.items.len;
        for (0..steps) |_| try editor.press(gpa, keyOf('u'));
        for (sprite.marks) |mark| try std.testing.expectEqual(sprite_.clear, mark);
        for (0..steps) |_| try editor.press(gpa, keyOf('r'));
        try std.testing.expectEqualStrings(last, sprite.marks);
    }
}

test "a key that moves the cursor changes only a few cells" {
    const gpa = std.testing.allocator;
    const sprite: Sprite = try .init(gpa, 16, 16);
    defer sprite.deinit(gpa);
    const screen: Screen = try .init(gpa, 80, 24, back);
    defer screen.deinit(gpa);
    var editor: Editor = try .init(gpa, sprite, two);
    defer editor.deinit(gpa);
    var out: std.Io.Writer.Discarding = .init(&.{});
    editor.draw(screen);
    try std.testing.expectEqual(80 * 24, try screen.flush(&out.writer));
    editor.draw(screen);
    try std.testing.expectEqual(0, try screen.flush(&out.writer));
    // Two characters where it was, and two where it is.
    try editor.press(gpa, .right);
    editor.draw(screen);
    try std.testing.expectEqual(4, try screen.flush(&out.writer));
}
// #endregion test
