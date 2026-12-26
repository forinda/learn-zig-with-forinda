//! gfx: the mathematics of drawing and motion. Step 48: progress bars.
//! `zig build run` shows a few bars. `zig build run -- sum big.iso` works out the SHA-256 sum of a file, and shows how far
//! it is. `zig build run -- move` pretends to work, over and over, until you press Ctrl+C.

const std = @import("std");
const palette = @import("palette.zig");
const Depth = palette.Depth;
const progress_ = @import("progress.zig");
const Progress = progress_.Progress;

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    const file: std.Io.File = .stdout();
    var stdout: std.Io.File.Writer = .init(file, init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const Mode = enum { all, sum, move };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("sum and a file, or move\n");
    const depth: Depth = .find(try file.isTty(init.io), init.environ_map);
    switch (mode) {
        .all => for ([_]f32{ 0, 0.01, 0.42, 0.423, 0.995, 1 }) |part| {
            try progress_.bar(out, part, 30);
            try out.print("▏{d:>5.1}%\n", .{100 * part});
        },
        .sum => {
            if (args.len < 3) return out.writeAll("sum of which file?\n");
            sum(init, out, args[2]) catch |e| try out.print("{s} can't be read: {t}\n", .{ args[2], e });
        },
        .move => try move(init, out, depth),
    }
}

// #region sum
/// The sum goes to stdout, and how far it is to stderr. So `sum big.iso > sums.txt` still shows the bar.
fn sum(init: std.process.Init, out: *std.Io.Writer, path: []const u8) !void {
    const io = init.io;
    var small: [1024]u8 = undefined;
    const stderr: std.Io.File = .stderr();
    var screen: std.Io.File.Writer = .init(stderr, io, &small);
    const err = &screen.interface;
    const terminal = try stderr.isTty(io);
    const depth: Depth = .find(terminal, init.environ_map);

    const file = try std.Io.Dir.cwd().openFile(io, path, .{});
    defer file.close(io);
    var reader = file.reader(io, &.{});
    const chunk = try init.arena.allocator().alloc(u8, 1 << 20);
    var hash: std.crypto.hash.sha2.Sha256 = .init(.{});

    var progress: Progress = .{ .total = try file.length(io) };
    var last: std.Io.Timestamp = .now(io, .awake);
    var since: u64 = 0; // bytes since the last time it was drawn
    while (true) {
        const count = try reader.interface.readSliceShort(chunk);
        hash.update(chunk[0..count]);
        since += count;
        // Drawing takes time as well. Twenty times a second is enough.
        const now: std.Io.Timestamp = .now(io, .awake);
        const passed = last.durationTo(now).toMilliseconds();
        if (passed < 50 and count == chunk.len) continue;
        progress.add(since, @as(f32, @floatFromInt(passed)) / 1000);
        since = 0;
        last = now;
        if (terminal) try progress.draw(err, depth) else try progress.note(err);
        try err.flush();
        if (count < chunk.len) break;
    }
    if (terminal) try err.writeAll("\n");
    try err.flush();
    try out.print("{x}  {s}\n", .{ &hash.finalResult(), path });
}
// #endregion sum

// #region move
/// A job whose speed goes up and down, and one whose length nobody knows.
fn move(init: std.process.Init, out: *std.Io.Writer, depth: Depth) !void {
    const step = 0.04;
    while (true) {
        var progress: Progress = .{ .total = 50_000_000 };
        var time: f32 = 0;
        while (progress.done < progress.total) : (time += step) {
            const speed = 6_000_000 + 5_000_000 * @sin(time * 1.3);
            progress.add(@intFromFloat(speed * step), step);
            try progress.draw(out, depth);
            try out.flush();
            try init.io.sleep(.fromMilliseconds(40), .awake);
        }
        try out.writeAll("\n");
        time = 0;
        while (time < 3) : (time += step) {
            try out.print("\r{s} tidying up\x1b[K", .{progress_.spinner(time)});
            try out.flush();
            try init.io.sleep(.fromMilliseconds(40), .awake);
        }
        try out.writeAll("\r✓ all done\x1b[K\n");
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
    _ = progress_;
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
