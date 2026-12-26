//! How far a long job is, and how long it still takes.

const std = @import("std");
const ease = @import("ease.zig");
const palette = @import("palette.zig");
const Depth = palette.Depth;

// #region bar
/// Part `part` of so many characters, from 0 to 1. The last one is filled in eighths.
pub fn bar(out: *std.Io.Writer, part: f32, columns: usize) !void {
    const blocks = [_][]const u8{ " ", "▏", "▎", "▍", "▌", "▋", "▊", "▉" };
    const all: f32 = @floatFromInt(8 * columns);
    // Rounded down: it's only full when it's really done.
    const eighths: usize = @intFromFloat(std.math.clamp(part, 0, 1) * all);
    for (0..columns) |i| {
        try out.writeAll(if (eighths >= 8 * (i + 1)) "█" else blocks[eighths -| 8 * i]);
    }
}
// #endregion bar

// #region speed
/// How fast it goes, without trembling: an average in which what's long ago counts less and less.
pub const Speed = struct {
    now: ?f32 = null,

    /// After so many seconds, a measurement counts half.
    const half = 3;

    pub fn add(speed: *Speed, amount: f32, seconds: f32) void {
        if (seconds <= 0) return;
        const new = amount / seconds;
        speed.now = if (speed.now) |old| ease.mix(old, new, ease.approach(seconds, half)) else new;
    }
};
// #endregion speed

// #region progress
pub const Progress = struct {
    total: u64,
    done: u64 = 0,
    speed: Speed = .{},
    /// The last tenth that `note` wrote.
    noted: u64 = 0,

    pub fn add(progress: *Progress, amount: u64, seconds: f32) void {
        progress.done += amount;
        progress.speed.add(@floatFromInt(amount), seconds);
    }

    pub fn part(progress: Progress) f32 {
        if (progress.total == 0) return 1;
        return @min(@as(f32, @floatFromInt(progress.done)) / @as(f32, @floatFromInt(progress.total)), 1);
    }

    /// Seconds. Null as long as nobody can know it.
    pub fn left(progress: Progress) ?f32 {
        const rest: f32 = @floatFromInt(progress.total -| progress.done);
        if (rest == 0) return 0;
        const speed = progress.speed.now orelse return null;
        return if (speed > 0) rest / speed else null;
    }

    /// For a terminal: over the line that was there before.
    pub fn draw(progress: Progress, out: *std.Io.Writer, depth: Depth) !void {
        try out.writeAll("\r");
        try palette.change(out, depth, .text, .{ .r = 0, .g = 205, .b = 0 });
        try bar(out, progress.part(), 30);
        try palette.reset(out, depth);
        try out.print(" {d:>3}%", .{progress.percent()});
        if (progress.speed.now) |speed| try out.print("  {B:.1}/s", .{@as(u64, @intFromFloat(speed))});
        if (progress.left()) |seconds| {
            try out.writeAll("  ");
            try duration(out, seconds);
            try out.writeAll(" left");
        }
        // Whatever is still there of a longer line goes away.
        try out.writeAll("\x1b[K");
    }

    /// For a file: a line of its own for every tenth, and no orders.
    pub fn note(progress: *Progress, out: *std.Io.Writer) !void {
        const tenth = progress.percent() / 10;
        if (tenth <= progress.noted) return;
        progress.noted = tenth;
        try out.print("{d}%\n", .{10 * tenth});
    }

    fn percent(progress: Progress) u64 {
        return if (progress.total == 0) 100 else @min(100 * progress.done / progress.total, 100);
    }
};

/// 0:07, 12:30 or 1:02:03.
pub fn duration(out: *std.Io.Writer, seconds: f32) !void {
    // More than a hundred hours only means: nobody knows.
    const whole: u64 = @intFromFloat(@ceil(@min(seconds, 359_999)));
    if (whole >= 3600) try out.print("{d}:{d:0>2}:{d:0>2}", .{ whole / 3600, whole / 60 % 60, whole % 60 }) else try out.print("{d}:{d:0>2}", .{ whole / 60, whole % 60 });
}
// #endregion progress

// #region spinner
/// For a job whose length nobody knows: at least you see that it's alive.
pub fn spinner(seconds: f32) []const u8 {
    const pictures = [_][]const u8{ "⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏" };
    return pictures[@as(usize, @intFromFloat(seconds * 12.5)) % pictures.len];
}
// #endregion spinner

// #region test
test "a bar in eighths, and full only at the end" {
    for ([_]f32{ 0, 0.5, 0.6, 0.999, 1, 7, -1 }, [_][]const u8{
        "    ",
        "██  ",
        "██▍ ",
        "███▉",
        "████",
        "████",
        "    ",
    }) |part, expected| {
        var buffer: [32]u8 = undefined;
        var out: std.Io.Writer = .fixed(&buffer);
        try bar(&out, part, 4);
        try std.testing.expectEqualStrings(expected, out.buffered());
    }
}

test "the speed follows, but it doesn't jump" {
    var speed: Speed = .{};
    speed.add(10, 1);
    try std.testing.expectEqual(10, speed.now.?);
    // Three seconds later, half of the difference is gone, however many steps that takes.
    for (0..30) |_| speed.add(2, 0.1);
    try std.testing.expectApproxEqAbs(15, speed.now.?, 0.01);
}

test "the time that's left" {
    var progress: Progress = .{ .total = 1000 };
    try std.testing.expectEqual(null, progress.left());
    progress.add(100, 1);
    try std.testing.expectApproxEqAbs(9, progress.left().?, 0.001);
    progress.add(900, 1);
    try std.testing.expectEqual(0, progress.left().?);
    // Nothing to do is done.
    const nothing: Progress = .{ .total = 0 };
    try std.testing.expectEqual(1, nothing.part());
}

test "minutes and hours" {
    for ([_]f32{ 0, 6.2, 60, 750, 3723 }, [_][]const u8{ "0:00", "0:07", "1:00", "12:30", "1:02:03" }) |seconds, expected| {
        var buffer: [16]u8 = undefined;
        var out: std.Io.Writer = .fixed(&buffer);
        try duration(&out, seconds);
        try std.testing.expectEqualStrings(expected, out.buffered());
    }
}

test "in a file: ten lines, and not a single order" {
    var text: std.Io.Writer.Allocating = .init(std.testing.allocator);
    defer text.deinit();
    var progress: Progress = .{ .total = 777 };
    for (0..777) |_| {
        progress.add(1, 0.01);
        try progress.note(&text.writer);
    }
    try std.testing.expectEqualStrings("10%\n20%\n30%\n40%\n50%\n60%\n70%\n80%\n90%\n100%\n", text.written());
}
// #endregion test
