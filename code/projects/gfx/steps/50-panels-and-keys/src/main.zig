//! gfx: the mathematics of drawing and motion. Step 50: panels and keys.
//! `zig build run` prints the app in a large and in a small window. `zig build run -- app` runs it: tab goes to the next
//! panel, the arrows change something in it, and q quits. `zig build run -- move` lets the window grow and shrink, until
//! you press Ctrl+C.

const std = @import("std");
const Color = @import("color.zig").Color;
const keys_ = @import("keys.zig");
const palette = @import("palette.zig");
const screen_ = @import("screen.zig");
const Screen = screen_.Screen;
const Waves = @import("waves.zig").Waves;
const window = @import("window.zig");

const black: Color = .{ .r = 0, .g = 0, .b = 0 };

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    const file: std.Io.File = .stdout();
    var stdout: std.Io.File.Writer = .init(file, init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const Mode = enum { all, app, move };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("app or move\n");
    const depth: palette.Depth = .find(try file.isTty(init.io), init.environ_map);
    switch (mode) {
        .all => for ([_]window.Size{ .{ .columns = 72, .lines = 18 }, .{ .columns = 40, .lines = 10 } }) |size| {
            const screen: Screen = try .init(init.gpa, size.columns, size.lines, black);
            defer screen.deinit(init.gpa);
            var waves: Waves = .{};
            for (0..120) |_| waves.step(0.04);
            try waves.draw(init.gpa, screen);
            try screen.print(out);
        },
        .app => try app(init, out, file, depth),
        .move => try move(init, out, depth),
    }
}

// #region app
/// The app, until you press q. Each frame: is the window another one? Which keys? What's new? And only that is sent.
fn app(init: std.process.Init, out: *std.Io.Writer, file: std.Io.File, depth: palette.Depth) !void {
    const stdin: std.Io.File = .stdin();
    var size = window.size(init.io, file) orelse return out.writeAll("app needs a terminal\n");
    const raw = keys_.RawMode.enter(stdin) catch return out.writeAll("app needs a terminal\n");
    defer raw.leave(stdin);
    try out.writeAll(screen_.enter);
    defer out.writeAll(screen_.leave) catch {};

    var screen: Screen = try .init(init.gpa, size.columns, size.lines, black);
    defer screen.deinit(init.gpa);
    screen.depth = depth;
    var decoder: keys_.KeyDecoder = .{};
    var waves: Waves = .{};
    while (!waves.done) {
        const now = window.size(init.io, file) orelse size;
        if (!std.meta.eql(now, size)) {
            // A new table, in which nothing is known yet. So everything is sent again.
            const larger: Screen = try .init(init.gpa, now.columns, now.lines, black);
            screen.deinit(init.gpa);
            screen = larger;
            screen.depth = depth;
            size = now;
            try out.writeAll("\x1b[0m\x1b[2J");
        }
        var buffer: [16]keys_.Key = undefined;
        for (try keys_.readKeys(stdin, &decoder, &buffer)) |key| waves.press(key);
        waves.step(0.04);
        try waves.draw(init.gpa, screen);
        _ = try screen.flush(out);
        try out.flush();
        try init.io.sleep(.fromMilliseconds(40), .awake);
    }
}
// #endregion app

// #region move
/// A window that grows and shrinks by itself.
fn move(init: std.process.Init, out: *std.Io.Writer, depth: palette.Depth) !void {
    var waves: Waves = .{};
    var time: f32 = 0;
    var frame: usize = 0;
    while (true) : (time += 0.04) {
        const part = 0.5 - 0.5 * @cos(time * 0.8);
        var screen: Screen = try .init(init.gpa, 30 + @as(usize, @intFromFloat(@round(50 * part))), 8 + @as(usize, @intFromFloat(@round(15 * part))), black);
        defer screen.deinit(init.gpa);
        screen.depth = depth;
        // Every second, someone presses tab.
        if (frame % 25 == 24) waves.press(.{ .char = '\t' });
        frame += 1;
        waves.step(0.04);
        try waves.draw(init.gpa, screen);
        try out.writeAll("\x1b[2J");
        _ = try screen.flush(out);
        try out.flush();
        try init.io.sleep(.fromMilliseconds(40), .awake);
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
    _ = @import("chart.zig");
    _ = @import("chase.zig");
    _ = @import("circle.zig");
    _ = @import("coins.zig");
    _ = @import("color.zig");
    _ = @import("cube.zig");
    _ = @import("depth.zig");
    _ = @import("direction.zig");
    _ = @import("donut.zig");
    _ = @import("dots.zig");
    _ = @import("ease.zig");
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
    _ = keys_;
    _ = @import("lamp.zig");
    _ = @import("levels.zig");
    _ = @import("light.zig");
    _ = @import("line.zig");
    _ = @import("matrix.zig");
    _ = @import("motion.zig");
    _ = @import("orbit.zig");
    _ = palette;
    _ = @import("panel.zig");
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
    _ = screen_;
    _ = @import("shapes.zig");
    _ = @import("spring.zig");
    _ = @import("sprite.zig");
    _ = @import("table.zig");
    _ = @import("triangle.zig");
    _ = @import("turn.zig");
    _ = @import("vector.zig");
    _ = @import("wave.zig");
    _ = @import("waves.zig");
    _ = window;
}
