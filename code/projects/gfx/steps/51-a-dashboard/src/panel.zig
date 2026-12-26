//! Panels: parts of the window with a border and a title.

const std = @import("std");
const chart = @import("chart.zig");
const Color = @import("color.zig").Color;
const dots_ = @import("dots.zig");
const Screen = @import("screen.zig").Screen;

// #region area
/// A part of the screen, in characters.
pub const Area = struct {
    column: usize = 0,
    line: usize = 0,
    width: usize,
    height: usize,

    /// Side by side, or one below the other. Each gets its share, and together they fill the area exactly.
    pub fn split(area: Area, way: enum { across, down }, comptime count: usize, shares: [count]usize) [count]Area {
        var all: usize = 0;
        for (shares) |share| all += share;
        const long = if (way == .across) area.width else area.height;
        var parts: [count]Area = @splat(area);
        var before: usize = 0;
        for (&parts, shares) |*part, share| {
            // Round the borders between the parts and not their sizes. So nothing is left over, and nothing is missing.
            const from = long * before / all;
            before += share;
            const to = long * before / all;
            switch (way) {
                .across => {
                    part.column += from;
                    part.width = to - from;
                },
                .down => {
                    part.line += from;
                    part.height = to - from;
                },
            }
        }
        return parts;
    }

    /// Everything but the last `lines`, and those.
    pub fn footer(area: Area, lines: usize) [2]Area {
        const low = @min(lines, area.height);
        return .{
            .{ .column = area.column, .line = area.line, .width = area.width, .height = area.height - low },
            .{ .column = area.column, .line = area.line + area.height - low, .width = area.width, .height = low },
        };
    }

    /// What's left inside of the border.
    pub fn inside(area: Area) Area {
        return .{ .column = area.column + 1, .line = area.line + 1, .width = area.width -| 2, .height = area.height -| 2 };
    }
};
// #endregion area

// #region look
pub const Look = struct {
    behind: Color = .{ .r = 16, .g = 20, .b = 24 },
    text: Color = .{ .r = 229, .g = 229, .b = 229 },
    dim: Color = .{ .r = 127, .g = 127, .b = 127 },
    /// For what has the focus.
    bright: Color = .{ .r = 0, .g = 205, .b = 205 },
};

/// Writes as much of the text as fits into a line of the area.
pub fn write(screen: Screen, area: Area, line: usize, text: []const u8, color: Color, look: Look) void {
    if (line >= area.height) return;
    screen.writeAtMost(area.column, area.line + line, area.width, text, color, look.behind);
}

/// The border with its title. With the focus, it's bright **and** thick, so that you see it without colours too.
pub fn border(screen: Screen, area: Area, title: []const u8, focus: bool, look: Look) Area {
    if (area.width < 2 or area.height < 2) return area.inside();
    const parts: [6]u21 = if (focus) .{ '┏', '┓', '┗', '┛', '━', '┃' } else .{ '┌', '┐', '└', '┘', '─', '│' };
    const color = if (focus) look.bright else look.dim;
    const right = area.column + area.width - 1;
    const bottom = area.line + area.height - 1;
    for (area.column + 1..right) |x| for ([_]usize{ area.line, bottom }) |y| {
        screen.set(x, y, .{ .top = color, .bottom = look.behind, .text = parts[4] });
    };
    for (area.line + 1..bottom) |y| for ([_]usize{ area.column, right }) |x| {
        screen.set(x, y, .{ .top = color, .bottom = look.behind, .text = parts[5] });
    };
    for ([_]usize{ area.column, right, area.column, right }, [_]usize{ area.line, area.line, bottom, bottom }, 0..) |x, y, i| {
        screen.set(x, y, .{ .top = color, .bottom = look.behind, .text = parts[i] });
    }
    screen.writeAtMost(area.column + 2, area.line, area.width -| 4, title, if (focus) look.bright else look.text, look.behind);
    return area.inside();
}
// #endregion look

// #region plot
/// The line chart from step 49, in an area. If there's room, the axis is on its left.
pub fn plot(
    gpa: std.mem.Allocator,
    screen: Screen,
    area: Area,
    axis: chart.Axis,
    numbers: []const f32,
    room: usize,
    look: Look,
) !void {
    const side: usize = if (area.width >= 30) 9 else 0;
    if (area.width <= side or area.height == 0) return;
    const dots: dots_.Dots = try .init(gpa, area.width - side, area.height);
    defer dots.deinit(gpa);
    chart.trace(dots, axis, numbers, room);
    for (0..area.height) |y| {
        if (side > 0) {
            var buffer: [32]u8 = undefined;
            write(screen, area, y, axis.label(&buffer, y, area.height), look.dim, look);
        }
        for (dots.cells[y * dots.columns ..][0..dots.columns], 0..) |cell, x| {
            screen.set(area.column + side + x, area.line + y, .{ .top = look.bright, .bottom = look.behind, .text = 0x2800 + @as(u21, cell) });
        }
    }
}
// #endregion plot

// #region test
test "the parts fill the area, whatever its size" {
    for (0..200) |width| {
        const area: Area = .{ .column = 3, .line = 1, .width = width, .height = 10 };
        var column: usize = 3;
        for (area.split(.across, 3, .{ 1, 2, 2 })) |part| {
            try std.testing.expectEqual(column, part.column);
            try std.testing.expectEqual(10, part.height);
            column += part.width;
        }
        try std.testing.expectEqual(3 + width, column);
    }
    const parts = (Area{ .width = 80, .height = 24 }).split(.down, 2, .{ 1, 2 });
    try std.testing.expectEqual(Area{ .line = 8, .width = 80, .height = 16 }, parts[1]);
}

test "a border with the focus and one without" {
    const gpa = std.testing.allocator;
    const screen: Screen = try .init(gpa, 14, 3, .{ .r = 0, .g = 0, .b = 0 });
    defer screen.deinit(gpa);
    const parts = (Area{ .width = 14, .height = 3 }).split(.across, 2, .{ 1, 1 });
    const inside = border(screen, parts[0], "one", true, .{});
    write(screen, inside, 0, "far too long", .{ .r = 0, .g = 0, .b = 0 }, .{});
    _ = border(screen, parts[1], "two", false, .{});
    var text: std.Io.Writer.Allocating = .init(gpa);
    defer text.deinit();
    try screen.print(&text.writer);
    try std.testing.expectEqualStrings(
        \\┏━one━┓┌─two─┐
        \\┃far t┃│     │
        \\┗━━━━━┛└─────┘
        \\
    , text.written());
}

test "an area that's too small for anything" {
    const gpa = std.testing.allocator;
    const screen: Screen = try .init(gpa, 4, 2, .{ .r = 0, .g = 0, .b = 0 });
    defer screen.deinit(gpa);
    for (0..5) |width| for (0..4) |height| {
        const area: Area = .{ .width = width, .height = height };
        const inside = border(screen, area, "a title", true, .{});
        try plot(gpa, screen, inside, .of(&.{ 1, 2 }, 5), &.{ 1, 2 }, 2, .{});
        write(screen, inside, 0, "text", .{ .r = 0, .g = 0, .b = 0 }, .{});
    };
}
// #endregion test
