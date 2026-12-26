//! gfx: the mathematics of drawing and motion. Step 49: animated charts.
//! `zig build run` shows three kinds of charts. `seq 100 | zig build run -- line` draws the numbers of another program while
//! they come, one in each line. `zig build run -- move` runs until you press Ctrl+C.

const std = @import("std");
const chart = @import("chart.zig");
const Axis = chart.Axis;
const Color = @import("color.zig").Color;
const ease = @import("ease.zig");
const palette = @import("palette.zig");
const Depth = palette.Depth;

const colors = [_]Color{
    .{ .r = 0, .g = 205, .b = 205 }, .{ .r = 205, .g = 205, .b = 0 }, .{ .r = 205, .g = 0, .b = 205 },
    .{ .r = 0, .g = 205, .b = 0 },   .{ .r = 92, .g = 92, .b = 255 },
};
/// How many numbers fit into a chart that runs.
const room = 60;

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    const file: std.Io.File = .stdout();
    var stdout: std.Io.File.Writer = .init(file, init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const Mode = enum { all, line, move };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("line or move\n");
    const terminal = try file.isTty(init.io);
    const depth: Depth = .find(terminal, init.environ_map);
    switch (mode) {
        .all => try all(init.gpa, out, depth),
        .line => try live(init, out, depth, terminal),
        .move => try move(init, out, depth),
    }
}

fn all(gpa: std.mem.Allocator, out: *std.Io.Writer, depth: Depth) !void {
    // #region print
    // How warm it is in each month, and how much it rains. Made up, for a town somewhere in the middle of Europe.
    const warm = [_]f32{ -0.3, 0.9, 4.8, 9.1, 13.6, 17.1, 18.9, 18.4, 14.1, 9.3, 4.1, 0.9 };
    const rain = [_]f32{ 48, 46, 61, 56, 107, 121, 119, 116, 78, 67, 58, 59 };
    try chart.line(gpa, out, depth, .{ .columns = 48, .lines = 9 }, .of(&warm, 5), &warm, warm.len);
    try out.writeAll("\n");
    try chart.bars(out, depth, colors[0..1], 5, 3, 125, &rain);
    try out.writeAll(" J   F   M   A   M   J   J   A   S   O   N   D\n\nwarm ");
    try chart.spark(out, &warm);
    try out.writeAll("  rain ");
    try chart.spark(out, &rain);
    try out.writeAll("\n");
    // #endregion print
}

// #region live
/// Numbers from another program, one in each line. In a terminal the chart follows them, and in a file there's only the
/// last one.
fn live(init: std.process.Init, out: *std.Io.Writer, depth: Depth, terminal: bool) !void {
    var buffer: [4096]u8 = undefined;
    var stdin = std.Io.File.stdin().readerStreaming(init.io, &buffer);
    var ring: chart.Ring(room) = .{};
    const size: chart.Size = .{ .columns = 60, .lines = 12 };
    while (try stdin.interface.takeDelimiter('\n')) |text| {
        // What isn't a number is skipped. There's often a heading.
        const number = std.fmt.parseFloat(f32, std.mem.trim(u8, text, " \t\r")) catch continue;
        if (!std.math.isFinite(number)) continue;
        if (terminal and ring.count > 0) try out.print("\x1b[{d}A", .{size.lines + 1});
        ring.push(number);
        if (terminal) try show(init.gpa, out, depth, size, ring);
    }
    if (!terminal) try show(init.gpa, out, depth, size, ring);
}

fn show(gpa: std.mem.Allocator, out: *std.Io.Writer, depth: Depth, size: chart.Size, ring: chart.Ring(room)) !void {
    var buffer: [room]f32 = undefined;
    const numbers = ring.all(&buffer);
    try chart.line(gpa, out, depth, size, .of(numbers, 5), numbers, room);
    if (numbers.len > 0) try out.print("{d} numbers, the last one is {d}", .{ ring.count, numbers[numbers.len - 1] });
    try out.writeAll(if (depth == .none) "\n" else "\x1b[K\n");
    try out.flush();
}
// #endregion live

