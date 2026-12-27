//! Draws the graph of a function with characters.

const std = @import("std");

pub const columns = 49;
pub const lines = 17;

/// Which part of the plane you see.
pub const Window = struct { left: f64 = -4, right: f64 = 4, low: f64 = -4, high: f64 = 4 };

// #region plot
pub const Plot = struct {
    window: Window = .{},
    cells: [lines][columns]u8 = @splat(@splat(' ')),

    /// An empty plot with the lines where x is 0 and where y is 0.
    pub fn init(window: Window) Plot {
        var plot: Plot = .{ .window = window };
        for (0..columns) |c| plot.dot(plot.across(@floatFromInt(c)), 0, '-');
        for (0..lines) |l| plot.dot(0, window.high - (window.high - window.low) * @as(f64, @floatFromInt(l)) / (lines - 1), '|');
        plot.dot(0, 0, '+');
        return plot;
    }

    /// The x that belongs to a column. It can also be between two of them.
    fn across(plot: Plot, column: f64) f64 {
        return plot.window.left + (plot.window.right - plot.window.left) * column / (columns - 1);
    }

    /// One character at a place, if it's in the window.
    pub fn dot(plot: *Plot, x: f64, y: f64, char: u8) void {
        const w = plot.window;
        // Written this way round, it also turns away "not a number": every comparison with it is false.
        if (!(x >= w.left and x <= w.right and y >= w.low and y <= w.high)) return;
        const column: usize = @intFromFloat(@round((x - w.left) / (w.right - w.left) * (columns - 1)));
        const l: usize = @intFromFloat(@round((w.high - y) / (w.high - w.low) * (lines - 1)));
        plot.cells[l][column] = char;
    }

    /// The graph: ask the function for y at 32 places in each column, and put a dot at each.
    pub fn graph(plot: *Plot, function: *const fn (f64) f64, char: u8) void {
        for (0..32 * (columns - 1) + 1) |i| {
            const x = plot.across(@as(f64, @floatFromInt(i)) / 32);
            plot.dot(x, function(x), char);
        }
    }

    /// The straight line through a place, with this slope.
    pub fn straight(plot: *Plot, x: f64, y: f64, slope: f64, char: u8) void {
        for (0..32 * (columns - 1) + 1) |i| {
            const other = plot.across(@as(f64, @floatFromInt(i)) / 32);
            plot.dot(other, y + slope * (other - x), char);
        }
    }

    /// A line from one place to another.
    pub fn between(plot: *Plot, a: [2]f64, b: [2]f64, char: u8) void {
        for (0..129) |i| {
            const part = @as(f64, @floatFromInt(i)) / 128;
            plot.dot(a[0] + (b[0] - a[0]) * part, a[1] + (b[1] - a[1]) * part, char);
        }
    }

    /// A word that begins at a place. If something is there already, it moves up or down a line or two.
    pub fn text(plot: *Plot, x: f64, y: f64, word: []const u8) void {
        const w = plot.window;
        if (!(x >= w.left and x <= w.right and y >= w.low and y <= w.high)) return;
        const column: usize = @intFromFloat(@round((x - w.left) / (w.right - w.left) * (columns - 1)));
        const start = @min(column, columns - word.len);
        const l: isize = @intFromFloat(@round((w.high - y) / (w.high - w.low) * (lines - 1)));
        for ([_]isize{ 0, 1, -1, 2, -2, 3, -3 }) |away| {
            if (l + away < 0 or l + away >= lines) continue;
            const place = plot.cells[@intCast(l + away)][start..][0..word.len];
            for (place) |cell| {
                if (std.ascii.isLower(cell)) break;
            } else {
                @memcpy(place, word);
                return;
            }
        }
    }

    pub fn write(plot: Plot, out: *std.Io.Writer) !void {
        for (plot.cells) |cells| try out.print("{s}\n", .{std.mem.trimEnd(u8, &cells, " ")});
    }
};
// #endregion plot

// #region test
fn same(x: f64) f64 {
    return x;
}

test "y = x goes from corner to corner" {
    var plot: Plot = .init(.{});
    plot.graph(same, '*');
    try std.testing.expectEqual('*', plot.cells[lines - 1][0]);
    try std.testing.expectEqual('*', plot.cells[(lines - 1) / 2][(columns - 1) / 2]);
    try std.testing.expectEqual('*', plot.cells[0][columns - 1]);
}

test "a straight line through a place" {
    var plot: Plot = .init(.{});
    plot.straight(0, 1, 0, '*'); // level, at the height 1
    for (plot.cells[6]) |cell| try std.testing.expectEqual('*', cell);
}

test "a line between two places, also straight up" {
    var plot: Plot = .init(.{});
    plot.between(.{ 1, -4 }, .{ 1, 4 }, '*');
    for (plot.cells) |cells| try std.testing.expectEqual('*', cells[30]);
}

test "a word moves out of another one's way" {
    var plot: Plot = .init(.{});
    plot.text(1, 1, "first");
    plot.text(1, 1, "second");
    try std.testing.expectEqualStrings("first", plot.cells[6][30..35]);
    try std.testing.expectEqualStrings("second", plot.cells[7][30..36]);
}

fn log(x: f64) f64 {
    return @log(x);
}

test "a graph stops where the function has no answer" {
    var plot: Plot = .init(.{});
    plot.graph(log, '*'); // minus infinity at 0, and not a number to the left of it
    for (plot.cells) |cells| try std.testing.expectEqual(null, std.mem.findScalar(u8, cells[0 .. (columns - 1) / 2], '*'));
    try std.testing.expectEqual('*', plot.cells[(lines - 1) / 2][30]); // ln 1 is 0
}
// #endregion test
