//! gfx: the mathematics of drawing and motion. Step 2: angles, and a wheel that rolls.

const std = @import("std");
const angle = @import("angle.zig");
const geometry = @import("geometry.zig");

pub fn main(init: std.process.Init) !void {
    var buffer: [1024]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    // #region table
    const wheel = 0.34; // metres from the hub to the road
    try out.writeAll("degrees  radians  rolled\n");
    for ([_]f32{ 30, 57.3, 90, 180, 360 }) |d| {
        const a = angle.radians(d);
        try out.print("{d:>7}  {d:>7.3}  {d:.3} m\n", .{ d, a, angle.rolled(a, wheel) });
    }
    // #endregion table

    // #region turns
    // The other way round: a kilometre of road, as turns of the wheel.
    const turned = 1000.0 / wheel; // radians
    try out.print("\n1 km turns the wheel {d:.0} radians, {d:.0} times round\n", .{ turned, turned / (2 * std.math.pi) });
    // #endregion turns
}

test {
    _ = angle;
    _ = geometry;
}
