//! Agama, the course's lizard, as an outline: a list of corners.

const Plot = @import("plot.zig").Plot;
const Square = @import("matrix.zig").Square;

// #region agama
const outline = [_][2]f64{
    .{ 3.6, 0.6 },   .{ 3.2, 1.2 },  .{ 2.2, 1.3 },   .{ 1.6, 0.9 },   .{ 0.2, 1.1 },   .{ -1.4, 0.8 },
    .{ -4.2, -0.4 }, .{ -1.4, 0.0 }, .{ -1.7, -1.3 }, .{ -1.0, -1.3 }, .{ -0.6, -0.1 }, .{ 0.9, 0.0 },
    .{ 1.0, -1.3 },  .{ 1.7, -1.3 }, .{ 1.6, 0.1 },   .{ 2.6, 0.2 },
};

/// Moves the corners, and draws straight lines between them. A matrix keeps lines straight, so that's enough.
pub fn draw(plot: *Plot, m: Square, char: u8) void {
    for (outline, 0..) |corner, i| {
        const a = m.move(corner);
        const b = m.move(outline[(i + 1) % outline.len]);
        plot.between(a, b, char);
    }
}
// #endregion agama
