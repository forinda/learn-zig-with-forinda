//! A frame of text in memory: rows of characters, drawn into before anything goes to the terminal.

const std = @import("std");

/// A frame: `height` rows of `width` characters, all in one slice of memory, row after row.
pub const Screen = struct {
    cells: []u8,
    width: usize,
    height: usize,

    pub fn init(gpa: std.mem.Allocator, width: usize, height: usize) !Screen {
        return .{ .cells = try gpa.alloc(u8, width * height), .width = width, .height = height };
    }

    pub fn deinit(self: *Screen, gpa: std.mem.Allocator) void {
        gpa.free(self.cells);
    }

    /// Fills the frame with spaces.
    pub fn clear(self: *Screen) void {
        @memset(self.cells, ' ');
    }

    /// Row `y`: a slice of the cells (a pointer and a length), so writing to it writes to the frame.
    pub fn row(self: *const Screen, y: usize) []u8 {
        return self.cells[y * self.width ..][0..self.width];
    }

    /// The cell at column `x` of row `y`: a pointer to one byte of the frame.
    pub fn at(self: *const Screen, x: usize, y: usize) *u8 {
        return &self.cells[y * self.width + x];
    }

    // #region view
    /// Rows `y` to `y + h` as a screen of their own: a view, sharing these cells, so drawing into it draws here.
    pub fn view(self: *const Screen, y: usize, h: usize) Screen {
        return .{ .cells = self.cells[y * self.width ..][0 .. h * self.width], .width = self.width, .height = h };
    }
    // #endregion view

    /// Writes `text` from column `x` of row `y`, cut off at the right edge.
    pub fn write(self: *const Screen, x: usize, y: usize, text: []const u8) void {
        const line = self.row(y);
        if (x >= line.len) return;
        const n = @min(text.len, line.len - x);
        @memcpy(line[x..][0..n], text[0..n]);
    }
};

test "a cell written through at() shows in its row" {
    var screen: Screen = try .init(std.testing.allocator, 6, 2);
    defer screen.deinit(std.testing.allocator);
    screen.clear();
    const cell = screen.at(4, 1); // a pointer to one cell
    cell.* = 'H';
    try std.testing.expectEqualStrings("    H ", screen.row(1));
    try std.testing.expectEqualStrings("      ", screen.row(0));
}

test "text is clipped at the edge, not written past it" {
    var screen: Screen = try .init(std.testing.allocator, 5, 1);
    defer screen.deinit(std.testing.allocator);
    screen.clear();
    screen.write(2, 0, "Heap leads");
    try std.testing.expectEqualStrings("  Hea", screen.row(0));
}

test "rows are views of the same cells, not copies" {
    var screen: Screen = try .init(std.testing.allocator, 3, 2);
    defer screen.deinit(std.testing.allocator);
    screen.clear();
    const second = screen.row(1);
    second[0] = 'B';
    try std.testing.expectEqual(@as(u8, 'B'), screen.cells[3]);
    try std.testing.expectEqual(@as(u8, 'B'), screen.at(0, 1).*);
}
