//! gfx: the mathematics of drawing and motion. Step 37: save and use, the last step of Pixel art.
//! `zig build run -- draw my.art` opens a drawing, or starts one, in a window of at least 80 x 24 characters.
//! `zig build run -- play my.art` rides through a small game with it, and without a file you get the rider that comes
//! with it. `zig build run -- export my.art` makes a picture file, eight times as large. `zig build run -- move` rides by
//! itself, until you press Ctrl+C, and `zig build run` shows what's in the rider's file.

const std = @import("std");
const Art = @import("art.zig").Art;
const Color = @import("color.zig").Color;
const editor_ = @import("editor.zig");
const Editor = editor_.Editor;
const half = @import("half.zig");
const keys_ = @import("keys.zig");
const Picture = @import("picture.zig").Picture;
const ride_ = @import("ride.zig");
const Ride = ride_.Ride;
const screen_ = @import("screen.zig");
const Screen = screen_.Screen;

const sky: Color = .{ .r = 150, .g = 195, .b = 240 };
const white: Color = .{ .r = 255, .g = 255, .b = 255 };
const black: Color = .{ .r = 0, .g = 0, .b = 0 };

pub fn main(init: std.process.Init) !void {
    var buffer: [16384]u8 = undefined;
    var stdout: std.Io.File.Writer = .init(.stdout(), init.io, &buffer);
    const out = &stdout.interface;
    defer out.flush() catch {};

    // #region args
    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const Mode = enum { show, draw, play, @"export", move };
    const mode = if (args.len < 2) Mode.show else std.meta.stringToEnum(Mode, args[1]) orelse
        return out.writeAll("draw, play, export or move, and then a file\n");
    const path: ?[]const u8 = if (args.len > 2) args[2] else null;

    const rider = try Art.parse(init.arena.allocator(), @embedFile("rider.art"));
    const art = if (path) |file| open(init, file) catch |e| switch (e) {
        // For `draw`, a file that isn't there is a new drawing.
        error.FileNotFound => if (mode == .draw) try blank(init.arena.allocator(), rider) else {
            return out.print("there is no {s}\n", .{file});
        },
        else => return out.print("{s} is no pixel art: {t}\n", .{ file, e }),
    } else rider;
    // #endregion args

    const screen: Screen = try .init(init.gpa, 80, 24, black);
    defer screen.deinit(init.gpa);
    switch (mode) {
        .show => try show(init, out, art),
        .draw => try edit(init, out, art, path orelse "my.art", screen),
        .play => try play(init, out, art, screen),
        .@"export" => try exported(init, out, art, path orelse "rider.art"),
        .move => try move(init, out, art, screen),
    }
}

fn open(init: std.process.Init, path: []const u8) !Art {
    return .load(init.arena.allocator(), init.io, .cwd(), path);
}

/// Eight empty frames, with the rider's colours.
fn blank(arena: std.mem.Allocator, rider: Art) !Art {
    return .{ .film = try .init(arena, 18, 16, Art.max_frames), .palette = rider.palette };
}

// #region print
fn show(init: std.process.Init, out: *std.Io.Writer, art: Art) !void {
    var text: std.Io.Writer.Allocating = .init(init.gpa);
    defer text.deinit();
    try art.write(&text.writer);
    var lines = std.mem.splitScalar(u8, text.written(), '\n');
    for (0..16) |_| try out.print("{s}\n", .{lines.next().?});
    try out.print("...\n\nthe file: {d} bytes\n\n", .{text.written().len});
    for ([_]u31{ 1, 2 }) |times| {
        const picture = try art.picture(init.gpa, times, sky);
        defer picture.deinit(init.gpa);
        try half.show(picture, out);
        try out.print("{d} x {d}\n\n", .{ picture.width, picture.height });
    }
}
// #endregion print

// #region export
/// Eight times as large, beside the drawing.
fn exported(init: std.process.Init, out: *std.Io.Writer, art: Art, path: []const u8) !void {
    const picture = try art.picture(init.gpa, 8, .{ .r = 255, .g = 255, .b = 255 });
    defer picture.deinit(init.gpa);
    const name = try std.fmt.allocPrint(init.arena.allocator(), "{s}.ppm", .{std.fs.path.stem(path)});
    const file = try std.Io.Dir.cwd().createFile(init.io, name, .{});
    defer file.close(init.io);
    var buffer: [4096]u8 = undefined;
    var writer = file.writer(init.io, &buffer);
    try picture.save(&writer.interface);
    try writer.interface.flush();
    try out.print("{s}: {d} x {d}\n", .{ name, picture.width, picture.height });
}
// #endregion export

// #region edit
/// The editor, until you press q. `s` saves.
fn edit(init: std.process.Init, out: *std.Io.Writer, art: Art, path: []const u8, screen: Screen) !void {
    var editor: Editor = try .init(init.gpa, art.film, art.palette);
    defer editor.deinit(init.gpa);
    editor.each = art.each;
    editor.loop = art.loop;

    const stdin: std.Io.File = .stdin();
    const raw = keys_.RawMode.enter(stdin) catch return out.writeAll("draw needs a terminal\n");
    defer raw.leave(stdin);
    try out.writeAll(screen_.enter);
    defer out.writeAll(screen_.leave) catch {};

    var decoder: keys_.KeyDecoder = .{};
    const start: std.Io.Timestamp = .now(init.io, .awake);
    while (!editor.done) {
        var buffer: [16]keys_.Key = undefined;
        for (try keysNow(stdin, &decoder, &buffer)) |key| try editor.press(init.gpa, key);
        if (editor.save) {
            editor.save = false;
            const now: Art = .{ .film = art.film, .palette = art.palette, .each = editor.each, .loop = editor.loop };
            if (now.save(init.gpa, init.io, .cwd(), path)) |_| {
                editor.unsaved = false;
                editor.message = "Saved.";
            } else |_| editor.message = "It can't be saved there.";
        }
        editor.now = @intCast(start.durationTo(.now(init.io, .awake)).toMilliseconds());
        editor.draw(screen);
        _ = try screen.flush(out);
        try out.flush();
        try init.io.sleep(.fromMilliseconds(15), .awake);
    }
}

