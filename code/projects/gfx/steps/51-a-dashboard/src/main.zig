//! gfx: the mathematics of drawing and motion. Step 51: a dashboard.
//! `zig build run` prints the dashboard after 300 rounds of learning. `zig build run -- train` lets you watch and steer it,
//! and `train photo.ppm` learns a picture of your own. `watch some.log loss` follows the log of any other program. `move`
//! runs without keys, until you press Ctrl+C, and `crash` shows that your terminal survives a mistake in the program.

const std = @import("std");
const bird = @import("bird.zig");
const coins = @import("coins.zig");
const Color = @import("color.zig").Color;
const dashboard = @import("dashboard.zig");
const keys_ = @import("keys.zig");
const palette = @import("palette.zig");
const photo_ = @import("photo.zig");
const Picture = @import("picture.zig").Picture;
const screen_ = @import("screen.zig");
const Screen = screen_.Screen;
const window = @import("window.zig");

const dark: Color = .{ .r = 16, .g = 20, .b = 24 };

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    const file: std.Io.File = .stdout();
    var stdout: std.Io.File.Writer = .init(file, init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    const arena = init.arena.allocator();
    const args = try init.minimal.args.toSlice(arena);
    const Mode = enum { all, train, watch, move, crash };
    const mode = if (args.len < 2) Mode.all else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("train [photo.ppm], watch <log> [word], move or crash\n");
    const depth: palette.Depth = .find(try file.isTty(init.io), init.environ_map);

    if (mode == .watch) {
        if (args.len < 3) return out.writeAll("watch which file?\n");
        const log = std.Io.Dir.cwd().openFile(init.io, args[2], .{}) catch |err|
            return out.print("can't open {s}: {t}\n", .{ args[2], err });
        defer log.close(init.io);
        var watching: dashboard.Watching = .{
            .gpa = init.gpa,
            .name = std.Io.Dir.path.basename(args[2]),
            .word = if (args.len > 3) args[3] else null,
            .follow = .{ .file = log },
        };
        return run(init, out, file, depth, &watching);
    }

    var photos: std.ArrayList(Picture) = .empty;
    if (mode == .train and args.len > 2) {
        const bytes = std.Io.Dir.cwd().readFileAlloc(init.io, args[2], arena, .limited(64 << 20)) catch |err|
            return out.print("can't read {s}: {t}\n", .{ args[2], err });
        try photos.append(arena, photo_.read(arena, bytes) catch |err|
            return out.print("{s} isn't a photo I can read: {t}\n", .{ args[2], err }));
    }
    try photos.append(arena, try coins.photo(arena, 2, 0));
    const sky: Picture = try .init(arena, 16, 16, .{ .r = 150, .g = 200, .b = 240 });
    const film = try bird.film(arena, 3);
    film.frame(0).stamp(bird.palette, sky, .{ .x = 0, .y = 0 });
    try photos.append(arena, sky);

    var random: std.Random.DefaultPrng = .init(51);
    var training: dashboard.Training = try .init(init.gpa, photos.items, &random);
    defer training.deinit();
    switch (mode) {
        .all => {
            const screen: Screen = try .init(init.gpa, 80, 24, dark);
            defer screen.deinit(init.gpa);
            for (0..300) |_| training.round();
            try training.draw(screen);
            try screen.print(out);
        },
        .move => try move(init, out, depth, &training),
        .crash => {
            var crashing: Crashing = .{ .training = &training };
            try run(init, out, file, depth, &crashing);
        },
        else => try run(init, out, file, depth, &training),
    }
}

// #region panic
/// How the terminal was before. Only set while the app runs.
var before: ?keys_.RawMode = null;

/// What Zig calls when the program does something impossible, such as an index out of bounds. No `defer` runs then. So
/// the terminal is put back here, and only after that comes the message, or else nobody could read it.
pub const panic = std.debug.FullPanic(struct {
    fn last(message: []const u8, address: ?usize) noreturn {
        if (before) |raw| {
            before = null; // if it goes wrong once more, don't come here again
            std.Io.File.stdout().writeStreamingAll(std.Options.debug_io, screen_.leave) catch {};
            raw.leave(.stdin());
        }
        std.debug.defaultPanic(message, address);
    }
}.last);
// #endregion panic

