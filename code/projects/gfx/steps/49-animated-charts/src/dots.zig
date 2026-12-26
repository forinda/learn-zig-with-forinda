//! Eight dots in every character: the letters of the blind, as the finest pixels a terminal has.

const std = @import("std");
const Line = @import("line.zig").Line;
const picture_ = @import("picture.zig");
const Picture = picture_.Picture;
const Pixel = picture_.Pixel;

// #region bit
/// Which bit of the character is the dot in this column (0 or 1) and row (0 to 3).
/// The first six were there from the start, three down the left and three down the right. The bottom row came later.
fn bit(column: usize, row: usize) u8 {
    const bits = [4][2]u8{
        .{ 0, 3 },
        .{ 1, 4 },
        .{ 2, 5 },
        .{ 6, 7 },
    };
    return @as(u8, 1) << @intCast(bits[row][column]);
}

/// The character with these dots. All 256 of them stand in a row, from U+2800 on.
pub fn character(dots: u8) [3]u8 {
    var text: [3]u8 = undefined;
    _ = std.unicode.utf8Encode(0x2800 + @as(u21, dots), &text) catch unreachable;
    return text;
}
// #endregion bit

// #region dots
/// A sheet of dots that are on or off.
pub const Dots = struct {
    /// In characters. There are 2 × 4 dots in each.
    columns: usize,
    lines: usize,
    cells: []u8,

    pub fn init(gpa: std.mem.Allocator, columns: usize, lines: usize) !Dots {
        const cells = try gpa.alloc(u8, columns * lines);
        @memset(cells, 0);
        return .{ .columns = columns, .lines = lines, .cells = cells };
    }

    pub fn deinit(dots: Dots, gpa: std.mem.Allocator) void {
        gpa.free(dots.cells);
    }

    pub fn clear(dots: Dots) void {
        @memset(dots.cells, 0);
    }

    /// Turns a dot on. Outside of the sheet, nothing happens.
    pub fn set(dots: Dots, p: Pixel) void {
        if (p.x < 0 or p.y < 0 or p.x >= 2 * dots.columns or p.y >= 4 * dots.lines) return;
        const column: usize = @intCast(p.x);
        const row: usize = @intCast(p.y);
        dots.cells[row / 4 * dots.columns + column / 2] |= bit(column % 2, row % 4);
    }

    pub fn line(dots: Dots, from: Pixel, to: Pixel) void {
        var way: Line = .between(from, to);
        while (way.next()) |p| dots.set(p);
    }

    pub fn show(dots: Dots, out: *std.Io.Writer) !void {
        for (dots.cells, 1..) |cell, i| {
            try out.writeAll(&character(cell));
            if (i % dots.columns == 0) try out.writeByte('\n');
        }
    }
};
// #endregion dots

// #region photo
/// Every pixel that's rather bright becomes a dot. Best with a picture that's only black and white.
pub fn ofPicture(gpa: std.mem.Allocator, picture: Picture) !Dots {
    const dots: Dots = try .init(gpa, (picture.width + 1) / 2, (picture.height + 3) / 4);
    for (picture.colors, 0..) |color, i| {
        if (color.g >= 128) dots.set(.{ .x = @intCast(i % picture.width), .y = @intCast(i / picture.width) });
    }
    return dots;
}
// #endregion photo

// #region knot
/// Two waves at once: one goes left and right, `across` times, and the other one up and down, `up` times.
pub fn knot(dots: Dots, across: f32, up: f32, ahead: f32) void {
    const wide = @as(f32, @floatFromInt(2 * dots.columns - 1)) / 2;
    const high = @as(f32, @floatFromInt(4 * dots.lines - 1)) / 2;
    const steps = 400;
    var before: ?Pixel = null;
    for (0..steps + 1) |i| {
        const a = @as(f32, @floatFromInt(i)) * std.math.tau / steps;
        const here: Pixel = .{
            .x = @intFromFloat(@round(wide + wide * @sin(across * a + ahead))),
            .y = @intFromFloat(@round(high - high * @sin(up * a))),
        };
        if (before) |last| dots.line(last, here);
        before = here;
    }
}
// #endregion knot

// #region test
test "every pattern once, and each dot is a bit of its own" {
    var seen: [256]bool = @splat(false);
    for (0..256) |pattern| {
        // Draw the pattern dot by dot, and see which character comes out.
        var cell: u8 = 0;
        for (0..8) |i| {
            if (pattern >> @intCast(i) & 1 == 1) cell |= bit(i % 2, i / 2);
        }
        try std.testing.expect(!seen[cell]);
        seen[cell] = true;
    }
}

test "characters whose look is known" {
    try std.testing.expectEqualStrings("\u{2800}", &character(0));
    try std.testing.expectEqualStrings("⣿", &character(255));
    // Left column, right column, bottom row.
    try std.testing.expectEqualStrings("⡇", &character(bit(0, 0) | bit(0, 1) | bit(0, 2) | bit(0, 3)));
    try std.testing.expectEqualStrings("⢸", &character(bit(1, 0) | bit(1, 1) | bit(1, 2) | bit(1, 3)));
    try std.testing.expectEqualStrings("⣀", &character(bit(0, 3) | bit(1, 3)));
}

test "a slanted line over four characters, and dots outside" {
    const gpa = std.testing.allocator;
    const dots: Dots = try .init(gpa, 4, 2);
    defer dots.deinit(gpa);
    dots.line(.{ .x = 0, .y = 0 }, .{ .x = 7, .y = 7 });
    for ([_]Pixel{ .{ .x = -1, .y = 0 }, .{ .x = 8, .y = 0 }, .{ .x = 0, .y = 8 } }) |outside| dots.set(outside);
    var buffer: [64]u8 = undefined;
    var out: std.Io.Writer = .fixed(&buffer);
    try dots.show(&out);
    try std.testing.expectEqualStrings("⠑⢄\u{2800}\u{2800}\n\u{2800}\u{2800}⠑⢄\n", out.buffered());
}

test "the knot touches all four sides" {
    const gpa = std.testing.allocator;
    const dots: Dots = try .init(gpa, 10, 5);
    defer dots.deinit(gpa);
    knot(dots, 3, 2, 0);
    var sides: [4]bool = @splat(false);
    for (dots.cells, 0..) |cell, i| {
        const left = bit(0, 0) | bit(0, 1) | bit(0, 2) | bit(0, 3);
        if (i % 10 == 0 and cell & left != 0) sides[0] = true;
        if (i % 10 == 9 and cell & ~left != 0) sides[1] = true;
        if (i / 10 == 0 and cell & (bit(0, 0) | bit(1, 0)) != 0) sides[2] = true;
        if (i / 10 == 4 and cell & (bit(0, 3) | bit(1, 3)) != 0) sides[3] = true;
    }
    try std.testing.expectEqual([4]bool{ true, true, true, true }, sides);
}
// #endregion test
