//! A picture made of characters.

const std = @import("std");
const Point = @import("geometry.zig").Point;

// #region canvas
/// Shows x and y from -5.5 to 5.5. A character is about twice as tall as it is wide, so there are two columns for
/// each step across and one row for each step up.
pub const Canvas = struct {
    pub const width = 23;
    pub const height = 11;
    cells: [height][width]u8 = @splat(@splat(' ')),

    /// Puts `mark` in the cell that `p` falls in. A point off the picture is left out.
    pub fn plot(canvas: *Canvas, p: Point, mark: u8) void {
        const column = @round(p.x * 2) + width / 2;
        const row = height / 2 - @round(p.y); // y goes up, and rows go down
        if (column < 0 or column >= width or row < 0 or row >= height) return;
        canvas.cells[@intFromFloat(row)][@intFromFloat(column)] = mark;
    }

    pub fn write(canvas: *const Canvas, out: *std.Io.Writer) !void {
        for (canvas.cells) |line| try out.print("{s}\n", .{std.mem.trimEnd(u8, &line, " ")});
    }
};
// #endregion canvas

// #region test
test "the middle, up, and off the picture" {
    var canvas: Canvas = .{};
    canvas.plot(.{ .x = 0, .y = 0 }, 'o');
    canvas.plot(.{ .x = 0, .y = 5 }, '^');
    canvas.plot(.{ .x = 100, .y = -100 }, '!');
    try std.testing.expectEqual('o', canvas.cells[5][11]);
    try std.testing.expectEqual('^', canvas.cells[0][11]);
    for (canvas.cells) |line| try std.testing.expect(std.mem.indexOfScalar(u8, &line, '!') == null);
}
// #endregion test
