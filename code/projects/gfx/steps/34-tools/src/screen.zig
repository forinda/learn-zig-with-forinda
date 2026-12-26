//! The terminal as a table of cells, that sends only what changed.

const std = @import("std");
const Color = @import("color.zig").Color;
const Picture = @import("picture.zig").Picture;

// #region cell
/// One character on the screen. Without `text`, it's two small pixels: `top` and `bottom`.
/// With `text`, `top` is the colour of the character, and `bottom` the one behind it.
pub const Cell = struct { top: Color, bottom: Color, text: u8 = 0 };
// #endregion cell

// #region screen
pub const Screen = struct {
    width: usize,
    height: usize,
    /// What you want to see.
    next: []Cell,
    /// What the terminal shows. Null for what nobody knows yet.
    shown: []?Cell,

    pub fn init(gpa: std.mem.Allocator, width: usize, height: usize, empty: Color) !Screen {
        const next = try gpa.alloc(Cell, width * height);
        errdefer gpa.free(next);
        const shown = try gpa.alloc(?Cell, width * height);
        @memset(shown, null);
        const screen: Screen = .{ .width = width, .height = height, .next = next, .shown = shown };
        screen.clear(empty);
        return screen;
    }

    pub fn deinit(screen: Screen, gpa: std.mem.Allocator) void {
        gpa.free(screen.next);
        gpa.free(screen.shown);
    }

    pub fn clear(screen: Screen, empty: Color) void {
        @memset(screen.next, .{ .top = empty, .bottom = empty });
    }

    /// Changes one cell. Outside of the screen, nothing happens.
    pub fn set(screen: Screen, column: usize, line: usize, cell: Cell) void {
        if (column < screen.width and line < screen.height) screen.next[line * screen.width + column] = cell;
    }

    pub fn write(screen: Screen, column: usize, line: usize, text: []const u8, color: Color, behind: Color) void {
        for (text, column..) |c, x| screen.set(x, line, .{ .top = color, .bottom = behind, .text = c });
    }

    /// A picture in small pixels. It should have an even number of rows.
    pub fn picture(screen: Screen, column: usize, line: usize, p: Picture) void {
        for (0..p.height / 2) |row| for (0..p.width) |x| screen.set(column + x, line + row, .{
            .top = p.colors[2 * row * p.width + x],
            .bottom = p.colors[(2 * row + 1) * p.width + x],
        });
    }

    /// Sends every cell that isn't on the terminal yet, and says how many there were.
    pub fn flush(screen: Screen, out: *std.Io.Writer) !usize {
        var sent: usize = 0;
        var last: ?usize = null; // the cell before this one is where the terminal's cursor stands
        var color: ?Color = null;
        var behind: ?Color = null;
        for (screen.next, screen.shown, 0..) |cell, *shown, i| {
            if (std.meta.eql(shown.*, cell)) continue;
            const goes_on = last != null and last.? + 1 == i and i % screen.width != 0;
            // Lines and columns count from 1 here.
            if (!goes_on) try out.print("\x1b[{d};{d}H", .{ i / screen.width + 1, i % screen.width + 1 });
            if (!std.meta.eql(color, cell.top)) try out.print("\x1b[38;2;{d};{d};{d}m", .{ cell.top.r, cell.top.g, cell.top.b });
            if (!std.meta.eql(behind, cell.bottom)) try out.print("\x1b[48;2;{d};{d};{d}m", .{ cell.bottom.r, cell.bottom.g, cell.bottom.b });
            color = cell.top;
            behind = cell.bottom;
            if (cell.text == 0) try out.writeAll("▀") else try out.writeByte(cell.text);
            shown.* = cell;
            last = i;
            sent += 1;
        }
        if (sent > 0) try out.writeAll("\x1b[0m");
        return sent;
    }
};
// #endregion screen

// #region whole
/// Take the whole window, and give it back later just as it was.
pub const enter = "\x1b[?1049h\x1b[?25l\x1b[2J";
pub const leave = "\x1b[0m\x1b[?25h\x1b[?1049l";
// #endregion whole

// #region test
const black: Color = .{ .r = 0, .g = 0, .b = 0 };
const red: Color = .{ .r = 255, .g = 0, .b = 0 };

test "two equal frames: the second one sends nothing" {
    const gpa = std.testing.allocator;
    const screen: Screen = try .init(gpa, 10, 4, black);
    defer screen.deinit(gpa);
    var out: std.Io.Writer.Allocating = .init(gpa);
    defer out.deinit();
    try std.testing.expectEqual(40, try screen.flush(&out.writer));
    const before = out.written().len;
    screen.clear(black);
    try std.testing.expectEqual(0, try screen.flush(&out.writer));
    try std.testing.expectEqual(before, out.written().len);
}

test "one cell changes, and only that one is sent" {
    const gpa = std.testing.allocator;
    const screen: Screen = try .init(gpa, 10, 4, black);
    defer screen.deinit(gpa);
    var out: std.Io.Writer.Allocating = .init(gpa);
    defer out.deinit();
    _ = try screen.flush(&out.writer);
    out.clearRetainingCapacity();
    screen.set(3, 1, .{ .top = red, .bottom = black, .text = 'x' });
    try std.testing.expectEqual(1, try screen.flush(&out.writer));
    try std.testing.expectEqualStrings("\x1b[2;4H\x1b[38;2;255;0;0m\x1b[48;2;0;0;0mx\x1b[0m", out.written());
}

test "off the screen, nothing happens" {
    const gpa = std.testing.allocator;
    const screen: Screen = try .init(gpa, 4, 1, black);
    defer screen.deinit(gpa);
    screen.write(2, 0, "long", red, black);
    screen.write(0, 5, "low", red, black);
    try std.testing.expectEqual('l', screen.next[2].text);
    try std.testing.expectEqual('o', screen.next[3].text);
    try std.testing.expectEqual(0, screen.next[0].text);
}
// #endregion test