fn keysNow(stdin: std.Io.File, decoder: *keys_.KeyDecoder, buffer: []keys_.Key) ![]const keys_.Key {
    const pressed = try keys_.readKeys(stdin, decoder, buffer);
    // Nothing after an Escape: it was the key itself, and not the start of an arrow.
    return if (pressed.len == 0) decoder.flush(buffer) else pressed;
}
// #endregion edit

// #region play
/// The game, until you press q.
fn play(init: std.process.Init, out: *std.Io.Writer, art: Art, screen: Screen) !void {
    const stdin: std.Io.File = .stdin();
    const raw = keys_.RawMode.enter(stdin) catch return out.writeAll("play needs a terminal\n");
    defer raw.leave(stdin);
    try out.writeAll(screen_.enter);
    defer out.writeAll(screen_.leave) catch {};
    const picture: Picture = try .init(init.gpa, Ride.width, Ride.height, sky);
    defer picture.deinit(init.gpa);

    var decoder: keys_.KeyDecoder = .{};
    var ride: Ride = .{};
    var best: f32 = 0;
    const start: std.Io.Timestamp = .now(init.io, .awake);
    var steps: u64 = 0;
    while (true) {
        var buffer: [16]keys_.Key = undefined;
        for (try keysNow(stdin, &decoder, &buffer)) |key| switch (key) {
            .char => |c| switch (c) {
                ' ' => if (ride.crashed) {
                    ride = .{};
                } else ride.jump(),
                'q', 3 => return, // 3 is Ctrl+C
                else => {},
            },
            else => {},
        };
        // As many steps as the clock says, however long the drawing takes.
        const due = stepsSince(init.io, start);
        while (steps < due) : (steps += 1) ride.update(art);
        best = @max(best, ride.way);
        try frame(init, out, art, ride, picture, screen, best);
    }
}

fn stepsSince(io: std.Io, start: std.Io.Timestamp) u64 {
    const passed: u64 = @intCast(start.durationTo(.now(io, .awake)).toMilliseconds());
    return passed * Ride.steps_per_second / 1000;
}

fn frame(init: std.process.Init, out: *std.Io.Writer, art: Art, ride: Ride, picture: Picture, screen: Screen, best: f32) !void {
    ride.draw(art, picture);
    screen.clear(black);
    screen.picture(0, 0, picture);
    var buffer: [80]u8 = undefined;
    // The bike is about 18 pixels long, and a real one not quite two metres.
    const text = try std.fmt.bufPrint(&buffer, "{d:.0} m   best {d:.0} m   {s}", .{
        ride.way / 10, best / 10, if (ride.crashed) "ouch! space: again   q: quit" else "space: jump   q: quit",
    });
    screen.write(2, 23, text, white, black);
    _ = try screen.flush(out);
    try out.flush();
    try init.io.sleep(.fromMilliseconds(15), .awake);
}
// #endregion play

// #region move
/// The same game, and it jumps by itself.
fn move(init: std.process.Init, out: *std.Io.Writer, art: Art, screen: Screen) !void {
    const picture: Picture = try .init(init.gpa, Ride.width, Ride.height, sky);
    defer picture.deinit(init.gpa);
    try out.writeAll("\x1b[2J");
    var ride: Ride = .{};
    const start: std.Io.Timestamp = .now(init.io, .awake);
    var steps: u64 = 0;
    while (true) {
        const due = stepsSince(init.io, start);
        while (steps < due) : (steps += 1) {
            ride.jumpByItself(art);
            ride.update(art);
        }
        try frame(init, out, art, ride, picture, screen, ride.way);
    }
}
// #endregion move

test {
    _ = @import("angle.zig");
    _ = @import("art.zig");
    _ = @import("ball.zig");
    _ = @import("bird.zig");
    _ = @import("blend.zig");
    _ = @import("bounce.zig");
    _ = @import("camera.zig");
    _ = @import("canvas.zig");
    _ = @import("chase.zig");
    _ = @import("circle.zig");
    _ = @import("color.zig");
    _ = @import("cube.zig");
    _ = @import("depth.zig");
    _ = @import("direction.zig");
    _ = @import("ease.zig");
    _ = @import("geometry.zig");
    _ = editor_;
    _ = @import("fill.zig");
    _ = @import("film.zig");
    _ = half;
    _ = @import("hills.zig");
    _ = @import("history.zig");
    _ = @import("hit.zig");
    _ = @import("hue.zig");
    _ = keys_;
    _ = @import("lamp.zig");
    _ = @import("light.zig");
    _ = @import("line.zig");
    _ = @import("matrix.zig");
    _ = @import("motion.zig");
    _ = @import("orbit.zig");
    _ = @import("part.zig");
    _ = @import("picture.zig");
    _ = @import("place.zig");
    _ = @import("planks.zig");
    _ = @import("quaternion.zig");
    _ = ride_;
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
}
