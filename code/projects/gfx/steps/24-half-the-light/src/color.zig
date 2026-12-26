//! Colours as three numbers: how much red, green and blue light.

const std = @import("std");
const ease = @import("ease.zig");

// #region color
/// Each light goes from 0, which is off, to 255, which is as bright as it gets.
pub const Color = struct {
    r: u8,
    g: u8,
    b: u8,

    /// Both lights on the same spot. A light that's full stays full.
    pub fn plus(a: Color, b: Color) Color {
        return .{ .r = a.r +| b.r, .g = a.g +| b.g, .b = a.b +| b.b };
    }

    /// Part `t` of the way from `a` to `b`, with `t` from 0 to 1.
    pub fn mix(a: Color, b: Color, t: f32) Color {
        return .{ .r = mixLight(a.r, b.r, t), .g = mixLight(a.g, b.g, t), .b = mixLight(a.b, b.b, t) };
    }

    fn mixLight(a: u8, b: u8, t: f32) u8 {
        return @intFromFloat(@round(ease.mix(@floatFromInt(a), @floatFromInt(b), t)));
    }
    // #endregion color

    // #region hex
    /// Reads a colour like `#ff8000`.
    pub fn parse(text: []const u8) error{NotAColor}!Color {
        if (text.len != 7 or text[0] != '#') return error.NotAColor;
        var lights: [3]u8 = undefined;
        _ = std.fmt.hexToBytes(&lights, text[1..]) catch return error.NotAColor;
        return .{ .r = lights[0], .g = lights[1], .b = lights[2] };
    }

    /// Writes it the same way, for `{f}`.
    pub fn format(color: Color, out: *std.Io.Writer) std.Io.Writer.Error!void {
        try out.print("#{x:0>2}{x:0>2}{x:0>2}", .{ color.r, color.g, color.b });
    }
    // #endregion hex

    // #region paint
    /// Writes `text` on this colour, and then switches the colour off again.
    pub fn paint(color: Color, out: *std.Io.Writer, text: []const u8) !void {
        try out.print("\x1b[48;2;{d};{d};{d}m{s}\x1b[0m", .{ color.r, color.g, color.b, text });
    }
    // #endregion paint
};

// #region test
const red: Color = .{ .r = 255, .g = 0, .b = 0 };
const green: Color = .{ .r = 0, .g = 255, .b = 0 };
const orange: Color = .{ .r = 255, .g = 128, .b = 0 };

test "red and green light make yellow, and full stays full" {
    try std.testing.expectEqual(Color{ .r = 255, .g = 255, .b = 0 }, red.plus(green));
    try std.testing.expectEqual(Color{ .r = 255, .g = 255, .b = 0 }, orange.plus(green));
}

test "a mix starts at one colour, ends at the other, and is between them on the way" {
    try std.testing.expectEqual(red, red.mix(green, 0));
    try std.testing.expectEqual(green, red.mix(green, 1));
    try std.testing.expectEqual(Color{ .r = 191, .g = 64, .b = 0 }, red.mix(green, 0.25));
}

test "to text and back" {
    var buffer: [7]u8 = undefined;
    try std.testing.expectEqualStrings("#ff8000", try std.fmt.bufPrint(&buffer, "{f}", .{orange}));
    try std.testing.expectEqual(orange, try Color.parse("#ff8000"));
    try std.testing.expectEqual(orange, try Color.parse("#FF8000"));
    for ([_][]const u8{ "", "ff8000", "#ff800", "#ff80000", "#gg8000", "#+f8000" }) |wrong| {
        try std.testing.expectError(error.NotAColor, Color.parse(wrong));
    }
}
// #endregion test
