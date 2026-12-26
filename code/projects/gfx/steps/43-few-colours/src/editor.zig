//! The editor for pixel art: what each key does, and how it looks.

const std = @import("std");
const blend = @import("blend.zig");
const Color = @import("color.zig").Color;
const film_ = @import("film.zig");
const Film = film_.Film;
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
    film: Film,
    /// The frame you're drawing in, and its picture. That's a window onto the film.
    frame: usize = 0,
    sprite: Sprite,
    /// How the film runs, how many milliseconds each frame stays, and what the clock says.
    loop: film_.Loop = .round,
    each: u64 = 150,
    now: u64 = 0,
    /// On, you see the frame before this one shine through.
    onion: bool = true,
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
    /// The whole film as it was after the last step.
    saved: []u8,
    /// Whether something changed since it was saved, and whether `s` was pressed. Saving is up to someone else.
    unsaved: bool = false,
    save: bool = false,
    message: []const u8 = "",
    done: bool = false,

    pub fn init(gpa: std.mem.Allocator, film: Film, palette: Palette) !Editor {
        const sprite = film.frame(0);
        const preview: Sprite = try .init(gpa, sprite.width, sprite.height);
        errdefer preview.deinit(gpa);
        const saved = try gpa.dupe(u8, film.sheet.marks);
        errdefer gpa.free(saved);
        return .{
            .film = film,
            .sprite = sprite,
            .palette = palette,
            .mark = palette.marks[0],
            .preview = preview,
            .waiting = try gpa.alloc(Pixel, sprite.marks.len),
            .saved = saved,
        };
    }

    /// The film isn't the editor's own, so it stays.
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
                const sheet = editor.film.sheet;
                if (c == 'u') editor.history.undo(sheet) else editor.history.redo(sheet);
                // Go to the frame where something changed, or you wouldn't see it.
                if (std.mem.findDiff(u8, editor.saved, sheet.marks)) |i| {
                    editor.show(i / editor.sprite.marks.len);
                    editor.unsaved = true;
                }
                @memcpy(editor.saved, sheet.marks);
                return;
            },
            else => {},
        }
        const asked = std.mem.eql(u8, editor.message, not_saved);
        editor.message = "";
        editor.act(key, asked);
        // All that the pen does until it's lifted is one step.
        if (!editor.pen_down) try editor.keep(gpa);
    }

    /// Whatever changed since the last step is a step.
    fn keep(editor: *Editor, gpa: std.mem.Allocator) !void {
        if (!std.mem.eql(u8, editor.saved, editor.film.sheet.marks)) editor.unsaved = true;
        try editor.history.record(gpa, editor.saved, editor.film.sheet.marks);
        @memcpy(editor.saved, editor.film.sheet.marks);
    }

    /// Another frame. At both ends nothing happens.
    fn show(editor: *Editor, frame: usize) void {
        if (frame >= editor.film.room()) return;
        editor.frame = frame;
        editor.sprite = editor.film.frame(frame);
        editor.pen_down = false;
        editor.shape = null;
    }

    /// `asked`: the question was still there, so the second `q` means it.
    fn act(editor: *Editor, key: Key, asked: bool) void {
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
                ',' => editor.show(editor.frame -| 1),
                '.' => editor.show(editor.frame + 1),
                // The next frame starts as a copy of this one, for whatever was in it.
                'n' => if (editor.frame + 1 < editor.film.room()) {
                    const before = editor.sprite;
                    editor.show(editor.frame + 1);
                    @memcpy(editor.sprite.marks, before.marks);
                },
                'o' => editor.onion = !editor.onion,
                't', '+', '-' => {
                    switch (c) {
                        't' => editor.loop = if (editor.loop == .round) .back_and_forth else .round,
                        '+' => editor.each = @max(editor.each -| 25, 25),
                        else => editor.each = @min(editor.each + 25, 1000),
                    }
                    editor.unsaved = true;
                },
                's' => editor.save = true,
                'q' => if (!editor.unsaved or asked) {
                    editor.done = true;
                } else {
                    editor.message = not_saved;
                },
                ctrl_c => editor.done = true,
                else => {},
            },
        }
    }

    const not_saved = "Not saved yet. s saves, and q once more quits without it.";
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
    /// The picture, each pixel two characters wide, and beside it the film, always running, and the colours.
    pub fn draw(editor: Editor, screen: Screen) void {
        screen.clear(back);
        const sprite = editor.preview;
        @memcpy(sprite.marks, editor.sprite.marks);
        if (editor.shape) |shape| editor.drawShape(sprite, shape.kind, shape.from);

        for (sprite.marks, 0..) |mark, i| {
            const x = i % sprite.width;
            const y = i / sprite.width;
            const color = editor.palette.colorOf(mark) orelse editor.behind(i, chequers[(x + y) % 2]);
            const here = x == editor.cursor.x and y == editor.cursor.y;
            for ([_]u8{ '[', ']' }, 0..) |bracket, k| screen.set(2 + 2 * x + k, 1 + y, .{
                .top = if (here) readableOn(color) else color,
                .bottom = color,
                .text = if (here) bracket else 0,
            });
        }

        const running = editor.film.frame(film_.frameAt(editor.loop, editor.film.count(), editor.each, editor.now));
        const side = 2 * @as(usize, sprite.width) + 5;
        for (0..(sprite.height + 1) / 2) |line| for (0..sprite.width) |x| {
            const above = running.marks[2 * line * sprite.width + x];
            const below = if (2 * line + 1 < sprite.height) running.marks[(2 * line + 1) * sprite.width + x] else sprite_.clear;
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
        const film = std.fmt.bufPrint(&buffer, "frame {d} of {d}", .{ editor.frame + 1, @max(editor.film.count(), editor.frame + 1) }) catch "";
        screen.write(40, bottom, film, bright, back);
        const speed = std.fmt.bufPrint(&buffer, "{d} ms{s}", .{ editor.each, if (editor.loop == .round) "" else ", there and back" }) catch "";
        screen.write(55, bottom, speed, dim, back);
        screen.write(2, bottom + 1, "arrows move  space paints  p pen  l line  b box  c circle", dim, back);
        screen.write(2, bottom + 2, "f fill  m mirror  i takes a colour  u undo  r redo  esc stops  q quits", dim, back);
        screen.write(2, bottom + 3, ", . frames  n copy to next  o onion skin  t there and back  + - speed  s save", dim, back);
        if (editor.message.len > 0) {
            for (0..screen.width) |x| screen.set(x, bottom, .{ .top = back, .bottom = back });
            screen.write(2, bottom, editor.message, bright, back);
        }
    }

    /// Where nothing is painted, the frame before shines through a little.
    fn behind(editor: Editor, i: usize, paper: Color) Color {
        if (!editor.onion or editor.frame == 0) return paper;
        const ghost = editor.palette.colorOf(editor.film.frame(editor.frame - 1).marks[i]) orelse return paper;
        return blend.over(ghost, 0.3, paper);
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
    const film: Film = try .init(gpa, width, height, 3);
    defer film.deinit(gpa);
    var editor: Editor = try .init(gpa, film, two);
    defer editor.deinit(gpa);
    for (keys) |c| try editor.press(gpa, keyOf(c));
    var buffer: [64]u8 = undefined;
    var out: std.Io.Writer = .fixed(&buffer);
    try editor.sprite.write(&out);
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
    const keys = "<>^v<>^v  pppfmlbc0123i~ur,.n";
    for (0..50) |_| {
        const film: Film = try .init(gpa, 9, 7, 3);
        defer film.deinit(gpa);
        const all = film.sheet.marks;
        var editor: Editor = try .init(gpa, film, two);
        defer editor.deinit(gpa);
        for (0..200) |_| try editor.press(gpa, keyOf(keys[random.random().uintLessThan(usize, keys.len)]));
        // Lift the pen, and go to the newest step.
        while (editor.pen_down or editor.history.done < editor.history.ends.items.len) {
            try editor.press(gpa, keyOf(if (editor.pen_down) 'p' else 'r'));
        }

        const last = try gpa.dupe(u8, all);
        defer gpa.free(last);
        const steps = editor.history.ends.items.len;
        for (0..steps) |_| try editor.press(gpa, keyOf('u'));
        for (all) |mark| try std.testing.expectEqual(sprite_.clear, mark);
        for (0..steps) |_| try editor.press(gpa, keyOf('r'));
        try std.testing.expectEqualStrings(last, all);
    }
}

test "n goes on with a copy, and the first frame stays" {
    try expectTyped(" n> ", "rr..\n....\n....\n");
    try expectTyped(" n> ,", "r...\n....\n....\n");
    // Only three frames fit in.
    try expectTyped(" ...... ", "r...\n....\n....\n");
}

test "u goes to the frame where something changes" {
    try expectTyped(" .> ,uv", "....\n....\n....\n");
    try expectTyped(" .> ,uuv ", "....\n.r..\n....\n");
}

test "q asks first, if something isn't saved" {
    const gpa = std.testing.allocator;
    const film: Film = try .init(gpa, 4, 3, 2);
    defer film.deinit(gpa);
    for ([_]struct { []const u8, bool }{
        .{ "q", true }, .{ ">>q", true }, .{ " q", false }, .{ " qq", true }, .{ " q>q", false }, .{ "tq", false },
    }) |case| {
        @memset(film.sheet.marks, sprite_.clear);
        var editor: Editor = try .init(gpa, film, two);
        defer editor.deinit(gpa);
        for (case[0]) |c| try editor.press(gpa, keyOf(c));
        try std.testing.expectEqual(case[1], editor.done);
    }
}

test "a key that moves the cursor changes only a few cells" {
    const gpa = std.testing.allocator;
    const film: Film = try .init(gpa, 16, 16, 2);
    defer film.deinit(gpa);
    const screen: Screen = try .init(gpa, 80, 24, back);
    defer screen.deinit(gpa);
    var editor: Editor = try .init(gpa, film, two);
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