// #region run
/// Any app that has `press`, `step`, `draw` and `done`, until it's done.
fn run(init: std.process.Init, out: *std.Io.Writer, file: std.Io.File, depth: palette.Depth, app: anytype) !void {
    const stdin: std.Io.File = .stdin();
    var size = window.size(init.io, file) orelse return out.writeAll("this needs a terminal\n");
    const raw = keys_.RawMode.enter(stdin) catch return out.writeAll("this needs a terminal\n");
    before = raw;
    defer {
        before = null;
        raw.leave(stdin);
    }
    try out.writeAll(screen_.enter);
    defer out.writeAll(screen_.leave) catch {};

    var screen: Screen = try .init(init.gpa, size.columns, size.lines, dark);
    defer screen.deinit(init.gpa);
    screen.depth = depth;
    var decoder: keys_.KeyDecoder = .{};
    var last: std.Io.Timestamp = .now(init.io, .awake);
    while (true) {
        var buffer: [16]keys_.Key = undefined;
        for (try keys_.readKeys(stdin, &decoder, &buffer)) |key| try app.press(key);
        if (app.done) return;

        const now: std.Io.Timestamp = .now(init.io, .awake);
        try app.step(init.io, @as(f32, @floatFromInt(last.durationTo(now).toMilliseconds())) / 1000);
        last = now;

        const other = window.size(init.io, file) orelse size;
        if (!std.meta.eql(other, size)) {
            const new: Screen = try .init(init.gpa, other.columns, other.lines, dark);
            screen.deinit(init.gpa);
            screen = new;
            screen.depth = depth;
            size = other;
            try out.writeAll("\x1b[0m\x1b[2J");
        }
        try app.draw(screen);
        _ = try screen.flush(out);
        try out.flush();
        try init.io.sleep(.fromMilliseconds(15), .awake);
    }
}
// #endregion run

// #region move
/// Learns one picture after the other, and nobody has to press anything.
fn move(init: std.process.Init, out: *std.Io.Writer, depth: palette.Depth, training: *dashboard.Training) !void {
    const screen: Screen = try .init(init.gpa, 80, 24, dark);
    defer screen.deinit(init.gpa);
    var shown = screen;
    shown.depth = depth;
    training.rounds.total = 1000;
    try out.writeAll("\x1b[2J");
    while (true) {
        try training.step(init.io, 0.04);
        try training.draw(shown);
        _ = try shown.flush(out);
        try out.flush();
        try init.io.sleep(.fromMilliseconds(20), .awake);
        if (training.broken or training.rounds.done == training.rounds.total) {
            try init.io.sleep(.fromSeconds(3), .awake);
            try training.press(.{ .char = 'n' });
        }
    }
}
// #endregion move

/// The dashboard with a mistake in it. After two seconds, it asks for a picture that isn't there.
const Crashing = struct {
    training: *dashboard.Training,
    seconds: f32 = 0,
    done: bool = false,

    pub fn press(crashing: *Crashing, key: keys_.Key) !void {
        if (key == .char and (key.char == 'q' or key.char == 0x03)) crashing.done = true;
    }

    pub fn step(crashing: *Crashing, io: std.Io, seconds: f32) !void {
        crashing.seconds += seconds;
        if (crashing.seconds > 2) crashing.training.which = 99;
        try crashing.training.step(io, seconds);
    }

    pub fn draw(crashing: *Crashing, screen: Screen) !void {
        try crashing.training.draw(screen);
    }
};

test {
    _ = @import("angle.zig");
    _ = @import("art.zig");
    _ = @import("ascii.zig");
    _ = @import("ball.zig");
    _ = bird;
    _ = @import("blend.zig");
    _ = @import("blobs.zig");
    _ = @import("bounce.zig");
    _ = @import("camera.zig");
    _ = @import("canvas.zig");
    _ = @import("chart.zig");
    _ = @import("chase.zig");
    _ = @import("circle.zig");
    _ = coins;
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
    _ = photo_;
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
    _ = dashboard;
    _ = @import("follow.zig");
    _ = @import("painter.zig");
    _ = @import("record.zig");
}