// #region move
/// A line whose axis glides to its new numbers, and bars that glide to their new heights.
fn move(init: std.process.Init, out: *std.Io.Writer, depth: Depth) !void {
    const step = 0.05;
    var random: std.Random.DefaultPrng = .init(49);
    var ring: chart.Ring(room) = .{};
    var axis: Axis = .{ .low = 0, .high = 1, .step = 1 };
    var heights: [5]f32 = @splat(0);
    var goals: [5]f32 = @splat(0);
    try out.writeAll("\x1b[2J");
    var time: f32 = 0;
    while (true) : (time += step) {
        // Quiet for a while, and then wild.
        const wild: f32 = if (@mod(time, 12) < 6) 10 else 60;
        ring.push(50 + wild * @sin(time * 2.2) + wild * 0.3 * (random.random().float(f32) - 0.5));
        var buffer: [room]f32 = undefined;
        const numbers = ring.all(&buffer);
        const goal: Axis = .of(numbers, 5);
        const part = ease.approach(step, 0.2);
        axis = .{ .low = ease.mix(axis.low, goal.low, part), .high = ease.mix(axis.high, goal.high, part), .step = goal.step };

        // New goals every two seconds.
        if (@mod(time, 2) < step) for (&goals) |*some| {
            some.* = random.random().float(f32);
        };
        for (&heights, goals) |*height, some| height.* = ease.mix(height.*, some, part);

        try out.writeAll("\x1b[H");
        try chart.line(init.gpa, out, depth, .{ .columns = 60, .lines = 12 }, axis, numbers, room);
        try out.writeAll("\n");
        try chart.bars(out, depth, &colors, 6, 6, 1, &heights);
        try out.flush();
        try init.io.sleep(.fromMilliseconds(50), .awake);
    }
}
// #endregion move

test {
    _ = @import("angle.zig");
    _ = @import("art.zig");
    _ = @import("ascii.zig");
    _ = @import("ball.zig");
    _ = @import("bird.zig");
    _ = @import("blend.zig");
    _ = @import("blobs.zig");
    _ = @import("bounce.zig");
    _ = @import("camera.zig");
    _ = @import("canvas.zig");
    _ = chart;
    _ = @import("chase.zig");
    _ = @import("circle.zig");
    _ = @import("coins.zig");
    _ = @import("color.zig");
    _ = @import("cube.zig");
    _ = @import("depth.zig");
    _ = @import("direction.zig");
    _ = @import("donut.zig");
    _ = @import("dots.zig");
    _ = ease;
    _ = @import("edges.zig");
    _ = @import("editor.zig");
    _ = @import("few.zig");
    _ = @import("fill.zig");
    _ = @import("film.zig");
    _ = @import("filter.zig");
    _ = @import("geometry.zig");
    _ = @import("half.zig");
    _ = @import("hills.zig");
    _ = @import("history.zig");
    _ = @import("hit.zig");
    _ = @import("hue.zig");
    _ = @import("keys.zig");
    _ = @import("lamp.zig");
    _ = @import("levels.zig");
    _ = @import("light.zig");
    _ = @import("line.zig");
    _ = @import("matrix.zig");
    _ = @import("motion.zig");
    _ = @import("orbit.zig");
    _ = palette;
    _ = @import("part.zig");
    _ = @import("photo.zig");
    _ = @import("picture.zig");
    _ = @import("place.zig");
    _ = @import("planks.zig");
    _ = @import("progress.zig");
    _ = @import("quaternion.zig");
    _ = @import("resize.zig");
    _ = @import("ride.zig");
    _ = @import("rider.zig");
    _ = @import("road.zig");
    _ = @import("road3d.zig");
    _ = @import("screen.zig");
    _ = @import("shapes.zig");
    _ = @import("spring.zig");
    _ = @import("sprite.zig");
    _ = @import("table.zig");
    _ = @import("triangle.zig");
    _ = @import("turn.zig");
    _ = @import("vector.zig");
    _ = @import("wave.zig");
}
