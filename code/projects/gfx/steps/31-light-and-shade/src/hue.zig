//! Colours by how light they are, how strong, and which hue: OKLCH.

const std = @import("std");
const angle = @import("angle.zig");
const circle = @import("circle.zig");
const Color = @import("color.zig").Color;
const direction = @import("direction.zig");
const geometry = @import("geometry.zig");
const light = @import("light.zig");

// #region tone
const middle: geometry.Point = .{ .x = 0, .y = 0 };

pub const Tone = struct {
    /// 0 is black, and 1 is white.
    lightness: f32,
    /// 0 is grey. The strongest colours a screen can show have about 0.3.
    strength: f32,
    /// An angle in degrees: 30 is red, 110 yellow, 140 green, 260 blue.
    hue: f32,

    pub fn of(color: Color) Tone {
        const eye = times(to_eye, .{ light.amount(color.r), light.amount(color.g), light.amount(color.b) });
        const lab = times(to_lab, .{ std.math.cbrt(eye[0]), std.math.cbrt(eye[1]), std.math.cbrt(eye[2]) });
        const place: geometry.Point = .{ .x = lab[1], .y = lab[2] };
        return .{
            .lightness = lab[0],
            .strength = geometry.distance(middle, place),
            .hue = @mod(angle.degrees(direction.towards(middle, place)), 360),
        };
    }

    /// How much red, green and blue light it needs. A screen can only show 0 to 1.
    fn lights(tone: Tone) [3]f32 {
        const place = circle.pointAt(middle, tone.strength, angle.radians(tone.hue));
        const eye = times(from_lab, .{ tone.lightness, place.x, place.y });
        return times(from_eye, .{ eye[0] * eye[0] * eye[0], eye[1] * eye[1] * eye[1], eye[2] * eye[2] * eye[2] });
    }
    // #endregion tone

    // #region fits
    /// True if a screen can show it.
    pub fn fits(tone: Tone) bool {
        for (tone.lights()) |some| if (some < -0.0005 or some > 1.0005) return false;
        return true;
    }

    /// The colour. If it's too strong for a screen, it gets weaker until it fits, and keeps its lightness and hue.
    pub fn toColor(tone: Tone) Color {
        var shown = tone;
        if (!tone.fits()) {
            var low: f32 = 0; // a grey always fits
            var high = tone.strength;
            for (0..16) |_| {
                shown.strength = (low + high) / 2;
                if (shown.fits()) low = shown.strength else high = shown.strength;
            }
            shown.strength = low;
        }
        const some = shown.lights();
        return .{ .r = light.numberFor(some[0]), .g = light.numberFor(some[1]), .b = light.numberFor(some[2]) };
    }
    // #endregion fits
};

// #region tables
const Table = [3][3]f32;

/// A 3 × 3 matrix times three numbers.
fn times(table: Table, v: [3]f32) [3]f32 {
    var result: [3]f32 = undefined;
    for (&result, table) |*sum, row| sum.* = row[0] * v[0] + row[1] * v[1] + row[2] * v[2];
    return result;
}

// Björn Ottosson's numbers: https://bottosson.github.io/posts/oklab/
/// From red, green and blue light to what the three kinds of cells in the eye get.
const to_eye: Table = .{
    .{ 0.4122214708, 0.5363325363, 0.0514459929 },
    .{ 0.2119034982, 0.6806995451, 0.1073969566 },
    .{ 0.0883024619, 0.2817188376, 0.6299787005 },
};
/// From there to lightness, green or red, and blue or yellow.
const to_lab: Table = .{
    .{ 0.2104542553, 0.7936177850, -0.0040720468 },
    .{ 1.9779984951, -2.4285922050, 0.4505937099 },
    .{ 0.0259040371, 0.7827717662, -0.8086757660 },
};
const from_lab: Table = .{
    .{ 1, 0.3963377774, 0.2158037573 },
    .{ 1, -0.1055613458, -0.0638541728 },
    .{ 1, -0.0894841775, -1.2914855480 },
};
const from_eye: Table = .{
    .{ 4.0767416621, -3.3077115913, 0.2309699292 },
    .{ -1.2684380046, 2.6097574011, -0.3413193965 },
    .{ -0.0041960863, -0.7034186147, 1.7076147010 },
};
// #endregion tables

// #region test
test "red, white and grey" {
    const red: Tone = .of(.{ .r = 255, .g = 0, .b = 0 });
    try std.testing.expectApproxEqAbs(0.628, red.lightness, 0.001);
    try std.testing.expectApproxEqAbs(0.258, red.strength, 0.001);
    try std.testing.expectApproxEqAbs(29.2, red.hue, 0.1);
    const white: Tone = .of(.{ .r = 255, .g = 255, .b = 255 });
    try std.testing.expectApproxEqAbs(1, white.lightness, 0.001);
    try std.testing.expectApproxEqAbs(0, white.strength, 0.001);
    try std.testing.expectApproxEqAbs(0, Tone.of(.{ .r = 90, .g = 90, .b = 90 }).strength, 0.001);
}

test "there and back" {
    for (0..16) |r| for (0..16) |g| for (0..16) |b| {
        const color: Color = .{ .r = @intCast(r * 17), .g = @intCast(g * 17), .b = @intCast(b * 17) };
        try std.testing.expectEqual(color, Tone.of(color).toColor());
    };
}

test "the ink on this page" {
    const ink: Tone = .{ .lightness = 0.25, .strength = 0.045, .hue = 266 };
    try std.testing.expectEqual(try Color.parse("#172137"), ink.toColor());
}

test "too strong: it keeps its lightness and hue" {
    const neon: Tone = .{ .lightness = 0.7, .strength = 0.5, .hue = 200 };
    try std.testing.expect(!neon.fits());
    const shown: Tone = .of(neon.toColor());
    try std.testing.expectApproxEqAbs(0.7, shown.lightness, 0.01);
    try std.testing.expectApproxEqAbs(200, shown.hue, 2);
    try std.testing.expect(shown.strength < 0.2);
}
// #endregion test
