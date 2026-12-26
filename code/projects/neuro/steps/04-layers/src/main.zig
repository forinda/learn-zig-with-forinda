//! neuro: a neural network from nothing. Step 3: layers, and two of them answering "exactly one".

const std = @import("std");
const layer = @import("layer.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [1024]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};
    const arena = init.arena.allocator();

    // #region table
    try out.writeAll("a b   exactly one?\n");
    for ([4][2]f32{ .{ 0, 0 }, .{ 0, 1 }, .{ 1, 0 }, .{ 1, 1 } }) |in| {
        try out.print("{d} {d}   {d}\n", .{ in[0], in[1], try layer.exactlyOne(arena, in[0], in[1]) });
    }
    // #endregion table
}

test {
    _ = layer;
    _ = @import("matrix.zig");
}
