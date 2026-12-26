//! A picture made of pixels, which can be saved as a file.

const std = @import("std");
const Color = @import("color.zig").Color;

// #region picture
/// A place in a picture: `x` columns to the right and `y` rows **down** from the top left.
pub const Pixel = struct { x: i32, y: i32 };

pub const Picture = struct {
    width: u31,
    height: u31,
    /// Row after row, from the top left.
    colors: []Color,

    pub fn init(gpa: std.mem.Allocator, width: u31, height: u31, fill: Color) !Picture {
        const colors = try gpa.alloc(Color, @as(usize, width) * height);
        @memset(colors, fill);
        return .{ .width = width, .height = height, .colors = colors };
    }

    pub fn deinit(picture: Picture, gpa: std.mem.Allocator) void {
        gpa.free(picture.colors);
    }

    /// The colour at a pixel, to read or change. Null if it's outside of the picture.
    pub fn at(picture: Picture, p: Pixel) ?*Color {
        if (p.x < 0 or p.y < 0 or p.x >= picture.width or p.y >= picture.height) return null;
        const row: usize = @intCast(p.y);
        const column: usize = @intCast(p.x);
        return &picture.colors[row * picture.width + column];
    }

    pub fn set(picture: Picture, p: Pixel, color: Color) void {
        if (picture.at(p)) |spot| spot.* = color;
    }
    // #endregion picture

    // #region save
    /// Writes a PPM file: a few words of text, and then three bytes for each pixel.
    pub fn save(picture: Picture, out: *std.Io.Writer) !void {
        try out.print("P6\n{d} {d}\n255\n", .{ picture.width, picture.height });
        for (picture.colors) |color| try out.writeAll(&.{ color.r, color.g, color.b });
    }
    // #endregion save

    // #region show
    /// Paints it in the terminal, two spaces for each pixel.
    pub fn show(picture: Picture, out: *std.Io.Writer) !void {
        for (picture.colors, 1..) |color, i| {
            try color.paint(out, "  ");
            if (i % picture.width == 0) try out.writeAll("\n");
        }
    }
    // #endregion show
};

// #region test
const black: Color = .{ .r = 0, .g = 0, .b = 0 };
const orange: Color = .{ .r = 255, .g = 128, .b = 0 };

test "a pixel lands where it should, and outside nothing happens" {
    const picture: Picture = try .init(std.testing.allocator, 4, 3, black);
    defer picture.deinit(std.testing.allocator);
    picture.set(.{ .x = 1, .y = 2 }, orange);
    for ([_]Pixel{ .{ .x = -1, .y = 0 }, .{ .x = 4, .y = 0 }, .{ .x = 0, .y = 3 } }) |outside| picture.set(outside, orange);
    for (picture.colors, 0..) |color, i| try std.testing.expectEqual(if (i == 9) orange else black, color);
}

test "a file of two pixels" {
    const picture: Picture = try .init(std.testing.allocator, 2, 1, orange);
    defer picture.deinit(std.testing.allocator);
    var buffer: [32]u8 = undefined;
    var out: std.Io.Writer = .fixed(&buffer);
    try picture.save(&out);
    try std.testing.expectEqualStrings("P6\n2 1\n255\n\xff\x80\x00\xff\x80\x00", out.buffered());
}
// #endregion test
